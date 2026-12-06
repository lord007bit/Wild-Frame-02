class_name PlayerEquipmentRig
extends Node3D
## Physical first-person equipment socket & raise/lower transitions (PLAN.md §3.2, §18).
## Camera hangs lower/tilted at rest; raises to eye-line with weighted motion and
## subtle overshoot settle. Camera and binoculars share one forward socket; tripod
## deploys/packs on grounded terrain to stabilize long-lens sway.

const EQUIP_NONE: StringName = &"none"
const EQUIP_CAMERA: StringName = &"camera"
const EQUIP_BINOCULARS: StringName = &"binoculars"

const REST_OFFSET: Vector3 = Vector3(0.20, -0.26, -0.34)
const REST_ROT_DEG: Vector3 = Vector3(-16.0, 12.0, -6.0)
const EYE_OFFSET: Vector3 = Vector3(0.0, -0.03, -0.18)
const EYE_ROT_DEG: Vector3 = Vector3(0.0, 0.0, 0.0)

var active_equipment: StringName = EQUIP_NONE
var raise_blend: float = 0.0
var is_tripod_deployed: bool = false
var tripod_world_position: Vector3 = Vector3.ZERO

var _blend_velocity: float = 0.0
var _socket_node: Node3D
var _camera_mesh_root: Node3D
var _binoculars_mesh_root: Node3D
var _tripod_world_marker: Node3D


func _ready() -> void:
	_build_equipment_socket_meshes()
	_apply_socket_pose()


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
	# Subtle cloth/strap rustle audible to nearby wildlife (< ~6m)
	Signals.noise_emitted.emit(world_origin, 0.09, &"equipment_rustle")


func toggle_tripod(is_grounded: bool, feet_world_pos: Vector3) -> bool:
	if not is_tripod_deployed:
		if not is_grounded:
			return false
		is_tripod_deployed = true
		tripod_world_position = feet_world_pos
		if _tripod_world_marker != null:
			_tripod_world_marker.visible = true
			_tripod_world_marker.global_position = feet_world_pos
		Signals.tripod_state_changed.emit(true, feet_world_pos)
		Signals.noise_emitted.emit(feet_world_pos, 0.24, &"tripod_deploy")
		return true

	is_tripod_deployed = false
	if _tripod_world_marker != null:
		_tripod_world_marker.visible = false
	Signals.tripod_state_changed.emit(false, feet_world_pos)
	Signals.noise_emitted.emit(feet_world_pos, 0.16, &"tripod_pack")
	return false


func tick(delta: float, feet_world_pos: Vector3) -> void:
	# Auto-pack tripod if player walks > 1.1m away from planted tripod
	if is_tripod_deployed and feet_world_pos.distance_to(tripod_world_position) > 1.15:
		toggle_tripod(true, feet_world_pos)

	var target: float = 1.0 if active_equipment != EQUIP_NONE else 0.0
	# Under-damped spring (zeta ~ 0.78) gives weighted motion + tiny ~2% overshoot settle (PLAN.md §18)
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
		return 105.0
	if active_equipment == EQUIP_BINOCULARS:
		return 240.0
	return 35.0


func target_fov_deg(base_fov: float) -> float:
	if active_equipment == EQUIP_CAMERA:
		return lerpf(base_fov, 38.0, clampf(raise_blend, 0.0, 1.0))
	if active_equipment == EQUIP_BINOCULARS:
		return lerpf(base_fov, 20.0, clampf(raise_blend, 0.0, 1.0))
	return base_fov


func _apply_socket_pose() -> void:
	if _socket_node == null:
		return
	_socket_node.position = REST_OFFSET.lerp(EYE_OFFSET, raise_blend)
	var rot_deg: Vector3 = REST_ROT_DEG.lerp(EYE_ROT_DEG, raise_blend)
	_socket_node.rotation_degrees = rot_deg

	var occluding: bool = is_optics_occluding_view()
	if _camera_mesh_root != null:
		_camera_mesh_root.visible = (active_equipment != EQUIP_BINOCULARS) and not occluding
	if _binoculars_mesh_root != null:
		_binoculars_mesh_root.visible = (active_equipment == EQUIP_BINOCULARS) and not occluding


func _build_equipment_socket_meshes() -> void:
	_socket_node = Node3D.new()
	_socket_node.name = "EquipmentSocket"
	add_child(_socket_node)

	var body_mat: StandardMaterial3D = StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.13, 0.14, 0.14, 1.0)
	body_mat.metallic = 0.35
	body_mat.roughness = 0.58

	var lens_mat: StandardMaterial3D = StandardMaterial3D.new()
	lens_mat.albedo_color = Color(0.18, 0.19, 0.18, 1.0)
	lens_mat.metallic = 0.25
	lens_mat.roughness = 0.45

	# Camera body + telephoto barrel blockout (Stage 1 presence mesh; Blender 5.3 rig in Stage 7)
	_camera_mesh_root = Node3D.new()
	_camera_mesh_root.name = "CameraViewmodel"
	var cam_body: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.13, 0.095, 0.075)
	cam_body.mesh = box
	cam_body.material_override = body_mat
	cam_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_camera_mesh_root.add_child(cam_body)

	var lens_barrel: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.038
	cyl.bottom_radius = 0.041
	cyl.height = 0.19
	lens_barrel.mesh = cyl
	lens_barrel.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	lens_barrel.position = Vector3(0.0, 0.0, -0.12)
	lens_barrel.material_override = lens_mat
	lens_barrel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_camera_mesh_root.add_child(lens_barrel)
	_socket_node.add_child(_camera_mesh_root)

	# Dual-barrel binoculars blockout
	_binoculars_mesh_root = Node3D.new()
	_binoculars_mesh_root.name = "BinocularsViewmodel"
	for side: float in [-1.0, 1.0]:
		var tube: MeshInstance3D = MeshInstance3D.new()
		var bcyl: CylinderMesh = CylinderMesh.new()
		bcyl.top_radius = 0.026
		bcyl.bottom_radius = 0.029
		bcyl.height = 0.16
		tube.mesh = bcyl
		tube.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		tube.position = Vector3(0.034 * side, 0.0, -0.06)
		tube.material_override = body_mat
		tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_binoculars_mesh_root.add_child(tube)
	_binoculars_mesh_root.visible = false
	_socket_node.add_child(_binoculars_mesh_root)

	# Planted tripod world marker
	_tripod_world_marker = Node3D.new()
	_tripod_world_marker.name = "DeployedTripodMarker"
	_tripod_world_marker.top_level = true
	var post: MeshInstance3D = MeshInstance3D.new()
	var post_cyl: CylinderMesh = CylinderMesh.new()
	post_cyl.top_radius = 0.022
	post_cyl.bottom_radius = 0.055
	post_cyl.height = 1.35
	post.mesh = post_cyl
	post.position = Vector3(0.0, 0.675, 0.0)
	post.material_override = body_mat
	_tripod_world_marker.add_child(post)
	_tripod_world_marker.visible = false
	add_child(_tripod_world_marker)
