class_name CameraSystem
extends Node3D
## Simulated full-frame optical camera controller, autofocus engine, `SubViewport`
## capture pipeline, burst sequencer, and gallery orchestrator (`res://photography/`,
## PLAN.md §5, §13 Stage 4, §21). Zero direct imports from `player/` or `wildlife/`.

## Analysis proxy (scoring, histogram, headless synthesis). Saved photos are rendered at
## `full_capture_size()` on the GPU (#15).
@export var capture_width: int = 320
@export var capture_height: int = 180
## Photo resolution per quality preset (Low .. Ultra), 16:9.
const FULL_CAPTURE_SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]
const CAPTURE_FAR_M: float = 4500.0
const CAPTURE_POST_SHADER_PATH: String = "res://photography/shaders/capture_post.gdshader"
@export var storage_dir: String = "user://gallery"

var spec: CameraSpec
var gallery_store: PhotoGalleryStore = PhotoGalleryStore.new()

# Live optical settings
var focal_mm: float = 200.0
var aperture_f: float = 5.6
var shutter_idx: int = 2 # 1/1000 s
var iso_idx: int = 2     # ISO 400
var ev_comp: float = 0.0
var wb_idx: int = 1      # daylight 5500K
var af_mode: StringName = &"af_s" # af_s, af_c, mf
var metering_mode: StringName = &"matrix" # matrix, center, spot
var focus_dist_m: float = 25.0
var target_focus_dist_m: float = 25.0
var af_point_norm: Vector2 = Vector2(0.5, 0.5)
var af_locked: bool = false
var is_enabled: bool = true
var burst_enabled: bool = false
var histogram_visible: bool = true
var is_viewfinder_raised: bool = false
var is_gallery_open: bool = false
var is_field_guide_open: bool = false
var battery_pct: int = 96
var max_card_shots: int = 250
var active_body_id: StringName = CameraCatalog.BODY_HARRIER_M1
var unlocked_lenses: Array[StringName] = [
	CameraCatalog.LENS_100_400,
	CameraCatalog.LENS_600_F4,
]

# External state synced via Signals / host camera reference
var source_camera: Camera3D
var tripod_deployed: bool = false
var breath_holding: bool = false

var _capture_viewport: SubViewport
var _post_viewport: SubViewport
var _post_rect: TextureRect
var _post_mat: ShaderMaterial
var _capture_camera: Camera3D
var _gpu_capture_busy: bool = false
var _snapshot_accum_sec: float = 0.0
var _cam_attributes: CameraAttributesPractical
var _burst_remaining: int = 0
var _burst_cooldown_sec: float = 0.0
var _photo_seq_counter: int = 0
var _last_framed_species: StringName = &""


func _ready() -> void:
	spec = CameraCatalog.create_camera_spec(CameraCatalog.LENS_100_400)
	focal_mm = spec.clamp_focal_mm(200.0)
	aperture_f = spec.clamp_aperture_f(5.6, focal_mm)
	gallery_store.configure(storage_dir)
	_build_capture_viewport()
	_connect_signals()
	_emit_settings_snapshot()


func _exit_tree() -> void:
	_disconnect_signals()


func _process(delta: float) -> void:
	_sync_capture_camera_transform()
	if is_viewfinder_raised and not is_gallery_open:
		if af_mode == &"af_c":
			perform_autofocus()
		focus_dist_m = move_toward(focus_dist_m, target_focus_dist_m, 85.0 * delta)
		_apply_camera_optics_to_nodes()
		# Scene light drifts with the clock: keep the EVF exposure simulation current.
		_snapshot_accum_sec += delta
		if _snapshot_accum_sec >= 0.5:
			_snapshot_accum_sec = 0.0
			_emit_settings_snapshot()

	if _burst_remaining > 0:
		_burst_cooldown_sec -= delta
		if _burst_cooldown_sec <= 0.0:
			var burst_idx: int = spec.burst_max_frames - _burst_remaining
			_burst_remaining -= 1
			_burst_cooldown_sec = 1.0 / maxf(spec.burst_fps, 1.0)
			_shoot(burst_idx)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_gallery"):
		set_gallery_open(not is_gallery_open)
		get_viewport().set_input_as_handled()
		return
	if is_gallery_open or is_field_guide_open:
		return

	if event.is_action_pressed(&"switch_lens"):
		cycle_lens()
		return
	if not is_viewfinder_raised:
		return

	if event.is_action_pressed(&"shutter"):
		trigger_shutter_release()
	elif event.is_action_pressed(&"autofocus"):
		perform_autofocus()
	elif event.is_action_pressed(&"toggle_af_mode"):
		cycle_af_mode()
	elif event.is_action_pressed(&"toggle_burst"):
		set_burst_mode(not burst_enabled)
	elif event.is_action_pressed(&"toggle_histogram"):
		histogram_visible = not histogram_visible
		_emit_settings_snapshot()
	elif event is InputEventMouseButton and event.is_pressed():
		_handle_mouse_wheel_optics(event as InputEventMouseButton)
	elif event is InputEventKey and event.is_pressed() and not event.is_echo():
		_handle_dial_hotkeys(event as InputEventKey)


func equip_lens(lens_id: StringName) -> void:
	spec = CameraCatalog.create_camera_spec(lens_id)
	focal_mm = spec.clamp_focal_mm(focal_mm)
	aperture_f = spec.clamp_aperture_f(aperture_f, focal_mm)
	focus_dist_m = maxf(focus_dist_m, spec.min_focus_distance_m)
	target_focus_dist_m = focus_dist_m
	_apply_camera_optics_to_nodes()
	Signals.camera_dial_adjusted.emit(&"lens")
	_emit_settings_snapshot()


func cycle_lens() -> void:
	if unlocked_lenses.size() <= 1:
		return
	var cur_i: int = unlocked_lenses.find(spec.lens_id)
	var next_i: int = (cur_i + 1) % unlocked_lenses.size()
	equip_lens(unlocked_lenses[next_i])


func equip_body(body_id: StringName) -> void:
	var key: StringName = body_id if CameraCatalog.BODY_SPECS.has(body_id) else CameraCatalog.BODY_HARRIER_M1
	active_body_id = key
	var bd: Dictionary = CameraCatalog.BODY_SPECS[key]
	if spec != null:
		spec.body_name = str(bd["body_name"])
		spec.burst_fps = float(bd["burst_fps"])
		spec.burst_max_frames = int(bd["burst_max_frames"])
	max_card_shots = int(bd["card_capacity"])
	_emit_settings_snapshot()


func set_unlocked_lenses(lens_ids: Array[StringName]) -> void:
	if lens_ids.is_empty():
		return
	unlocked_lenses = lens_ids.duplicate()
	if spec != null and not unlocked_lenses.has(spec.lens_id):
		equip_lens(unlocked_lenses[0])


func to_settings_save_dict() -> Dictionary:
	return {
		"body_id": String(active_body_id),
		"lens_id": String(spec.lens_id if spec != null else CameraCatalog.LENS_100_400),
		"focal_mm": focal_mm,
		"aperture_f": aperture_f,
		"shutter_idx": shutter_idx,
		"iso_idx": iso_idx,
		"ev_comp": ev_comp,
		"wb_idx": wb_idx,
		"af_mode": String(af_mode),
		"metering_mode": String(metering_mode),
		"is_enabled": is_enabled,
		"burst_enabled": burst_enabled,
	}


func apply_settings_save_dict(d: Dictionary) -> void:
	equip_lens(StringName(str(d.get("lens_id", "harrier_100_400"))))
	equip_body(StringName(str(d.get("body_id", "body_harrier_m1"))))
	focal_mm = spec.clamp_focal_mm(float(d.get("focal_mm", 200.0)))
	aperture_f = spec.clamp_aperture_f(float(d.get("aperture_f", 5.6)), focal_mm)
	shutter_idx = clampi(int(d.get("shutter_idx", 2)), 0, CameraCatalog.SHUTTER_STOPS_SEC.size() - 1)
	iso_idx = clampi(int(d.get("iso_idx", 2)), 0, CameraCatalog.ISO_STOPS.size() - 1)
	ev_comp = clampf(float(d.get("ev_comp", 0.0)), -3.0, 3.0)
	wb_idx = clampi(int(d.get("wb_idx", 1)), 0, CameraCatalog.WB_ORDER.size() - 1)
	af_mode = StringName(str(d.get("af_mode", "af_s")))
	metering_mode = StringName(str(d.get("metering_mode", "matrix")))
	is_enabled = bool(d.get("is_enabled", true))
	burst_enabled = bool(d.get("burst_enabled", false))
	_apply_camera_optics_to_nodes()
	_emit_settings_snapshot()


func set_focal_length_mm(new_focal_mm: float) -> void:
	var clamped: float = spec.clamp_focal_mm(new_focal_mm)
	if is_equal_approx(clamped, focal_mm):
		return
	focal_mm = clamped
	aperture_f = spec.clamp_aperture_f(aperture_f, focal_mm)
	_apply_camera_optics_to_nodes()
	Signals.camera_lens_zoomed.emit(focal_mm)
	_emit_settings_snapshot()


func set_aperture_f(new_f: float) -> void:
	aperture_f = spec.clamp_aperture_f(new_f, focal_mm)
	_apply_camera_optics_to_nodes()
	Signals.camera_dial_adjusted.emit(&"aperture")
	_emit_settings_snapshot()


func set_shutter_speed_sec(target_s: float) -> void:
	var best_i: int = 0
	var best_err: float = 999.0
	for i: int in range(CameraCatalog.SHUTTER_STOPS_SEC.size()):
		var err: float = absf(log(CameraCatalog.SHUTTER_STOPS_SEC[i]) - log(maxf(target_s, 0.0001)))
		if err < best_err:
			best_err = err
			best_i = i
	shutter_idx = best_i
	Signals.camera_dial_adjusted.emit(&"shutter")
	_emit_settings_snapshot()


func set_iso_value(target_iso: int) -> void:
	var best_i: int = 0
	var best_err: int = 999999
	for i: int in range(CameraCatalog.ISO_STOPS.size()):
		var err: int = absi(CameraCatalog.ISO_STOPS[i] - target_iso)
		if err < best_err:
			best_err = err
			best_i = i
	iso_idx = best_i
	Signals.camera_dial_adjusted.emit(&"iso")
	_emit_settings_snapshot()


func set_ev_compensation(new_ev: float) -> void:
	ev_comp = clampf(snappedf(new_ev, 0.3333), -3.0, 3.0)
	Signals.camera_dial_adjusted.emit(&"ev")
	_emit_settings_snapshot()


func set_wb_preset(preset_id: StringName) -> void:
	var idx: int = CameraCatalog.WB_ORDER.find(preset_id)
	if idx >= 0:
		wb_idx = idx
		Signals.camera_dial_adjusted.emit(&"wb")
		_emit_settings_snapshot()


func set_focus_distance_manual_m(dist_m: float) -> void:
	af_mode = &"mf"
	af_locked = false
	focus_dist_m = clampf(dist_m, spec.min_focus_distance_m, 800.0)
	target_focus_dist_m = focus_dist_m
	_apply_camera_optics_to_nodes()
	Signals.camera_dial_adjusted.emit(&"focus_ring")
	Signals.camera_af_updated.emit(false, focus_dist_m, af_point_norm, &"")
	_emit_settings_snapshot()


func set_burst_mode(enabled: bool) -> void:
	burst_enabled = enabled
	Signals.camera_dial_adjusted.emit(&"burst")
	_emit_settings_snapshot()


func set_gallery_open(open_state: bool) -> void:
	if is_gallery_open == open_state:
		return
	is_gallery_open = open_state
	if not AppConfig.headless_mode:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if is_gallery_open else Input.MOUSE_MODE_CAPTURED
	Signals.gallery_toggled.emit(is_gallery_open)


func perform_autofocus() -> float:
	if af_mode == &"mf":
		return focus_dist_m
	_sync_capture_camera_transform()
	var w3d: World3D = get_world_3d()
	if w3d == null or w3d.direct_space_state == null or _capture_camera == null:
		return focus_dist_m

	var sp_id: StringName = &""
	var framed: PhotoSubjectInfo = detect_framed_subject()
	if framed.has_subject and not framed.is_occluded and framed.centroid_norm.distance_to(af_point_norm) < 0.22:
		target_focus_dist_m = clampf(framed.distance_m, spec.min_focus_distance_m, 450.0)
		focus_dist_m = target_focus_dist_m
		sp_id = framed.species_id
		af_locked = true
	else:
		var space: PhysicsDirectSpaceState3D = w3d.direct_space_state
		var origin: Vector3 = _capture_camera.global_position
		var ray_dir: Vector3 = _ray_direction_for_norm_point(af_point_norm)
		var q := PhysicsRayQueryParameters3D.create(
			origin,
			origin + ray_dir * 450.0,
			AppConfig.LAYER_PHOTO_SUBJECT | AppConfig.LAYER_TERRAIN | AppConfig.LAYER_ENVIRONMENT_STATIC
		)
		var hit: Dictionary = space.intersect_ray(q)
		if not hit.is_empty():
			var hit_pos: Vector3 = hit.get("position", origin)
			target_focus_dist_m = clampf(origin.distance_to(hit_pos), spec.min_focus_distance_m, 450.0)
			focus_dist_m = target_focus_dist_m
			var col: Object = hit.get("collider") as Object
			if col is Node and (col as Node).has_meta(&"species_id"):
				sp_id = (col as Node).get_meta(&"species_id") as StringName
			af_locked = true
		else:
			af_locked = false

	_last_framed_species = sp_id
	Signals.camera_af_updated.emit(af_locked, focus_dist_m, af_point_norm, sp_id)
	_emit_settings_snapshot()
	return focus_dist_m


## Fires the shutter. Rendering builds take the photo on the GPU one frame later and
## return null (the record arrives through `Signals.photo_evaluated`); headless runs
## capture synchronously and return the record.
func trigger_shutter_release() -> PhotoRecord:
	var first_rec: PhotoRecord = _shoot(0)
	if burst_enabled:
		_burst_remaining = maxi(0, spec.burst_max_frames - 1)
		_burst_cooldown_sec = 1.0 / maxf(spec.burst_fps, 1.0)
	return first_rec


func _shoot(burst_index: int) -> PhotoRecord:
	if _gpu_capture_available():
		_capture_gpu_photo(burst_index)
		return null
	return capture_photo(burst_index)


func _gpu_capture_available() -> bool:
	return not AppConfig.headless_mode and _post_viewport != null and _post_mat != null


## Renders the capture viewport for exactly this frame's camera transform (X11: the old
## path read the previous frame), with the post shader applied, then builds the record.
func _capture_gpu_photo(burst_index: int) -> void:
	if _gpu_capture_busy:
		return
	_gpu_capture_busy = true
	_sync_capture_camera_transform()
	_apply_camera_optics_to_nodes()
	_match_live_view_fov()
	_configure_post_uniforms(burst_index)
	_capture_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_post_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var full_img: Image = _post_viewport.get_texture().get_image() if is_instance_valid(_post_viewport) else null
	_gpu_capture_busy = false
	if full_img == null or full_img.is_empty():
		capture_photo(burst_index)
		return
	if full_img.get_format() != Image.FORMAT_RGB8:
		full_img.convert(Image.FORMAT_RGB8)
	capture_photo(burst_index, full_img)


## What you see is what you get: when the viewfinder is up, frame exactly the live FOV.
func _match_live_view_fov() -> void:
	if _capture_camera != null and is_viewfinder_raised and source_camera != null and is_instance_valid(source_camera):
		_capture_camera.fov = source_camera.fov


func _configure_post_uniforms(burst_index: int) -> void:
	var shutter_s: float = CameraCatalog.SHUTTER_STOPS_SEC[shutter_idx]
	var snap: Dictionary = get_settings_snapshot()
	var subj: PhotoSubjectInfo = detect_framed_subject()
	var full: Vector2i = full_capture_size()
	var subj_dist: float = subj.distance_m if subj.has_subject else focus_dist_m
	var mot_px: float = CameraOpticsMath.compute_subject_motion_blur_px(
		focal_mm, shutter_s, subj.subject_speed_mps if subj.has_subject else 0.0, subj_dist, full.x
	)
	var shk_px: float = CameraOpticsMath.compute_handheld_shake_blur_px(
		focal_mm, shutter_s, is_enabled, spec.is_stops, tripod_deployed, breath_holding
	) * float(full.x) / float(maxi(capture_width, 1))
	var shake_dir := Vector2(sin(float(_photo_seq_counter) * 2.3), cos(float(_photo_seq_counter) * 3.7)).normalized()
	_post_mat.set_shader_parameter(&"wb_gains", snap["wb_gains"] as Vector3)
	_post_mat.set_shader_parameter(&"exposure_gain", float(snap["exposure_gain"]))
	_post_mat.set_shader_parameter(&"vignette_strength", clampf(1.25 / maxf(aperture_f, 1.4), 0.08, 0.48))
	_post_mat.set_shader_parameter(&"iso_noise_sigma", float(snap["iso_noise_sigma"]))
	_post_mat.set_shader_parameter(&"noise_seed", float(_photo_seq_counter * 7 + burst_index))
	_post_mat.set_shader_parameter(&"shake_blur", shake_dir * minf(shk_px, 64.0) if shk_px >= 0.45 else Vector2.ZERO)
	var bb: Rect2 = subj.bbox_norm if subj.has_subject else Rect2()
	_post_mat.set_shader_parameter(&"subject_rect", Vector4(bb.position.x, bb.position.y, bb.size.x, bb.size.y))
	_post_mat.set_shader_parameter(&"subject_blur", subj.screen_velocity_dir * minf(mot_px, 96.0) if mot_px >= 0.65 else Vector2.ZERO)


static func full_capture_size() -> Vector2i:
	return FULL_CAPTURE_SIZES[clampi(int(AppConfig.quality_preset), 0, FULL_CAPTURE_SIZES.size() - 1)]


func capture_burst_immediate(frame_count: int = 3, step_sec: float = 0.16) -> Array[PhotoRecord]:
	var results: Array[PhotoRecord] = []
	var clamped_n: int = clampi(frame_count, 1, 6)
	for i: int in range(clamped_n):
		if i > 0 and GameClock != null:
			GameClock.set_time_hours(GameClock.hour_24 + step_sec / 3600.0)
		results.append(capture_photo(i))
	return results


func capture_photo(burst_index: int = 0, gpu_full_image: Image = null) -> PhotoRecord:
	if gpu_full_image == null:
		_sync_capture_camera_transform()
		_apply_camera_optics_to_nodes()
	_photo_seq_counter += 1

	var shutter_s: float = CameraCatalog.SHUTTER_STOPS_SEC[shutter_idx]
	var iso_val: int = CameraCatalog.ISO_STOPS[iso_idx]
	var wb_preset: StringName = CameraCatalog.WB_ORDER[wb_idx]
	var wb_kelvin: int = int(CameraCatalog.WB_PRESETS[wb_preset])

	var hour_24: float = GameClock.hour_24 if GameClock != null else 8.5
	var phase_id: StringName = GameClock.get_phase() if GameClock != null else &"day"
	var weather_id: StringName = GameClock.weather_id if GameClock != null else &"clear"
	var weather_int: float = GameClock.weather_intensity if GameClock != null else 0.0

	var subj: PhotoSubjectInfo = detect_framed_subject()

	var scene_kelvin: int = CameraOpticsMath.estimate_scene_kelvin(hour_24, weather_id)
	var scene_ev: float = CameraOpticsMath.compute_scene_ev100(hour_24, weather_id, weather_int)
	var exp_gain: float = CameraOpticsMath.compute_exposure_gain_ratio(shutter_s, aperture_f, iso_val, ev_comp, scene_ev)
	var wb_gains: Vector3 = CameraOpticsMath.compute_wb_rgb_gains(wb_kelvin, scene_kelvin)
	var subj_dist: float = subj.distance_m if subj.has_subject else focus_dist_m
	var coc_mm: float = CameraOpticsMath.compute_coc_mm(focal_mm, aperture_f, focus_dist_m, subj_dist)
	var mot_px: float = CameraOpticsMath.compute_subject_motion_blur_px(
		focal_mm, shutter_s, subj.subject_speed_mps if subj.has_subject else 0.0, subj_dist, capture_width
	)
	var shk_px: float = CameraOpticsMath.compute_handheld_shake_blur_px(
		focal_mm, shutter_s, is_enabled, spec.is_stops, tripod_deployed, breath_holding
	)
	var iso_sig: float = CameraOpticsMath.compute_iso_noise_sigma(iso_val, spec.base_iso)
	var jitter := Vector2.ZERO
	if shk_px > 1.2:
		jitter = Vector2(sin(float(_photo_seq_counter) * 2.3), cos(float(_photo_seq_counter) * 3.7)) * (shk_px * 0.45)

	var processed_img: Image
	if gpu_full_image != null:
		# The GPU already applied the full photo look: score a downscaled copy of it.
		processed_img = gpu_full_image.duplicate() as Image
		processed_img.resize(capture_width, capture_height, Image.INTERPOLATE_LANCZOS)
	else:
		var cam_pitch: float = _capture_camera.global_rotation.x if _capture_camera != null else 0.0
		var buffers: Dictionary = SceneFrameSynthesizer.build_frame_buffers(
			capture_width, capture_height, _grab_viewport_image(), subj, hour_24, weather_id, cam_pitch
		)
		processed_img = OpticalPostProcessor.process_capture(
			buffers["image"] as Image,
			buffers["depth"] as PackedFloat32Array,
			buffers["subject_mask"] as PackedByteArray,
			{
				"wb_gains": wb_gains,
				"exposure_gain": exp_gain,
				"focal_mm": focal_mm,
				"aperture_f": aperture_f,
				"focus_dist_m": focus_dist_m,
				"motion_blur_px": mot_px,
				"shake_blur_px": shk_px,
				"motion_dir": subj.screen_velocity_dir,
				"iso_noise_sigma": iso_sig,
				"rng_seed": 20261205 + _photo_seq_counter * 131 + burst_index * 17,
				"jitter_px": jitter,
			}
		)

	var rec: PhotoRecord = _populate_photo_record(
		processed_img, subj, shutter_s, iso_val, wb_preset, wb_kelvin,
		burst_index, hour_24, phase_id, weather_id, coc_mm, mot_px, shk_px, exp_gain
	)
	rec.full_image = gpu_full_image
	PhotoEvaluator.evaluate_photo(rec, scene_kelvin)
	gallery_store.save_photo(rec)

	var cam_pos: Vector3 = _capture_camera.global_position if _capture_camera != null else global_position
	Signals.camera_shutter_fired.emit(burst_index > 0, shutter_s, focal_mm)
	Signals.noise_emitted.emit(cam_pos, 0.22 if burst_index == 0 else 0.26, &"camera_shutter")
	Signals.photo_captured.emit(rec.photo_id, subj.species_id, rec.total_score)
	Signals.photo_evaluated.emit(rec)
	_emit_settings_snapshot()
	return rec


func detect_framed_subject() -> PhotoSubjectInfo:
	var info := PhotoSubjectInfo.new()
	if _capture_camera == null or not is_inside_tree():
		return info

	var candidates: Array[CollisionObject3D] = _gather_subject_colliders()
	var best_score: float = -1.0
	var cam_xf: Transform3D = _capture_camera.global_transform
	var cam_fwd: Vector3 = -cam_xf.basis.z
	var vfov_rad: float = deg_to_rad(_capture_camera.fov)
	var tan_half_v: float = maxf(tan(vfov_rad * 0.5), 0.005)
	var aspect: float = float(capture_width) / float(maxi(capture_height, 1))
	var tan_half_h: float = tan_half_v * aspect

	for body: CollisionObject3D in candidates:
		var rel: Vector3 = body.global_position - cam_xf.origin
		var dist: float = rel.length()
		if dist < 0.8 or dist > 380.0:
			continue
		if cam_fwd.dot(rel / dist) <= 0.15:
			continue

		var sp_res: SpeciesResource = body.get("species") as SpeciesResource
		var sh_h: float = sp_res.shoulder_height_m if sp_res != null else 0.75
		var b_len: float = sp_res.body_length_m if sp_res != null else 1.1
		var center_w: Vector3 = body.global_position + Vector3(0.0, sh_h * 0.55, 0.0)
		var local_pt: Vector3 = cam_xf.affine_inverse() * center_w
		if local_pt.z >= -0.2:
			continue
		var depth_z: float = -local_pt.z
		var u: float = 0.5 + (local_pt.x / (depth_z * tan_half_h)) * 0.5
		var v: float = 0.5 - (local_pt.y / (depth_z * tan_half_v)) * 0.5
		if u < -0.10 or u > 1.10 or v < -0.10 or v > 1.10:
			continue

		var half_w_u: float = clampf((b_len * 0.55) / (depth_z * tan_half_h * 2.0), 0.015, 0.48)
		var half_h_v: float = clampf((sh_h * 0.65) / (depth_z * tan_half_v * 2.0), 0.015, 0.48)
		var rank: float = (1.0 - clampf(Vector2(u - 0.5, v - 0.5).length(), 0.0, 1.0)) / maxf(dist * 0.03, 0.5)
		if rank > best_score:
			best_score = rank
			_fill_subject_info_from_node(info, body, sp_res, center_w, dist, u, v, half_w_u, half_h_v, cam_xf)

	return info


func get_settings_snapshot() -> Dictionary:
	var shutter_s: float = CameraCatalog.SHUTTER_STOPS_SEC[shutter_idx]
	var wb_preset: StringName = CameraCatalog.WB_ORDER[wb_idx]
	var wb_k: int = int(CameraCatalog.WB_PRESETS[wb_preset])
	var hour_24: float = GameClock.hour_24 if GameClock != null else 8.5
	var w_id: StringName = GameClock.weather_id if GameClock != null else &"clear"
	var w_int: float = GameClock.weather_intensity if GameClock != null else 0.0
	var scene_k: int = CameraOpticsMath.estimate_scene_kelvin(hour_24, w_id)
	var scene_ev: float = CameraOpticsMath.compute_scene_ev100(hour_24, w_id, w_int)
	var iso_val: int = CameraCatalog.ISO_STOPS[iso_idx]
	return {
		"body_name": spec.body_name,
		"body_id": active_body_id,
		"lens_id": spec.lens_id,
		"lens_name": spec.lens_name,
		"focal_mm": focal_mm,
		"aperture_f": aperture_f,
		"shutter_s": shutter_s,
		"shutter_label": CameraCatalog.SHUTTER_LABELS[shutter_idx],
		"iso": iso_val,
		"ev_comp": ev_comp,
		"wb_preset": wb_preset,
		"wb_kelvin": wb_k if wb_k > 0 else scene_k,
		"wb_gains": CameraOpticsMath.compute_wb_rgb_gains(wb_k, scene_k),
		"vfov_deg": spec.vertical_fov_deg(focal_mm, focus_dist_m),
		"exposure_gain": CameraOpticsMath.compute_exposure_gain_ratio(shutter_s, aperture_f, iso_val, ev_comp, scene_ev),
		"iso_noise_sigma": CameraOpticsMath.compute_iso_noise_sigma(iso_val, spec.base_iso),
		"af_mode": af_mode,
		"focus_dist_m": focus_dist_m,
		"af_locked": af_locked,
		"af_point_norm": af_point_norm,
		"metering_mode": metering_mode,
		"is_enabled": is_enabled,
		"burst_enabled": burst_enabled,
		"histogram_visible": histogram_visible,
		"battery_pct": battery_pct,
		"remaining_shots": maxi(0, max_card_shots - gallery_store.records.size()),
		"subject_species": _last_framed_species,
	}


func cycle_af_mode() -> void:
	if af_mode == &"af_s":
		af_mode = &"af_c"
	elif af_mode == &"af_c":
		af_mode = &"mf"
		af_locked = false
	else:
		af_mode = &"af_s"
	Signals.camera_dial_adjusted.emit(&"af_mode")
	_emit_settings_snapshot()


func _fill_subject_info_from_node(
	info: PhotoSubjectInfo,
	body: CollisionObject3D,
	sp_res: SpeciesResource,
	center_w: Vector3,
	dist: float,
	u: float,
	v: float,
	half_w_u: float,
	half_h_v: float,
	cam_xf: Transform3D
) -> void:
	info.has_subject = true
	info.species_id = sp_res.species_id if sp_res != null else (body.get_meta(&"species_id", &"unknown") as StringName)
	info.common_name = sp_res.common_name if sp_res != null else String(info.species_id).capitalize()
	info.behavior_tag = body.get("current_behavior_tag") as StringName if body.get("current_behavior_tag") != null else &"idle"
	var hsm_obj: Object = body.get("alert_hsm") as Object
	info.alert_state = hsm_obj.get("current_alert_id") as StringName if hsm_obj != null else &"calm"
	info.distance_m = dist

	var vel_xz_v: Variant = body.get("velocity_xz")
	var vel_xz: Vector2 = vel_xz_v as Vector2 if vel_xz_v is Vector2 else Vector2.ZERO
	var vel_3d := Vector3(vel_xz.x, 0.0, vel_xz.y)
	var cam_local_vel: Vector3 = cam_xf.basis.inverse() * vel_3d
	info.subject_speed_mps = Vector2(cam_local_vel.x, cam_local_vel.y).length()
	info.screen_velocity_dir = Vector2(cam_local_vel.x, -cam_local_vel.y).normalized() if info.subject_speed_mps > 0.02 else Vector2(1.0, 0.0)

	var x0: float = clampf(u - half_w_u, 0.0, 0.98)
	var y0: float = clampf(v - half_h_v, 0.0, 0.98)
	var x1: float = clampf(u + half_w_u, x0 + 0.02, 1.0)
	var y1: float = clampf(v + half_h_v, y0 + 0.02, 1.0)
	info.bbox_norm = Rect2(x0, y0, x1 - x0, y1 - y0)
	info.centroid_norm = Vector2(clampf(u, 0.0, 1.0), clampf(v, 0.0, 1.0))

	# Occlusion raycast against terrain & static cover
	info.is_occluded = false
	if get_world_3d() != null and get_world_3d().direct_space_state != null:
		var q := PhysicsRayQueryParameters3D.create(
			cam_xf.origin, center_w, AppConfig.LAYER_TERRAIN | AppConfig.LAYER_ENVIRONMENT_STATIC
		)
		info.is_occluded = not get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	info.visible_fraction = 0.0 if info.is_occluded else 1.0

	var eye_diff: float = absf(cam_xf.origin.y - center_w.y)
	info.eye_level_score = clampf(1.0 - eye_diff / 3.5, 0.15, 1.0)
	info.rarity_weight = sp_res.rarity_weight if sp_res != null else 1.0
	info.comfort_distance_m = sp_res.comfort_distance_m if sp_res != null else 35.0
	info.was_spooked = (info.alert_state == &"flee")
	if sp_res != null:
		info.coat_color = sp_res.primary_coat_color
		info.secondary_color = sp_res.secondary_coat_color


func _gather_subject_colliders() -> Array[CollisionObject3D]:
	var found: Array[CollisionObject3D] = []
	var root_n: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	_collect_subjects_recursive(root_n, found)
	return found


func _collect_subjects_recursive(node: Node, out: Array[CollisionObject3D]) -> void:
	if node is CollisionObject3D:
		var co: CollisionObject3D = node as CollisionObject3D
		if (co.collision_layer & AppConfig.LAYER_PHOTO_SUBJECT) != 0:
			out.append(co)
	for child: Node in node.get_children():
		_collect_subjects_recursive(child, out)


func _populate_photo_record(
	img: Image,
	subj: PhotoSubjectInfo,
	shutter_s: float,
	iso_val: int,
	wb_preset: StringName,
	wb_k: int,
	burst_idx: int,
	hour_24: float,
	phase_id: StringName,
	weather_id: StringName,
	coc_mm: float,
	mot_px: float,
	shk_px: float,
	exp_gain: float
) -> PhotoRecord:
	var rec := PhotoRecord.new()
	rec.photo_id = StringName("wf_%04d_b%d" % [_photo_seq_counter, burst_idx])
	rec.timestamp_iso = Time.get_datetime_string_from_system(true)
	rec.game_hour_24 = hour_24
	rec.day_phase = phase_id
	rec.weather_id = weather_id
	var c_pos: Vector3 = _capture_camera.global_position if _capture_camera != null else global_position
	rec.world_position = c_pos
	rec.biome_id = ReserveLayout.sample_biome(c_pos.x, c_pos.z)
	rec.body_name = spec.body_name
	rec.lens_id = spec.lens_id
	rec.lens_name = spec.lens_name
	rec.focal_mm = focal_mm
	rec.aperture_f = aperture_f
	rec.shutter_s = shutter_s
	rec.shutter_label = CameraCatalog.format_shutter_label(shutter_s)
	rec.iso = iso_val
	rec.ev_comp = ev_comp
	rec.wb_preset = wb_preset
	rec.wb_kelvin = wb_k
	rec.af_mode = af_mode
	rec.focus_dist_m = focus_dist_m
	rec.metering_mode = metering_mode
	rec.is_enabled = is_enabled
	rec.tripod_used = tripod_deployed
	rec.breath_held = breath_holding
	rec.burst_index = burst_idx
	rec.captured_image = img
	rec.subject = subj
	rec.coc_mm = coc_mm
	rec.motion_blur_px = mot_px
	rec.shake_blur_px = shk_px
	rec.exposure_gain_ratio = exp_gain
	return rec


func _handle_mouse_wheel_optics(mb: InputEventMouseButton) -> void:
	var step_dir: float = 1.0 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else (-1.0 if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN else 0.0)
	if step_dir == 0.0:
		return
	if mb.shift_pressed or af_mode == &"mf":
		set_focus_distance_manual_m(focus_dist_m * (1.0 + step_dir * 0.08))
	else:
		set_focal_length_mm(focal_mm + step_dir * 25.0)


func _handle_dial_hotkeys(ke: InputEventKey) -> void:
	match ke.keycode:
		KEY_BRACKETLEFT:
			shutter_idx = mini(shutter_idx + 1, CameraCatalog.SHUTTER_STOPS_SEC.size() - 1)
			Signals.camera_dial_adjusted.emit(&"shutter")
		KEY_BRACKETRIGHT:
			shutter_idx = maxi(shutter_idx - 1, 0)
			Signals.camera_dial_adjusted.emit(&"shutter")
		KEY_SEMICOLON:
			_step_aperture(-1)
		KEY_APOSTROPHE:
			_step_aperture(1)
		KEY_COMMA:
			iso_idx = maxi(iso_idx - 1, 0)
			Signals.camera_dial_adjusted.emit(&"iso")
		KEY_PERIOD:
			iso_idx = mini(iso_idx + 1, CameraCatalog.ISO_STOPS.size() - 1)
			Signals.camera_dial_adjusted.emit(&"iso")
		KEY_MINUS:
			set_ev_compensation(ev_comp - 0.3333)
			return
		KEY_EQUAL:
			set_ev_compensation(ev_comp + 0.3333)
			return
		KEY_N:
			# White balance moved off K, which is the wildlife call (#11, X1).
			wb_idx = (wb_idx + 1) % CameraCatalog.WB_ORDER.size()
			Signals.camera_dial_adjusted.emit(&"wb")
		KEY_M:
			return
		_:
			return
	_emit_settings_snapshot()


func _step_aperture(dir: int) -> void:
	var cur_i: int = 0
	var best_d: float = 999.0
	for i: int in range(CameraCatalog.APERTURE_STOPS_F.size()):
		var d: float = absf(CameraCatalog.APERTURE_STOPS_F[i] - aperture_f)
		if d < best_d:
			best_d = d
			cur_i = i
	var next_i: int = clampi(cur_i + dir, 0, CameraCatalog.APERTURE_STOPS_F.size() - 1)
	set_aperture_f(CameraCatalog.APERTURE_STOPS_F[next_i])


func _ray_direction_for_norm_point(norm_pt: Vector2) -> Vector3:
	if _capture_camera == null:
		return Vector3.FORWARD
	var vfov: float = deg_to_rad(_capture_camera.fov)
	var th_v: float = tan(vfov * 0.5)
	var th_h: float = th_v * (float(capture_width) / float(maxi(capture_height, 1)))
	var local_dir := Vector3(
		(norm_pt.x - 0.5) * 2.0 * th_h,
		(0.5 - norm_pt.y) * 2.0 * th_v,
		-1.0
	).normalized()
	return (_capture_camera.global_transform.basis * local_dir).normalized()


func _grab_viewport_image() -> Image:
	if AppConfig.headless_mode or _capture_viewport == null:
		return null
	var tex: ViewportTexture = _capture_viewport.get_texture()
	if tex == null:
		return null
	return tex.get_image()


## Capture chain (#15, #23): a 2D post viewport whose child is the 3D capture viewport, so
## one UPDATE_ONCE renders the 3D frame first and the post shader over it in the same
## frame. Nothing renders until the shutter fires (it used to render every frame while
## the camera was raised). Full resolution and MSAA follow the quality preset.
func _build_capture_viewport() -> void:
	var preset: int = clampi(int(AppConfig.quality_preset), 0, 3)
	var full: Vector2i = full_capture_size()
	_post_viewport = SubViewport.new()
	_post_viewport.name = "PhotoPostViewport"
	_post_viewport.size = full
	_post_viewport.disable_3d = true
	_post_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_post_viewport)

	_capture_viewport = SubViewport.new()
	_capture_viewport.name = "OpticalCaptureViewport"
	_capture_viewport.size = full if not AppConfig.headless_mode else Vector2i(capture_width, capture_height)
	if get_viewport() != null and get_viewport().find_world_3d() != null:
		_capture_viewport.world_3d = get_viewport().find_world_3d()
	_capture_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_capture_viewport.msaa_3d = [Viewport.MSAA_2X, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_4X][preset] as Viewport.MSAA
	_capture_viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	_capture_viewport.use_taa = false
	_post_viewport.add_child(_capture_viewport)

	var sh: Shader = load(CAPTURE_POST_SHADER_PATH) as Shader if ResourceLoader.exists(CAPTURE_POST_SHADER_PATH) else null
	if sh != null and not AppConfig.headless_mode:
		_post_mat = ShaderMaterial.new()
		_post_mat.shader = sh
		_post_rect = TextureRect.new()
		_post_rect.name = "PhotoPost"
		_post_rect.texture = _capture_viewport.get_texture()
		_post_rect.material = _post_mat
		_post_rect.stretch_mode = TextureRect.STRETCH_SCALE
		_post_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_post_rect.size = Vector2(full)
		_post_viewport.add_child(_post_rect)

	_cam_attributes = CameraAttributesPractical.new()
	_cam_attributes.dof_blur_far_enabled = true
	_cam_attributes.dof_blur_near_enabled = true

	_capture_camera = Camera3D.new()
	_capture_camera.name = "OpticalCaptureCamera3D"
	_capture_camera.attributes = _cam_attributes
	_capture_camera.near = 0.15
	# The horizon ridges reach r 4.2 km: photos must keep them (X10).
	_capture_camera.far = CAPTURE_FAR_M
	_capture_viewport.add_child(_capture_camera)
	_apply_camera_optics_to_nodes()


func _sync_capture_camera_transform() -> void:
	if _capture_camera == null:
		return
	if _cam_attributes != null:
		_cam_attributes.exposure_multiplier = capture_exposure_compensation(AppConfig.brightness)
	if source_camera != null and is_instance_valid(source_camera):
		_capture_camera.global_transform = source_camera.global_transform
	else:
		_capture_camera.global_transform = global_transform


## The display Brightness setting scales the shared environment's tonemap exposure;
## the capture camera cancels it so photos (and their exposure score) are unaffected.
static func capture_exposure_compensation(display_brightness: float) -> float:
	return 1.0 / maxf(display_brightness, 0.05)


func _apply_camera_optics_to_nodes() -> void:
	var vfov: float = clampf(
		spec.vertical_fov_deg(focal_mm, focus_dist_m),
		AppConfig.MIN_OPTICAL_TELEPHOTO_VFOV_DEG,
		AppConfig.MAX_COMFORT_FOV_DEG
	)
	if _capture_camera != null:
		_capture_camera.fov = vfov
	if _cam_attributes != null:
		var band: float = clampf(focus_dist_m * aperture_f * 0.045, 0.4, 45.0)
		_cam_attributes.dof_blur_far_distance = focus_dist_m + band
		_cam_attributes.dof_blur_near_distance = maxf(0.25, focus_dist_m - band)
		_cam_attributes.dof_blur_amount = clampf(0.28 / maxf(aperture_f / 2.8, 1.0), 0.03, 0.28)


func _emit_settings_snapshot() -> void:
	Signals.camera_settings_changed.emit(get_settings_snapshot())


func _connect_signals() -> void:
	Signals.equipment_changed.connect(_on_equipment_changed)
	Signals.tripod_state_changed.connect(_on_tripod_state_changed)
	Signals.breath_hold_changed.connect(_on_breath_hold_changed)
	Signals.field_guide_toggled.connect(_on_field_guide_toggled)
	Signals.gear_equipped.connect(_on_gear_equipped)


func _disconnect_signals() -> void:
	if Signals.equipment_changed.is_connected(_on_equipment_changed):
		Signals.equipment_changed.disconnect(_on_equipment_changed)
	if Signals.tripod_state_changed.is_connected(_on_tripod_state_changed):
		Signals.tripod_state_changed.disconnect(_on_tripod_state_changed)
	if Signals.breath_hold_changed.is_connected(_on_breath_hold_changed):
		Signals.breath_hold_changed.disconnect(_on_breath_hold_changed)
	if Signals.field_guide_toggled.is_connected(_on_field_guide_toggled):
		Signals.field_guide_toggled.disconnect(_on_field_guide_toggled)
	if Signals.gear_equipped.is_connected(_on_gear_equipped):
		Signals.gear_equipped.disconnect(_on_gear_equipped)


func _on_field_guide_toggled(open_state: bool) -> void:
	is_field_guide_open = open_state


func _on_gear_equipped(item_id: StringName, category: StringName) -> void:
	if category == &"lens" and CameraCatalog.LENS_SPECS.has(item_id):
		equip_lens(item_id)
		equip_body(active_body_id)
	elif category == &"body" and CameraCatalog.BODY_SPECS.has(item_id):
		equip_body(item_id)


func _on_equipment_changed(equip_id: StringName, is_raised: bool) -> void:
	is_viewfinder_raised = is_raised and equip_id == &"camera"
	if is_viewfinder_raised and af_mode != &"mf":
		perform_autofocus()
	_emit_settings_snapshot()


func _on_tripod_state_changed(deployed: bool, _pos: Vector3) -> void:
	tripod_deployed = deployed
	_emit_settings_snapshot()


func _on_breath_hold_changed(holding: bool, _ratio: float) -> void:
	breath_holding = holding
