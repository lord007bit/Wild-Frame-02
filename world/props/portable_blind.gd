class_name PortableBlind
extends Node3D
## The deployable pop-up hub blind (asset B, `portable_popup_blind_b.glb`, door on +Z,
## mesh viewing windows on -Z and both sides). Validates a placement request (ground,
## slope, unevenness, water, overlap), stands the blind with its door toward the player,
## blocks the player capsule with a shell on `LAYER_PLAYER_BLOCKER` (photo and wildlife
## sight rays ignore it), and offers `[E] Enter pop-up blind`: a seated eye at the
## window band facing the rear window, head free to sweep both side windows.

const MODEL_PATH: String = "res://world/landmarks/portable_popup_blind_b.glb"
const SHELL_HALF: Vector3 = Vector3(0.85, 1.62, 0.74)
const MAX_SLOPE_DEG: float = 24.0
const MAX_UNEVEN_M: float = 0.45
const SEAT_KIND: StringName = &"portable_blind"

var height_sampler: Callable = Callable()
var is_deployed: bool = false
var placement_yaw_rad: float = 0.0
var last_reject_reason: String = ""

var _validated_center: Vector3 = Vector3(INF, INF, INF)

var _shell: StaticBody3D
var _door_seat: SeatProp
var _visual: Node3D


func _ready() -> void:
	name = "PortableBlind"
	visible = false
	_build_visual()
	_build_shell()
	_build_door_seat()
	_set_active(false)
	Signals.portable_blind_deploy_requested.connect(_on_deploy_requested)
	Signals.portable_blind_changed.connect(_on_portable_blind_changed)


func _exit_tree() -> void:
	if Signals.portable_blind_deploy_requested.is_connected(_on_deploy_requested):
		Signals.portable_blind_deploy_requested.disconnect(_on_deploy_requested)
	if Signals.portable_blind_changed.is_connected(_on_portable_blind_changed):
		Signals.portable_blind_changed.disconnect(_on_portable_blind_changed)
	height_sampler = Callable()


## Returns "" when the blind can stand at (center.x, center.z) with `yaw`; otherwise a
## short player-facing reason. `out_center` receives the grounded centre.
func validate_placement(center: Vector3, yaw: float, out_center: Array) -> String:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state if is_inside_tree() else null
	var ground: Dictionary = _probe_ground(space, center)
	if ground.get("water", false):
		return "Can't pitch the blind in water"
	var gy: float = float(ground.get("y", center.y))
	var normal: Vector3 = ground.get("normal", Vector3.UP) as Vector3
	if rad_to_deg(acos(clampf(normal.dot(Vector3.UP), -1.0, 1.0))) > MAX_SLOPE_DEG:
		return "Too steep here for the blind"
	var rot := Basis(Vector3.UP, yaw)
	var lo: float = gy
	var hi: float = gy
	for corner: Vector3 in [Vector3(-0.8, 0, -0.7), Vector3(0.8, 0, -0.7), Vector3(-0.8, 0, 0.7), Vector3(0.8, 0, 0.7)]:
		var probe: Dictionary = _probe_ground(space, center + rot * corner)
		if probe.get("water", false):
			return "Can't pitch the blind in water"
		var cy: float = float(probe.get("y", gy))
		lo = minf(lo, cy)
		hi = maxf(hi, cy)
	if hi - lo > MAX_UNEVEN_M:
		return "Ground too uneven for the blind"
	if space != null and _shell_overlaps(space, Vector3(center.x, gy, center.z), rot):
		return "Something is in the way of the blind"
	out_center.clear()
	out_center.append(Vector3(center.x, gy, center.z))
	return ""


func _on_deploy_requested(center: Vector3, yaw: float) -> void:
	var out: Array = []
	var reason: String = validate_placement(center, yaw, out)
	last_reject_reason = reason
	if reason.is_empty():
		placement_yaw_rad = yaw
		_validated_center = out[0] as Vector3
		Signals.portable_blind_placement_resolved.emit(true, out[0] as Vector3, yaw, "")
	else:
		Signals.portable_blind_placement_resolved.emit(false, center, yaw, reason)


func _on_portable_blind_changed(deployed: bool, world_pos: Vector3) -> void:
	is_deployed = deployed
	if deployed:
		# A validated centre already sits on the probed surface (deck, rock or terrain).
		var gy: float = world_pos.y if world_pos.distance_to(_validated_center) < 0.01 else _sample_y(world_pos.x, world_pos.z, world_pos.y)
		global_transform = Transform3D(Basis(Vector3.UP, placement_yaw_rad), Vector3(world_pos.x, gy, world_pos.z))
	_set_active(deployed)


func _set_active(on: bool) -> void:
	visible = on
	if _shell != null:
		_shell.collision_layer = AppConfig.LAYER_PLAYER_BLOCKER if on else 0
	if _door_seat != null:
		_door_seat.collision_layer = AppConfig.LAYER_INTERACTABLE if on else 0


func _probe_ground(space: PhysicsDirectSpaceState3D, p: Vector3) -> Dictionary:
	var fallback_y: float = _sample_y(p.x, p.z, p.y)
	if space == null:
		return {"y": fallback_y, "normal": Vector3.UP, "water": false}
	var from := Vector3(p.x, maxf(p.y, fallback_y) + 3.0, p.z)
	var to := from - Vector3(0.0, 9.0, 0.0)
	var q := PhysicsRayQueryParameters3D.create(
		from, to, AppConfig.LAYER_TERRAIN | AppConfig.LAYER_ENVIRONMENT_STATIC | AppConfig.LAYER_WATER
	)
	q.collide_with_areas = true
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty():
		return {"y": fallback_y, "normal": Vector3.UP, "water": false}
	var col: Object = hit.get("collider")
	var is_water: bool = col is CollisionObject3D and ((col as CollisionObject3D).collision_layer & AppConfig.LAYER_WATER) != 0
	return {"y": (hit["position"] as Vector3).y, "normal": hit.get("normal", Vector3.UP), "water": is_water}


func _shell_overlaps(space: PhysicsDirectSpaceState3D, base: Vector3, rot: Basis) -> bool:
	var box := BoxShape3D.new()
	box.size = Vector3(SHELL_HALF.x * 2.0, 1.2, SHELL_HALF.z * 2.0)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	# Lifted 0.35 m so grass-level terrain bumps never count as an obstruction.
	q.transform = Transform3D(rot, base + Vector3(0.0, 0.35 + 0.6, 0.0))
	q.collision_mask = AppConfig.LAYER_ENVIRONMENT_STATIC | AppConfig.LAYER_WILDLIFE | AppConfig.LAYER_PLAYER
	if _shell != null:
		q.exclude = [_shell.get_rid()]
	return not space.intersect_shape(q, 1).is_empty()


func _sample_y(wx: float, wz: float, fallback: float) -> float:
	if height_sampler.is_valid():
		var h: Variant = height_sampler.call(wx, wz)
		if h is float and not is_nan(float(h)):
			return float(h)
	return fallback


func _build_visual() -> void:
	if ResourceLoader.exists(MODEL_PATH):
		var packed: PackedScene = load(MODEL_PATH) as PackedScene
		if packed != null:
			_visual = packed.instantiate() as Node3D
	if _visual == null:
		_visual = _build_fallback_visual()
	_visual.name = "PopupBlindModel"
	add_child(_visual)
	set_meta(&"is_glb_blind", ResourceLoader.exists(MODEL_PATH))


func _build_fallback_visual() -> Node3D:
	var root := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.19, 0.24, 0.16, 1.0)
	mat.roughness = 0.92
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = SHELL_HALF * Vector3(2.0, 1.0, 2.0)
	mi.mesh = box
	mi.material_override = mat
	mi.position = Vector3(0.0, SHELL_HALF.y * 0.5, 0.0)
	root.add_child(mi)
	return root


func _build_shell() -> void:
	_shell = StaticBody3D.new()
	_shell.name = "BlindShell"
	_shell.collision_mask = 0
	_shell.set_meta(&"surface_id", &"grass")
	var t: float = 0.06
	var h: float = SHELL_HALF.y
	var specs: Array = [
		[Vector3(0.0, h * 0.5, -SHELL_HALF.z), Vector3(SHELL_HALF.x * 2.0, h, t)],
		[Vector3(0.0, h * 0.5, SHELL_HALF.z), Vector3(SHELL_HALF.x * 2.0, h, t)],
		[Vector3(-SHELL_HALF.x, h * 0.5, 0.0), Vector3(t, h, SHELL_HALF.z * 2.0)],
		[Vector3(SHELL_HALF.x, h * 0.5, 0.0), Vector3(t, h, SHELL_HALF.z * 2.0)],
		[Vector3(0.0, h, 0.0), Vector3(SHELL_HALF.x * 2.0, t, SHELL_HALF.z * 2.0)],
	]
	for spec: Array in specs:
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = spec[1] as Vector3
		cs.shape = shape
		cs.position = spec[0] as Vector3
		_shell.add_child(cs)
	add_child(_shell)


func _build_door_seat() -> void:
	_door_seat = SeatProp.new()
	_door_seat.name = "BlindDoorSeat"
	_door_seat.interact_id = &"portable_blind_door"
	_door_seat.prompt_label = "Enter pop-up blind"
	_door_seat.seat_kind = SEAT_KIND
	_door_seat.blocks_movement = false
	# Seated eye in the window band (0.76..1.24 m), facing the rear (-Z) window.
	_door_seat.eye_local = Vector3(0.0, 1.0, 0.08)
	_door_seat.exit_local = Vector3(0.0, 0.05, 1.35)
	_door_seat.yaw_limit_deg = 105.0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.9, 1.3, 0.18)
	cs.shape = box
	cs.position = Vector3(0.0, 0.72, SHELL_HALF.z + 0.06)
	_door_seat.add_child(cs)
	add_child(_door_seat)
