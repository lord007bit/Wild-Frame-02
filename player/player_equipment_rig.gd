class_name PlayerEquipmentRig
extends Node3D
## Physical first-person equipment socket & raise/lower transitions (PLAN.md §3.2, §8.3, §18).
## Mounts swappable Harrier M1 / Harrier R5 Mk II bodies (driven by `body_id` in
## `Signals.camera_settings_changed`) + interchangeable 24-105mm / 100-400mm / 600mm f/4
## lenses, 10x42 roof-prism binoculars, and world-planted carbon tripod `.glb`s (with
## procedural fallback if assets are absent).

const EQUIP_NONE: StringName = &"none"
const EQUIP_CAMERA: StringName = &"camera"
const EQUIP_BINOCULARS: StringName = &"binoculars"

const MODEL_CAMERA_BODY: String = "res://player/models/harrier_m1_camera_body.glb"
const MODEL_LENS_100_400: String = "res://player/models/lens_100_400mm.glb"
const MODEL_LENS_600_F4: String = "res://player/models/lens_600mm_f4.glb"
const MODEL_CAMERA_BODY_R5: String = "res://player/models/harrier_r5_mk2_camera_body.glb"
const MODEL_LENS_24_105: String = "res://player/models/lens_24_105mm.glb"
## Shared lens-mount socket (front flange centre of either body, socket space).
const LENS_MOUNT_POS: Vector3 = Vector3(0.0, 0.0, -0.048)
## Real-scale R5 Mk II (grounded, mount face at z=-0.043, mount centre ~5 cm above base).
const R5_BODY_OFFSET: Vector3 = Vector3(0.0, -0.05, -0.005)
## Real-scale -Z-forward 24-105mm: rear flange at z=+0.060, optical axis at y=0.0405.
const LENS_24_105_OFFSET: Vector3 = Vector3(0.0, -0.0405, -0.108)
const MODEL_BINOCULARS: String = "res://player/models/binoculars_10x42.glb"
const MODEL_TRIPOD: String = "res://player/models/tripod.glb"

const REST_OFFSET: Vector3 = Vector3(0.20, -0.26, -0.34)
const REST_ROT_DEG: Vector3 = Vector3(-16.0, 12.0, -6.0)
const EYE_OFFSET: Vector3 = Vector3(0.0, -0.03, -0.18)
const EYE_ROT_DEG: Vector3 = Vector3(0.0, 0.0, 0.0)

var active_equipment: StringName = EQUIP_NONE
var raise_blend: float = 0.0
## True while the camera is mounted on the planted tripod (sway / wind buffet go to zero).
var is_tripod_deployed: bool = false
var tripod_world_position: Vector3 = Vector3.ZERO
var live_camera_focal_mm: float = 105.0
## Camera's own vertical FOV (lens spec incl. focus breathing): the live view frames
## exactly what the photo will (#14). 0 until the first settings snapshot.
var live_camera_vfov_deg: float = 0.0
var active_lens_id: StringName = &"harrier_100_400"
var active_body_id: StringName = &"body_harrier_m1"

var _blend_velocity: float = 0.0
var _socket_node: Node3D
var _camera_mesh_root: Node3D
var _lens_100_400_node: Node3D
var _lens_600_node: Node3D
var _lens_24_105_node: Node3D
var _body_m1_node: Node3D
var _body_r5_node: Node3D
var _binoculars_mesh_root: Node3D
var _tripod_world_marker: Node3D
var _arms: FpArms


func _ready() -> void:
	_build_equipment_socket_meshes()
	_apply_socket_pose()
	Signals.camera_settings_changed.connect(_on_camera_settings_changed)


func _exit_tree() -> void:
	if Signals.camera_settings_changed.is_connected(_on_camera_settings_changed):
		Signals.camera_settings_changed.disconnect(_on_camera_settings_changed)


func set_requested_equipment(requested: StringName, world_origin: Vector3) -> void:
	var sanitized: StringName = requested
	if sanitized != EQUIP_CAMERA and sanitized != EQUIP_BINOCULARS:
		sanitized = EQUIP_NONE
	if sanitized == active_equipment:
		return

	var prev: StringName = active_equipment
	active_equipment = sanitized
	var is_raising: bool = active_equipment != EQUIP_NONE
	var reported_id: StringName = active_equipment if is_raising else prev
	Signals.equipment_changed.emit(reported_id, is_raising)
	Signals.noise_emitted.emit(world_origin, 0.09, &"equipment_rustle")


## Shows / hides the planted tripod model (`TripodMount` owns the deploy logic, #12).
func set_tripod_marker(visible_on: bool, world_pos: Vector3, yaw_rad: float) -> void:
	tripod_world_position = world_pos
	if _tripod_world_marker != null:
		_tripod_world_marker.visible = visible_on
		_tripod_world_marker.global_position = world_pos
		_tripod_world_marker.rotation = Vector3(0.0, yaw_rad, 0.0)


func set_tripod_mounted(mounted: bool, world_pos: Vector3) -> void:
	if mounted == is_tripod_deployed:
		return
	is_tripod_deployed = mounted
	Signals.tripod_state_changed.emit(mounted, world_pos)


func tick(delta: float, _feet_world_pos: Vector3) -> void:
	var target: float = 1.0 if active_equipment != EQUIP_NONE else 0.0
	var stiffness: float = 135.0
	var damping: float = 18.0
	var accel: float = stiffness * (target - raise_blend) - damping * _blend_velocity
	_blend_velocity += accel * delta
	raise_blend += _blend_velocity * delta
	if absf(target - raise_blend) < 0.002 and absf(_blend_velocity) < 0.01:
		raise_blend = target
		_blend_velocity = 0.0
	raise_blend = clampf(raise_blend, -0.04, 1.06)
	_apply_socket_pose()


func is_optics_occluding_view() -> bool:
	return active_equipment != EQUIP_NONE and raise_blend >= 0.86


func current_focal_equivalent_mm() -> float:
	if active_equipment == EQUIP_CAMERA:
		return live_camera_focal_mm
	if active_equipment == EQUIP_BINOCULARS:
		return 240.0
	return 35.0


func target_fov_deg(base_fov: float) -> float:
	if active_equipment == EQUIP_CAMERA:
		var opt_vfov: float = (
			live_camera_vfov_deg if live_camera_vfov_deg > 0.0
			else rad_to_deg(2.0 * atan(24.0 / (2.0 * maxf(live_camera_focal_mm, 24.0))))
		)
		return lerpf(base_fov, opt_vfov, clampf(raise_blend, 0.0, 1.0))
	if active_equipment == EQUIP_BINOCULARS:
		return lerpf(base_fov, 20.0, clampf(raise_blend, 0.0, 1.0))
	return base_fov


func _on_camera_settings_changed(snap: Dictionary) -> void:
	live_camera_focal_mm = float(snap.get("focal_mm", live_camera_focal_mm))
	live_camera_vfov_deg = float(snap.get("vfov_deg", live_camera_vfov_deg))
	active_lens_id = snap.get("lens_id", active_lens_id) as StringName
	active_body_id = StringName(str(snap.get("body_id", active_body_id)))
	_refresh_mounted_gear_visibility()


func _refresh_mounted_gear_visibility() -> void:
	var use_r5: bool = active_body_id == &"body_harrier_r5_mk2" and _body_r5_node != null
	if _body_m1_node != null:
		_body_m1_node.visible = not use_r5
	if _body_r5_node != null:
		_body_r5_node.visible = use_r5
	var is_600: bool = active_lens_id == &"harrier_600_f4"
	var is_24_105: bool = active_lens_id == &"harrier_24_105" and _lens_24_105_node != null
	if _lens_100_400_node != null:
		_lens_100_400_node.visible = not is_600 and not is_24_105
	if _lens_600_node != null:
		_lens_600_node.visible = is_600
	if _lens_24_105_node != null:
		_lens_24_105_node.visible = is_24_105


func _apply_socket_pose() -> void:
	if _socket_node == null:
		return
	_socket_node.position = REST_OFFSET.lerp(EYE_OFFSET, raise_blend)
	_socket_node.rotation_degrees = REST_ROT_DEG.lerp(EYE_ROT_DEG, raise_blend)

	var occluding: bool = is_optics_occluding_view()
	if _camera_mesh_root != null:
		_camera_mesh_root.visible = (active_equipment != EQUIP_BINOCULARS) and not occluding
	if _binoculars_mesh_root != null:
		_binoculars_mesh_root.visible = (active_equipment == EQUIP_BINOCULARS) and not occluding
	if _arms != null:
		var arm_pose: StringName = FpArms.POSE_NONE
		if _binoculars_mesh_root != null and _binoculars_mesh_root.visible:
			arm_pose = FpArms.POSE_BINOCULARS
		elif _camera_mesh_root != null and _camera_mesh_root.visible:
			arm_pose = FpArms.POSE_CAMERA
		if arm_pose != _arms.pose:
			_arms.set_pose(arm_pose)


func _build_equipment_socket_meshes() -> void:
	_socket_node = Node3D.new()
	_socket_node.name = "EquipmentSocket"
	add_child(_socket_node)

	_camera_mesh_root = Node3D.new()
	_camera_mesh_root.name = "CameraViewmodel"
	_build_camera_viewmodel(_camera_mesh_root)
	_socket_node.add_child(_camera_mesh_root)

	_binoculars_mesh_root = Node3D.new()
	_binoculars_mesh_root.name = "BinocularsViewmodel"
	_build_binoculars_viewmodel(_binoculars_mesh_root)
	_binoculars_mesh_root.visible = false
	_socket_node.add_child(_binoculars_mesh_root)

	# Hands on the gear (#16): follow the socket spring with the camera / binoculars.
	_arms = FpArms.new()
	_arms.name = "FpArms"
	_socket_node.add_child(_arms)

	_tripod_world_marker = Node3D.new()
	_tripod_world_marker.name = "DeployedTripodMarker"
	_tripod_world_marker.top_level = true
	_build_tripod_world_model(_tripod_world_marker)
	_tripod_world_marker.visible = false
	add_child(_tripod_world_marker)


func _build_camera_viewmodel(parent: Node3D) -> void:
	_body_m1_node = _try_instantiate_glb(MODEL_CAMERA_BODY)
	if _body_m1_node != null:
		_body_m1_node.name = "HarrierM1Body"
		# Harrier M1 authored at 10x scale (1.78 m -> 0.178 m real camera body)
		_body_m1_node.scale = Vector3(0.095, 0.095, 0.095)
		_disable_viewmodel_shadows(_body_m1_node)
		parent.add_child(_body_m1_node)
		_body_r5_node = _mount_gear(parent, MODEL_CAMERA_BODY_R5, "HarrierR5Mk2Body", R5_BODY_OFFSET, 0.0)
		_lens_100_400_node = _mount_gear(parent, MODEL_LENS_100_400, "Lens100To400", LENS_MOUNT_POS, 180.0)
		_lens_600_node = _mount_gear(parent, MODEL_LENS_600_F4, "Lens600F4", LENS_MOUNT_POS, 180.0)
		_lens_24_105_node = _mount_gear(parent, MODEL_LENS_24_105, "Lens24To105", LENS_24_105_OFFSET, 0.0)
		_refresh_mounted_gear_visibility()
		return

	# Fallback procedural blockout
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.14, 0.15, 0.15)
	var box_mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.13, 0.095, 0.075)
	box_mi.mesh = box
	box_mi.material_override = mat
	box_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(box_mi)


func _mount_gear(parent: Node3D, path: String, node_name: String, pos: Vector3, yaw_deg: float) -> Node3D:
	var inst: Node3D = _try_instantiate_glb(path)
	if inst == null:
		return null
	inst.name = node_name
	inst.position = pos
	inst.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	inst.visible = false
	_disable_viewmodel_shadows(inst)
	parent.add_child(inst)
	return inst


func _build_binoculars_viewmodel(parent: Node3D) -> void:
	var glb_bino: Node3D = _try_instantiate_glb(MODEL_BINOCULARS)
	if glb_bino != null:
		glb_bino.name = "Binoculars10x42"
		glb_bino.rotation_degrees = Vector3(0.0, 180.0, 0.0)
		_disable_viewmodel_shadows(glb_bino)
		parent.add_child(glb_bino)
		return

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.14, 0.15, 0.15)
	for side: float in [-1.0, 1.0]:
		var tube := MeshInstance3D.new()
		var bcyl := CylinderMesh.new()
		bcyl.top_radius = 0.026
		bcyl.bottom_radius = 0.029
		bcyl.height = 0.16
		tube.mesh = bcyl
		tube.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		tube.position = Vector3(0.034 * side, 0.0, -0.06)
		tube.material_override = mat
		tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(tube)


func _build_tripod_world_model(parent: Node3D) -> void:
	var glb_tripod: Node3D = _try_instantiate_glb(MODEL_TRIPOD)
	if glb_tripod != null:
		glb_tripod.name = "CarbonTripodMesh"
		parent.add_child(glb_tripod)
		return

	var post := MeshInstance3D.new()
	var post_cyl := CylinderMesh.new()
	post_cyl.top_radius = 0.022
	post_cyl.bottom_radius = 0.055
	post_cyl.height = 1.35
	post.mesh = post_cyl
	post.position = Vector3(0.0, 0.675, 0.0)
	parent.add_child(post)


func _try_instantiate_glb(res_path: String) -> Node3D:
	if not ResourceLoader.exists(res_path):
		return null
	var packed: PackedScene = load(res_path) as PackedScene
	if packed == null:
		return null
	return packed.instantiate() as Node3D


func _disable_viewmodel_shadows(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ch: Node in node.get_children():
		_disable_viewmodel_shadows(ch)
