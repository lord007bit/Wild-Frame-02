class_name PlayerController
extends CharacterBody3D
## First-person state-machine character controller for WILD FRAME (PLAN.md §3, §18, §23).
## Integrates locomotion states (Idle/Walk/Sprint/Crouch/Careful/Air/Photo/Binoculars),
## terrain-aware slope handling, ceiling-safe crouching, kinematic ledge mantling,
## stamina + breath-hold steadiness, surface-varying footsteps/noise, physical
## equipment raise/lower, and context interaction.

## Authored stair ramps may be steeper than the terrain walk limit.
const STAIRS_MAX_SLOPE_DEG: float = 50.0
## The interaction ray refreshes every N physics ticks (focus prompt); `E` always re-casts.
const FOCUS_REFRESH_TICKS: int = 4  # 15 Hz at 60 physics ticks (#23)

@export var movement_config: PlayerMovementConfig

var state_machine: PlayerStateMachine = PlayerStateMachine.new()
var stamina_breath: PlayerStaminaBreath
var surface_noise: PlayerSurfaceNoise
var camera_rig: PlayerCameraRig
var seat_controller: PlayerSeatController
var tripod_mount: TripodMount

var is_crouched: bool = false
var is_mantling: bool = false
## Stage 8: seated at the cruiser wheel. Locomotion, equipment and interaction are
## suspended (the bootstrap owns the drive inputs); look and heading updates continue.
var is_seated: bool = false

var _collision_shape: CollisionShape3D
var _capsule: CapsuleShape3D
var _was_grounded: bool = false
var _peak_downward_speed_mps: float = 0.0
var _mantle_elapsed_sec: float = 0.0
var _mantle_start_pos: Vector3 = Vector3.ZERO
var _mantle_target_pos: Vector3 = Vector3.ZERO
var _heading_emit_accum_sec: float = 0.0
## Seconds left during which an authored stair ramp (meta `is_stairs`) was touched; the
## floor limit is relaxed only then so tower/porch flights climb but hillsides do not.
var _stairs_contact_sec: float = 0.0
var _focus_tick: int = 0
var _has_captured_mouse: bool = false

# Synthetic input state for deterministic headless verification
var _use_synthetic_input: bool = false
var _synth: Dictionary = {}


func _ready() -> void:
	if movement_config == null:
		movement_config = load("res://data/movement/default_movement_config.tres") as PlayerMovementConfig
	if movement_config == null:
		movement_config = PlayerMovementConfig.new()

	_configure_character_body()
	_ensure_subnodes()
	stamina_breath.setup(movement_config)
	if not AppConfig.headless_mode:
		camera_rig.camera.make_current()


func _unhandled_input(event: InputEvent) -> void:
	if _use_synthetic_input:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_has_captured_mouse = true
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		var look: Vector2 = scaled_look_delta(mm.relative, camera_rig.equipment_rig.active_equipment != PlayerEquipmentRig.EQUIP_NONE)
		if seat_controller != null and seat_controller.active and seat_controller.seat_kind == PlayerSeatController.SCOPE_KIND:
			look *= minf(1.0, 1.5 / maxf(seat_controller.magnification, 1.0))
		camera_rig.apply_look_delta(look.x, look.y)
	elif event is InputEventMouseButton and event.is_pressed():
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and not AppConfig.headless_mode and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			_has_captured_mouse = true
	elif event.is_action_pressed("ui_cancel") and not AppConfig.headless_mode:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Mouse motion -> (yaw, pitch) radians: look sensitivity, the viewfinder multiplier
## while a camera or binoculars are raised, and the invert-Y setting.
static func scaled_look_delta(relative: Vector2, optics_raised: bool) -> Vector2:
	var sens: float = AppConfig.mouse_sensitivity * (AppConfig.viewfinder_sensitivity if optics_raised else 1.0)
	var y_sign: float = 1.0 if AppConfig.invert_look_y else -1.0
	return Vector2(-relative.x * sens, relative.y * sens * y_sign)


func _physics_process(delta: float) -> void:
	step_simulation(delta)


func step_simulation(delta: float) -> void:
	_tick_flashlight(delta)
	if is_seated:
		velocity = Vector3.ZERO
		if seat_controller != null and seat_controller.active:
			_tick_prop_seat(delta)
		camera_rig.equipment_rig.tick(delta, global_position)
		tripod_mount.tick(delta)
		_emit_heading_periodic(delta)
		return
	var move_vec: Vector2 = _read_move_vector()
	var wants_crouch: bool = _read_action_pressed(&"crouch")
	var wants_sprint: bool = _read_action_pressed(&"sprint")
	var wants_careful: bool = _read_action_pressed(&"careful_step")
	var wants_jump: bool = _read_action_just_pressed(&"jump")
	var wants_hold_breath: bool = _read_action_pressed(&"hold_breath")
	var lean_axis: float = _read_lean_axis()

	_handle_equipment_and_interact_inputs()

	if is_mantling:
		_tick_mantle(delta)
		return

	var grounded_now: bool = is_on_floor()
	if wants_crouch:
		is_crouched = true
	elif is_crouched and _has_standing_headroom():
		is_crouched = false
	_update_capsule_dimensions(delta)

	if wants_jump:
		if _try_start_mantle(move_vec):
			return
		if grounded_now and not is_crouched and camera_rig.equipment_rig.active_equipment == PlayerEquipmentRig.EQUIP_NONE:
			velocity.y = movement_config.jump_velocity
			grounded_now = false

	var next_state: StringName = state_machine.evaluate_next_state(
		grounded_now,
		move_vec,
		wants_sprint,
		is_crouched,
		wants_careful,
		stamina_breath.can_sprint(),
		camera_rig.equipment_rig.active_equipment
	)
	state_machine.transition_to(next_state)

	var surface_speed_mult: float = (
		SurfaceCatalog.get_profile(surface_noise.current_surface_id).speed_multiplier
		if surface_noise.current_surface_id != &""
		else 1.0
	)
	_apply_locomotion_velocity(delta, grounded_now, move_vec, surface_speed_mult)

	if not grounded_now:
		_peak_downward_speed_mps = maxf(_peak_downward_speed_mps, -velocity.y)

	move_and_slide()
	_clamp_steep_wall_push()

	var grounded_after: bool = is_on_floor()
	if grounded_after and not _was_grounded and _peak_downward_speed_mps > 1.8:
		var fwd: Vector3 = -Basis(Vector3.UP, camera_rig.yaw_rad).z
		surface_noise.emit_landing_impact(_peak_downward_speed_mps, global_position, fwd, movement_config)
		camera_rig.register_landing_dip(_peak_downward_speed_mps, movement_config)
		_peak_downward_speed_mps = 0.0
	elif grounded_after:
		_peak_downward_speed_mps = 0.0
	_was_grounded = grounded_after

	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	var fwd_dir: Vector3 = -Basis(Vector3.UP, camera_rig.yaw_rad).z
	surface_noise.update_surface_and_steps(
		delta, global_position, fwd_dir, grounded_after, horiz_speed,
		state_machine.current_state, is_crouched, state_machine, movement_config
	)

	var optics_open: bool = camera_rig.equipment_rig.active_equipment != PlayerEquipmentRig.EQUIP_NONE
	stamina_breath.tick(delta, state_machine.current_state, horiz_speed, wants_hold_breath, optics_open, movement_config)
	camera_rig.equipment_rig.tick(delta, global_position)
	_focus_tick += 1
	if _focus_tick >= FOCUS_REFRESH_TICKS:
		_focus_tick = 0
		camera_rig.interactor.update_focus()

	var local_vel: Vector3 = Basis(Vector3.UP, -camera_rig.yaw_rad) * velocity
	camera_rig.tick_camera(
		delta, grounded_after, is_crouched, local_vel, lean_axis,
		stamina_breath, get_world_3d(), get_rid(), movement_config
	)
	_emit_heading_periodic(delta)


func set_synthetic_input(inputs: Dictionary) -> void:
	_use_synthetic_input = true
	_synth = inputs.duplicate()


func clear_synthetic_input() -> void:
	_use_synthetic_input = false
	_synth.clear()


func get_current_state() -> StringName:
	return state_machine.current_state


func _apply_locomotion_velocity(
	delta: float,
	grounded: bool,
	move_vec: Vector2,
	surface_speed_mult: float
) -> void:
	var yaw_basis: Basis = Basis(Vector3.UP, camera_rig.yaw_rad)
	var wish_dir: Vector3 = (yaw_basis * Vector3(move_vec.x, 0.0, move_vec.y))
	if wish_dir.length_squared() > 1.0:
		wish_dir = wish_dir.normalized()

	var base_speed: float = state_machine.target_speed_for_state(
		state_machine.current_state, is_crouched, move_vec.length(), movement_config
	)
	var slope_scale: float = _compute_slope_speed_scale(grounded, wish_dir)
	var target_vel_xz: Vector3 = wish_dir * (base_speed * surface_speed_mult * slope_scale)

	var cur_xz: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	var accel_rate: float = movement_config.air_control_accel
	if grounded:
		accel_rate = movement_config.ground_accel if target_vel_xz.length_squared() > 0.01 else movement_config.ground_decel
	var next_xz: Vector3 = cur_xz.move_toward(target_vel_xz, accel_rate * delta)
	velocity.x = next_xz.x
	velocity.z = next_xz.z

	if not grounded:
		velocity.y -= movement_config.gravity_mps2 * delta
	elif velocity.y <= 0.0:
		velocity.y = -0.50


func _compute_slope_speed_scale(grounded: bool, wish_dir: Vector3) -> float:
	if not grounded or wish_dir.length_squared() < 0.01:
		return 1.0
	var n: Vector3 = get_floor_normal()
	var slope_rad: float = acos(clampf(n.dot(Vector3.UP), -1.0, 1.0))
	if slope_rad < 0.05:
		return 1.0
	var uphill_horiz: Vector3 = Vector3(-n.x, 0.0, -n.z)
	if uphill_horiz.length_squared() < 0.001:
		return 1.0
	var uphill_alignment: float = wish_dir.normalized().dot(uphill_horiz.normalized())
	if uphill_alignment <= 0.0:
		return 1.0
	var max_rad: float = maxf(deg_to_rad(movement_config.max_slope_deg), 0.1)
	var t: float = clampf(slope_rad / max_rad, 0.0, 1.0) * uphill_alignment
	return lerpf(1.0, movement_config.uphill_min_speed_scale, t)


func _clamp_steep_wall_push() -> void:
	var touched_stairs: bool = false
	for i: int in range(get_slide_collision_count()):
		var col: KinematicCollision3D = get_slide_collision(i)
		if col == null:
			continue
		var collider: Object = col.get_collider()
		if collider != null and collider.has_meta(&"is_stairs"):
			touched_stairs = true
			continue
		var n: Vector3 = col.get_normal()
		var angle_rad: float = acos(clampf(n.dot(Vector3.UP), -1.0, 1.0))
		if angle_rad > deg_to_rad(movement_config.max_slope_deg) + 0.02 and angle_rad < PI * 0.55:
			if velocity.y > 0.0:
				velocity.y = 0.0
	_stairs_contact_sec = 0.35 if touched_stairs else maxf(_stairs_contact_sec - get_physics_process_delta_time(), 0.0)
	var limit_deg: float = maxf(movement_config.max_slope_deg, STAIRS_MAX_SLOPE_DEG) if _stairs_contact_sec > 0.0 else movement_config.max_slope_deg
	floor_max_angle = deg_to_rad(limit_deg)


func _has_standing_headroom() -> bool:
	var w3d: World3D = get_world_3d()
	if w3d == null or w3d.direct_space_state == null:
		return true
	var space: PhysicsDirectSpaceState3D = w3d.direct_space_state
	var mask: int = AppConfig.LAYER_TERRAIN | AppConfig.LAYER_ENVIRONMENT_STATIC
	var r: float = movement_config.capsule_radius * 0.82
	var start_y: float = movement_config.crouching_height * 0.65
	var top_y: float = movement_config.standing_height + 0.04
	var offsets: Array[Vector3] = [
		Vector3.ZERO,
		Vector3(r, 0.0, 0.0),
		Vector3(-r, 0.0, 0.0),
		Vector3(0.0, 0.0, r),
		Vector3(0.0, 0.0, -r),
	]
	for off: Vector3 in offsets:
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			global_position + off + Vector3(0.0, start_y, 0.0),
			global_position + off + Vector3(0.0, top_y, 0.0),
			mask
		)
		q.exclude = [get_rid()]
		if not space.intersect_ray(q).is_empty():
			return false
	return true


func _try_start_mantle(move_vec: Vector2) -> bool:
	if move_vec.y > -0.2 or camera_rig.equipment_rig.active_equipment != PlayerEquipmentRig.EQUIP_NONE:
		return false
	var w3d: World3D = get_world_3d()
	if w3d == null or w3d.direct_space_state == null:
		return false
	var space: PhysicsDirectSpaceState3D = w3d.direct_space_state
	var mask: int = AppConfig.LAYER_TERRAIN | AppConfig.LAYER_ENVIRONMENT_STATIC
	var fwd: Vector3 = -Basis(Vector3.UP, camera_rig.yaw_rad).z

	# 1. Probe forward obstacle at shin/waist height
	var waist_origin: Vector3 = global_position + Vector3(0.0, 0.50, 0.0)
	var q_fwd: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		waist_origin, waist_origin + fwd * movement_config.mantle_forward_probe, mask
	)
	q_fwd.exclude = [get_rid()]
	var fwd_hit: Dictionary = space.intersect_ray(q_fwd)
	if fwd_hit.is_empty():
		return false

	# 2. Probe downward onto ledge top ahead
	var probe_xz: Vector3 = fwd_hit.get("position", waist_origin) + fwd * 0.28
	var high_pt: Vector3 = Vector3(probe_xz.x, global_position.y + movement_config.mantle_max_height + 0.20, probe_xz.z)
	var low_pt: Vector3 = Vector3(probe_xz.x, global_position.y + movement_config.mantle_min_height - 0.05, probe_xz.z)
	var q_down: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(high_pt, low_pt, mask)
	q_down.exclude = [get_rid()]
	var top_hit: Dictionary = space.intersect_ray(q_down)
	if top_hit.is_empty():
		return false

	var ledge_pos: Vector3 = top_hit.get("position", Vector3.ZERO)
	var ledge_normal: Vector3 = top_hit.get("normal", Vector3.UP)
	var climb_h: float = ledge_pos.y - global_position.y
	if climb_h < movement_config.mantle_min_height or climb_h > movement_config.mantle_max_height:
		return false
	if ledge_normal.dot(Vector3.UP) < cos(deg_to_rad(30.0)):
		return false

	# 3. Verify clearance above ledge top so player never clips into ceiling
	var req_clear: float = movement_config.crouching_height if is_crouched else movement_config.standing_height
	var q_clear: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		ledge_pos + Vector3(0.0, 0.08, 0.0),
		ledge_pos + Vector3(0.0, req_clear + 0.05, 0.0),
		mask
	)
	q_clear.exclude = [get_rid()]
	if not space.intersect_ray(q_clear).is_empty():
		return false

	is_mantling = true
	_mantle_elapsed_sec = 0.0
	_mantle_start_pos = global_position
	_mantle_target_pos = ledge_pos + Vector3(0.0, 0.02, 0.0)
	velocity = Vector3.ZERO
	Signals.noise_emitted.emit(ledge_pos, 0.28, &"mantle_climb")
	return true


func _tick_mantle(delta: float) -> void:
	_mantle_elapsed_sec += delta
	var t: float = clampf(_mantle_elapsed_sec / maxf(movement_config.mantle_duration_sec, 0.08), 0.0, 1.0)
	# Rise quickly in Y first, then glide forward onto the ledge to avoid corner clipping
	var y_t: float = 1.0 - pow(1.0 - t, 2.4)
	var xz_t: float = smoothstep(0.20, 1.0, t)
	global_position = Vector3(
		lerpf(_mantle_start_pos.x, _mantle_target_pos.x, xz_t),
		lerpf(_mantle_start_pos.y, _mantle_target_pos.y, y_t),
		lerpf(_mantle_start_pos.z, _mantle_target_pos.z, xz_t)
	)
	if t >= 1.0:
		is_mantling = false
		_was_grounded = true


func _handle_equipment_and_interact_inputs() -> void:
	if _read_action_just_pressed(&"raise_camera"):
		_toggle_equipment(PlayerEquipmentRig.EQUIP_CAMERA)
	elif _read_action_just_pressed(&"binoculars"):
		_toggle_equipment(PlayerEquipmentRig.EQUIP_BINOCULARS)

	if _read_action_just_pressed(&"deploy_tripod") and _world_input_allowed():
		tripod_mount.on_tripod_key()
	tripod_mount.tick(0.0)

	if _read_action_just_pressed(&"interact") and _world_input_allowed():
		camera_rig.interactor.try_interact(self)


func _tick_flashlight(delta: float) -> void:
	if camera_rig.flashlight == null:
		return
	if _read_action_just_pressed(&"toggle_flashlight") and _world_input_allowed():
		camera_rig.flashlight.toggle()
	camera_rig.flashlight.tick(delta, global_position)


## Bench / viewing-port / telescope seat: camera and binoculars stay usable on benches
## and blind ports (not on the telescope, which is its own optic); E stands up.
func _tick_prop_seat(delta: float) -> void:
	if seat_controller.seat_kind != PlayerSeatController.SCOPE_KIND:
		if _read_action_just_pressed(&"raise_camera"):
			_toggle_equipment(PlayerEquipmentRig.EQUIP_CAMERA)
		elif _read_action_just_pressed(&"binoculars"):
			_toggle_equipment(PlayerEquipmentRig.EQUIP_BINOCULARS)
	var wants_stand: bool = _read_action_just_pressed(&"interact")
	if seat_controller.seat_kind == TripodMount.SEAT_KIND:
		# Mounted on the tripod: T packs it, walking or jumping steps off (#12).
		if _read_action_just_pressed(&"deploy_tripod"):
			tripod_mount.on_tripod_key()
			return
		wants_stand = wants_stand or _read_move_vector().length() > 0.3 or _read_action_just_pressed(&"jump")
	seat_controller.tick(delta, wants_stand)


## Menus (pause, journal, gallery, map) free the cursor; world `E` must not leak through.
func _world_input_allowed() -> bool:
	if _use_synthetic_input or AppConfig.headless_mode:
		return true
	if get_tree().paused:
		return false
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_has_captured_mouse = true
		return true
	# Before the first click-to-capture the cursor is free but no menu is open.
	return not _has_captured_mouse


func _toggle_equipment(kind: StringName) -> void:
	var target: StringName = (
		PlayerEquipmentRig.EQUIP_NONE if camera_rig.equipment_rig.active_equipment == kind else kind
	)
	camera_rig.equipment_rig.set_requested_equipment(target, global_position)


func _update_capsule_dimensions(delta: float) -> void:
	if _capsule == null or _collision_shape == null:
		return
	var target_h: float = movement_config.crouching_height if is_crouched else movement_config.standing_height
	_capsule.height = lerpf(_capsule.height, target_h, clampf(movement_config.stance_lerp_speed * delta, 0.0, 1.0))
	_capsule.radius = movement_config.capsule_radius
	_collision_shape.position = Vector3(0.0, _capsule.height * 0.5, 0.0)


func _configure_character_body() -> void:
	collision_layer = AppConfig.LAYER_PLAYER
	collision_mask = (
		AppConfig.LAYER_TERRAIN | AppConfig.LAYER_ENVIRONMENT_STATIC
		| AppConfig.LAYER_WILDLIFE | AppConfig.LAYER_PLAYER_BLOCKER
	)
	floor_max_angle = deg_to_rad(movement_config.max_slope_deg)
	floor_snap_length = movement_config.floor_snap_length
	floor_stop_on_slope = true
	floor_block_on_wall = true


func _ensure_subnodes() -> void:
	_collision_shape = get_node_or_null("CollisionShape3D") as CollisionShape3D
	if _collision_shape == null:
		_collision_shape = CollisionShape3D.new()
		_collision_shape.name = "CollisionShape3D"
		add_child(_collision_shape)
	_capsule = _collision_shape.shape as CapsuleShape3D
	if _capsule == null:
		_capsule = CapsuleShape3D.new()
		_capsule.radius = movement_config.capsule_radius
		_capsule.height = movement_config.standing_height
		_collision_shape.shape = _capsule
	_collision_shape.position = Vector3(0.0, _capsule.height * 0.5, 0.0)

	stamina_breath = get_node_or_null("StaminaBreath") as PlayerStaminaBreath
	if stamina_breath == null:
		stamina_breath = PlayerStaminaBreath.new()
		stamina_breath.name = "StaminaBreath"
		add_child(stamina_breath)

	surface_noise = get_node_or_null("SurfaceNoise") as PlayerSurfaceNoise
	if surface_noise == null:
		surface_noise = PlayerSurfaceNoise.new()
		surface_noise.name = "SurfaceNoise"
		add_child(surface_noise)

	camera_rig = get_node_or_null("CameraRig") as PlayerCameraRig
	if camera_rig == null:
		camera_rig = PlayerCameraRig.new()
		camera_rig.name = "CameraRig"
		add_child(camera_rig)

	seat_controller = get_node_or_null("SeatController") as PlayerSeatController
	if seat_controller == null:
		seat_controller = PlayerSeatController.new()
		seat_controller.name = "SeatController"
		add_child(seat_controller)
	seat_controller.player = self

	tripod_mount = get_node_or_null("TripodMount") as TripodMount
	if tripod_mount == null:
		tripod_mount = TripodMount.new()
		tripod_mount.name = "TripodMount"
		add_child(tripod_mount)
	tripod_mount.player = self


func _read_move_vector() -> Vector2:
	if _use_synthetic_input:
		return _synth.get("move_vector", Vector2.ZERO) as Vector2
	return Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_backward")


func _read_lean_axis() -> float:
	if _use_synthetic_input:
		return float(_synth.get("lean_axis", 0.0))
	var axis: float = 0.0
	if InputMap.has_action(&"lean_left") and Input.is_action_pressed(&"lean_left"):
		axis -= 1.0
	if InputMap.has_action(&"lean_right") and Input.is_action_pressed(&"lean_right"):
		axis += 1.0
	return axis


func _read_action_pressed(action: StringName) -> bool:
	if _use_synthetic_input:
		return bool(_synth.get(String(action), false))
	return InputMap.has_action(action) and Input.is_action_pressed(action)


func _read_action_just_pressed(action: StringName) -> bool:
	if _use_synthetic_input:
		var key: String = "just_" + String(action)
		var fired: bool = bool(_synth.get(key, false))
		if fired:
			_synth[key] = false
		return fired
	return InputMap.has_action(action) and Input.is_action_just_pressed(action)


func set_seated(on: bool) -> void:
	is_seated = on
	velocity = Vector3.ZERO
	if on:
		is_crouched = false
		is_mantling = false
		if camera_rig != null and camera_rig.equipment_rig != null:
			camera_rig.equipment_rig.set_requested_equipment(PlayerEquipmentRig.EQUIP_NONE, global_position)
	if _collision_shape != null:
		_collision_shape.set_deferred(&"disabled", on)


func _emit_heading_periodic(delta: float) -> void:
	_heading_emit_accum_sec += delta
	if _heading_emit_accum_sec >= 0.08:
		_heading_emit_accum_sec = 0.0
		var heading_deg: float = fposmod(-rad_to_deg(camera_rig.yaw_rad), 360.0)
		Signals.player_heading_changed.emit(heading_deg, global_position)
