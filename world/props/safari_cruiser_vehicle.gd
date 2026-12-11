class_name SafariCruiserVehicle
extends Node3D
## Interactive open-top Safari Cruiser (`res://world/props/`, PLAN.md §6, §13 Stage 7).
## - Persistent (non-streamed) reserve vehicle parked at a discovered POI.
## - Stage 8: `[E] Take the wheel` at the driver door — free driving with an arcade
##   bicycle model (`step_kinematics`), terrain-fitted pitch/roll, and world rules
##   (deep water, steep grades, the reserve fence and static obstacles block it).
## - `[E] Route board` (right side) fast-travels along the reserve track network to the next discovered
##   landmark: costs in-game time (distance / 9 m/s) and the engine flushes nearby
##   wildlife on arrival (`Signals.noise_emitted`), so it is a trade-off, not a free warp.
## - `[E] Climb` puts the player on the raised rear spotting deck (~1.3 m) — an elevated
##   vantage point; while standing on the deck the habituated reserve wildlife treats the
##   parked vehicle as a hide (`Signals.vehicle_hide_changed`).

const MODEL_PATH: String = "res://world/landmarks/safari_cruiser.glb"
const DRIVE_SPEED_MPS: float = 9.0
const TRACK_WINDING_FACTOR: float = 1.28
const ARRIVAL_NOISE_LOUDNESS: float = 0.92
## Rear tiered-bench deck, local space (vehicle faces -Z, rear is +Z). The GLB is authored
## facing +Z with the driver on +X, so `model_root` is turned 180° (playtest #17).
const MODEL_YAW_RAD: float = PI
const DECK_LOCAL_POS: Vector3 = Vector3(0.0, 1.32, 1.35)
const DECK_HIDE_RADIUS_M: float = 1.9
const KIND_DRIVE: StringName = &"safari_cruiser_drive"
const KIND_DECK: StringName = &"safari_cruiser_deck"
const KIND_TAKE_WHEEL: StringName = &"safari_cruiser_take_wheel"

# --- Stage 8 free-driving model ---
const MAX_FORWARD_MPS: float = 15.0
const MAX_REVERSE_MPS: float = 4.5
const ACCEL_MPS2: float = 4.2
const BRAKE_MPS2: float = 9.0
const COAST_MPS2: float = 1.6
const HANDBRAKE_MPS2: float = 12.0
const WHEELBASE_M: float = 3.24
const TRACK_M: float = 2.02
## Terrain-follow smoothing while driving (1/s): body height and pitch/roll.
const SUSPENSION_HEIGHT_RATE: float = 12.0
const SUSPENSION_TILT_RATE: float = 7.0
const STEER_LOCK_LOW_RAD: float = 0.6
const STEER_LOCK_HIGH_RAD: float = 0.22
const STEER_RATE: float = 2.6
const MAX_GRADE: float = 0.62
const MAX_WADE_DEPTH_M: float = 0.45
const FENCE_MARGIN_M: float = 30.0
const EXIT_MAX_SPEED_MPS: float = 1.5
## Driver seat (front left; cushion top, the eye sits 0.72 m above it, behind the wheel
## and in front of the head rest) and the step-out spots, local space. Measured from the
## GLB: cushion y 1.40, wheel (0.48, 1.75, 0.37) and windscreen z 0.65-0.94 in GLB space.
const SEAT_LOCAL_POS: Vector3 = Vector3(-0.45, 1.38, -0.04)
const EXIT_LOCAL_POS: Vector3 = Vector3(-2.0, 0.0, -0.55)
## Fallback exits when the driver side is blocked: right side, left rear, behind.
const ALT_EXIT_LOCAL_POS: Array[Vector3] = [Vector3(2.0, 0.0, -0.55), Vector3(-2.0, 0.0, 1.7), Vector3(0.0, 0.0, 3.7)]
const EXIT_CLEARANCE_RADIUS_M: float = 0.36
const WHEEL_LOCAL_XZ: Array[Vector2] = [
	Vector2(-1.01, -1.62), Vector2(1.01, -1.62), Vector2(-1.01, 1.62), Vector2(1.01, 1.62),
]

var height_sampler: Callable = Callable()
var current_stop_id: StringName = &"ranger_camp"
var travel_count: int = 0
var total_distance_m: float = 0.0
var is_deck_occupied: bool = false
var model_root: Node3D
var anim_player: AnimationPlayer
var drive_prop: InteractableProp
var deck_prop: InteractableProp
var wheel_prop: InteractableProp

var is_driving: bool = false
var speed_mps: float = 0.0
var steer: float = 0.0
var yaw_rad: float = 0.0
var last_block_reason: String = ""
var _noise_accum: float = 0.0
var _readout_accum: float = 0.0
var _own_rids: Array[RID] = []
var visual_rig: CruiserVisualRig = CruiserVisualRig.new()
var camera_rig: VehicleCameraRig
var _yaw_rate: float = 0.0
var _pitch: float = 0.0
var _roll: float = 0.0


func _ready() -> void:
	_build_visual()
	_build_colliders()
	_build_interactables()
	camera_rig = VehicleCameraRig.new()
	camera_rig.name = "VehicleCameraRig"
	camera_rig.vehicle = self
	camera_rig.exclude_rids = _own_rids
	add_child(camera_rig)
	Signals.player_heading_changed.connect(_on_player_heading_changed)


func _exit_tree() -> void:
	if Signals.player_heading_changed.is_connected(_on_player_heading_changed):
		Signals.player_heading_changed.disconnect(_on_player_heading_changed)
	height_sampler = Callable()


static func compute_parking_transform(poi_id: StringName, ground_y: float) -> Transform3D:
	var def: Dictionary = PoiCatalog.get_definition(poi_id)
	var center: Vector2 = def.get("xz", Vector2.ZERO) as Vector2
	var pad: float = float(def.get("pad_radius_m", 14.0))
	# Park on the camp-facing side of the pad (where the access track arrives).
	var to_camp: Vector2 = -center
	var dir: Vector2 = to_camp.normalized() if to_camp.length() > 1.0 else Vector2(0.78, 0.62)
	var spot: Vector2 = center + dir * maxf(pad * 0.72, 9.0)
	var face: Vector2 = (center - spot).normalized()
	var yaw: float = atan2(-face.x, -face.y)
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(spot.x, ground_y, spot.y))


func park_at(poi_id: StringName) -> void:
	var def: Dictionary = PoiCatalog.get_definition(poi_id)
	if def.is_empty():
		return
	var center: Vector2 = def["xz"] as Vector2
	var probe: Transform3D = compute_parking_transform(poi_id, 0.0)
	var gy: float = _sample_y(probe.origin.x, probe.origin.z)
	if is_nan(gy):
		gy = _sample_y(center.x, center.y)
	if is_nan(gy):
		gy = global_position.y
	global_transform = Transform3D(probe.basis, Vector3(probe.origin.x, gy, probe.origin.z))
	yaw_rad = probe.basis.get_euler().y
	speed_mps = 0.0
	steer = 0.0
	current_stop_id = poi_id


func pick_next_destination(discovered_ids: Array[StringName]) -> StringName:
	var ordered: Array[StringName] = []
	for pid: StringName in PoiCatalog.ALL_IDS:
		if discovered_ids.has(pid):
			ordered.append(pid)
	if ordered.size() <= 1:
		return &""
	var idx: int = ordered.find(current_stop_id)
	return ordered[(idx + 1) % ordered.size()]


func travel_to(poi_id: StringName) -> Dictionary:
	if not PoiCatalog.has_poi(poi_id) or poi_id == current_stop_id:
		return {"ok": false}
	var from_xz := Vector2(global_position.x, global_position.z)
	park_at(poi_id)
	var to_xz := Vector2(global_position.x, global_position.z)
	var dist_m: float = from_xz.distance_to(to_xz) * TRACK_WINDING_FACTOR
	var hours: float = dist_m / DRIVE_SPEED_MPS / 3600.0
	travel_count += 1
	total_distance_m += dist_m
	var deck: Vector3 = get_deck_world_position()
	Signals.noise_emitted.emit(global_position, ARRIVAL_NOISE_LOUDNESS, &"vehicle_engine")
	Signals.vehicle_travel_completed.emit(poi_id, deck, dist_m, hours)
	return {"ok": true, "poi_id": poi_id, "distance_m": dist_m, "hours": hours, "deck_pos": deck}


func get_deck_world_position() -> Vector3:
	return global_transform * DECK_LOCAL_POS


func is_on_deck(world_pos: Vector3) -> bool:
	var deck: Vector3 = get_deck_world_position()
	var flat := Vector2(world_pos.x - deck.x, world_pos.z - deck.z)
	return flat.length() <= DECK_HIDE_RADIUS_M and absf(world_pos.y - deck.y) <= 0.9


func update_deck_occupancy(player_pos: Vector3) -> void:
	var on_deck: bool = is_on_deck(player_pos)
	if on_deck == is_deck_occupied:
		return
	is_deck_occupied = on_deck
	Signals.vehicle_hide_changed.emit(on_deck, get_deck_world_position())


func _on_player_heading_changed(_yaw_deg: float, world_pos: Vector3) -> void:
	update_deck_occupancy(world_pos)


func _build_visual() -> void:
	if ResourceLoader.exists(MODEL_PATH):
		var packed: PackedScene = load(MODEL_PATH) as PackedScene
		if packed != null:
			model_root = packed.instantiate() as Node3D
	if model_root == null:
		model_root = Node3D.new()
		var body := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(2.4, 1.4, 5.2)
		body.mesh = box
		body.position = Vector3(0.0, 0.9, 0.0)
		model_root.add_child(body)
	model_root.name = "SafariCruiserModel"
	model_root.rotation.y = MODEL_YAW_RAD
	add_child(model_root)
	anim_player = _find_anim_player(model_root)
	# Wheels, steering and body lean follow the driving state; the canned loops spun the
	# wheels at a fixed rate and bounced the parked car.
	visual_rig.setup(model_root, anim_player)


func _build_colliders() -> void:
	# Bonnet/engine block (front of the windscreen), lower body under the cab and bed,
	# then the walkable deck on top of the bed.
	_add_box("ChassisCollider", Vector3(0.0, 0.95, -1.62), Vector3(2.3, 1.5, 1.85))
	_add_box("LowerBodyCollider", Vector3(0.0, 0.62, 1.1), Vector3(2.3, 0.84, 3.2))
	_add_box("SpottingDeck", Vector3(0.0, 1.17, 1.35), Vector3(2.1, 0.3, 2.6))
	_add_box("RearStep", Vector3(0.0, 0.5, 2.82), Vector3(1.1, 0.24, 0.42))


func _build_interactables() -> void:
	wheel_prop = _make_prop("CruiserDriverDoor", KIND_TAKE_WHEEL, "Take the wheel (drive yourself)", Vector3(-1.35, 1.0, -0.55))
	drive_prop = _make_prop("CruiserRouteBoard", KIND_DRIVE, "Route board: fast travel to the next landmark", Vector3(1.35, 1.0, -0.55))
	deck_prop = _make_prop("CruiserRearStep", KIND_DECK, "Climb onto Safari Cruiser spotting deck", Vector3(0.0, 0.9, 2.95))


func _make_prop(node_name: String, kind: StringName, label: String, local_pos: Vector3) -> InteractableProp:
	var prop := InteractableProp.new()
	prop.name = node_name
	prop.interact_id = StringName(node_name.to_snake_case())
	prop.interact_kind = kind
	prop.prompt_label = label
	prop.position = local_pos
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.7, 1.2, 0.7)
	cs.shape = shape
	prop.add_child(cs)
	add_child(prop)
	return prop


func _add_box(col_name: String, local_pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = col_name
	body.collision_layer = AppConfig.LAYER_ENVIRONMENT_STATIC
	body.collision_mask = 0
	body.position = local_pos
	body.set_meta(&"surface_id", SurfaceCatalog.SURFACE_WOOD if col_name == "SpottingDeck" else SurfaceCatalog.SURFACE_ROCK)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	_own_rids.append(body.get_rid())


func _sample_y(wx: float, wz: float) -> float:
	if height_sampler.is_valid():
		var h: Variant = height_sampler.call(wx, wz)
		if h is float:
			return float(h)
	return NAN


static func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for ch: Node in node.get_children():
		var found: AnimationPlayer = _find_anim_player(ch)
		if found != null:
			return found
	return null



# --- Stage 8: free driving -----------------------------------------------------------

## Pure arcade bicycle step. `state` {speed, steer, yaw}; `input` {throttle -1..1,
## steer -1..1 (right +), handbrake}. Returns the next state plus `yaw_rate`.
static func step_kinematics(state: Dictionary, input: Dictionary, delta: float) -> Dictionary:
	var spd: float = float(state.get("speed", 0.0))
	var st: float = float(state.get("steer", 0.0))
	var yaw: float = float(state.get("yaw", 0.0))
	var throttle: float = clampf(float(input.get("throttle", 0.0)), -1.0, 1.0)
	var steer_in: float = clampf(float(input.get("steer", 0.0)), -1.0, 1.0)
	if bool(input.get("handbrake", false)):
		spd = move_toward(spd, 0.0, HANDBRAKE_MPS2 * delta)
	elif throttle > 0.0:
		spd += (BRAKE_MPS2 if spd < 0.0 else ACCEL_MPS2) * throttle * delta
	elif throttle < 0.0:
		spd += (BRAKE_MPS2 if spd > 0.0 else ACCEL_MPS2 * 0.6) * throttle * delta
	else:
		spd = move_toward(spd, 0.0, COAST_MPS2 * delta)
	spd = clampf(spd, -MAX_REVERSE_MPS, MAX_FORWARD_MPS)
	st = move_toward(st, steer_in, STEER_RATE * delta)
	var lock: float = lerpf(STEER_LOCK_LOW_RAD, STEER_LOCK_HIGH_RAD, clampf(absf(spd) / MAX_FORWARD_MPS, 0.0, 1.0))
	# Vehicle faces -Z; positive yaw turns left, so steering right (+) is negative yaw rate.
	var yaw_rate: float = -spd / WHEELBASE_M * tan(st * lock)
	yaw = wrapf(yaw + yaw_rate * delta, -PI, PI)
	return {"speed": spd, "steer": st, "yaw": yaw, "yaw_rate": yaw_rate}


static func forward_from_yaw(yaw: float) -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


func begin_driving() -> void:
	if is_driving:
		return
	is_driving = true
	yaw_rad = global_transform.basis.get_euler().y
	speed_mps = 0.0
	steer = 0.0
	current_stop_id = &""
	_pitch = 0.0
	_roll = 0.0
	Signals.vehicle_drive_state_changed.emit(true, 0.0)
	Signals.noise_emitted.emit(global_position, 0.7, &"vehicle_engine")


func can_exit() -> bool:
	return absf(speed_mps) <= EXIT_MAX_SPEED_MPS


func end_driving() -> void:
	if not is_driving:
		return
	is_driving = false
	speed_mps = 0.0
	steer = 0.0
	current_stop_id = nearest_stop_id()
	visual_rig.tick(0.0, 0.0, 0.0, 0.0)
	if camera_rig != null:
		camera_rig.reset_to_cabin()
	Signals.vehicle_drive_state_changed.emit(false, 0.0)


## Landmark the jeep is parked at (within ~2.2 pad radii), or empty when free-parked.
func nearest_stop_id() -> StringName:
	var xz := Vector2(global_position.x, global_position.z)
	for pid: StringName in PoiCatalog.ALL_IDS:
		var def: Dictionary = PoiCatalog.get_definition(pid)
		if xz.distance_to(def["xz"] as Vector2) <= float(def["pad_radius_m"]) * 2.2:
			return pid
	return &""


## One driving tick: kinematics, world rules, terrain fit, engine noise. Returns the
## yaw change applied this tick (so the driver's view can turn with the jeep).
func drive_step(input: Dictionary, delta: float) -> float:
	var next: Dictionary = step_kinematics({"speed": speed_mps, "steer": steer, "yaw": yaw_rad}, input, delta)
	var prev_yaw: float = yaw_rad
	speed_mps = float(next["speed"])
	steer = float(next["steer"])
	var new_yaw: float = float(next["yaw"])
	_yaw_rate = float(next["yaw_rate"])
	var dir: Vector3 = forward_from_yaw(new_yaw) * signf(speed_mps)
	var step_m: float = absf(speed_mps) * delta
	var cand: Vector3 = global_position + dir * step_m
	var reason: String = check_blocked(global_position, cand, dir) if step_m > 0.0001 else ""
	if not reason.is_empty():
		if reason != last_block_reason:
			Signals.hud_toast_requested.emit(reason)
		last_block_reason = reason
		speed_mps = 0.0
		cand = global_position
	else:
		last_block_reason = ""
	yaw_rad = new_yaw
	_fit_to_terrain(cand, delta)
	var lock: float = lerpf(STEER_LOCK_LOW_RAD, STEER_LOCK_HIGH_RAD, clampf(absf(speed_mps) / MAX_FORWARD_MPS, 0.0, 1.0))
	visual_rig.tick(delta, speed_mps, steer * lock, _yaw_rate)
	_tick_engine_noise(delta)
	return wrapf(yaw_rad - prev_yaw, -PI, PI)


## Why the jeep can't move from `from` to `to` (empty string if it can).
func check_blocked(from: Vector3, to: Vector3, dir: Vector3) -> String:
	var lim: float = ReserveLayout.WORLD_HALF_EXTENT_M - FENCE_MARGIN_M
	if absf(to.x) > lim or absf(to.z) > lim:
		return "Reserve fence ahead: turn back"
	var gy: float = _sample_y(to.x, to.z)
	if not is_nan(gy):
		if gy < ReserveLayout.WATER_LEVEL_Y - MAX_WADE_DEPTH_M:
			return "Water too deep to ford here"
		var fy: float = _sample_y(from.x, from.z)
		var run: float = Vector2(to.x - from.x, to.z - from.z).length()
		if not is_nan(fy) and run > 0.001 and (gy - fy) / run > MAX_GRADE:
			return "Too steep for the cruiser"
	if _obstacle_ahead(from, dir):
		return "Something is in the way"
	return ""


func _obstacle_ahead(from: Vector3, dir: Vector3) -> bool:
	if not is_inside_tree():
		return false
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if space == null:
		return false
	var fwd: Vector3 = dir.normalized()
	var right: Vector3 = fwd.cross(Vector3.UP).normalized()
	var reach: float = 3.1 if dir.dot(forward_from_yaw(yaw_rad)) > 0.0 else 3.4
	for side: float in [-0.9, 0.0, 0.9]:
		var origin: Vector3 = from + Vector3(0.0, 0.8, 0.0) + right * side
		var q := PhysicsRayQueryParameters3D.create(origin, origin + fwd * reach, AppConfig.LAYER_ENVIRONMENT_STATIC)
		q.exclude = _own_rids
		if not space.intersect_ray(q).is_empty():
			return true
	return false


## Seats the four wheels on the terrain. With `smooth_delta` > 0 (driving) height and
## tilt ease toward the target like a soft suspension instead of snapping every tick.
func _fit_to_terrain(pos: Vector3, smooth_delta: float = 0.0) -> void:
	var basis_yaw := Basis(Vector3.UP, yaw_rad)
	var hs: Array[float] = []
	for w: Vector2 in WHEEL_LOCAL_XZ:
		var wp: Vector3 = pos + basis_yaw * Vector3(w.x, 0.0, w.y)
		var h: float = _sample_y(wp.x, wp.z)
		hs.append(pos.y if is_nan(h) else h)
	var front: float = (hs[0] + hs[1]) * 0.5
	var rear: float = (hs[2] + hs[3]) * 0.5
	var left: float = (hs[0] + hs[2]) * 0.5
	var right: float = (hs[1] + hs[3]) * 0.5
	var pitch: float = atan2(front - rear, WHEELBASE_M)
	var roll: float = atan2(left - right, TRACK_M)
	var target_y: float = (hs[0] + hs[1] + hs[2] + hs[3]) * 0.25
	var y: float = target_y
	if smooth_delta > 0.0:
		var ky: float = 1.0 - exp(-SUSPENSION_HEIGHT_RATE * smooth_delta)
		var kt: float = 1.0 - exp(-SUSPENSION_TILT_RATE * smooth_delta)
		y = clampf(lerpf(global_position.y, target_y, ky), target_y - 0.12, target_y + 0.3)
		pitch = lerpf(_pitch, pitch, kt)
		roll = lerpf(_roll, roll, kt)
	_pitch = pitch
	_roll = roll
	var b: Basis = basis_yaw * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.FORWARD, -roll)
	global_transform = Transform3D(b.orthonormalized(), Vector3(pos.x, y, pos.z))


## Engine noise for wildlife perception (1 Hz) and the HUD speed readout (8 Hz).
func _tick_engine_noise(delta: float) -> void:
	_readout_accum += delta
	if _readout_accum >= 0.125:
		_readout_accum = 0.0
		Signals.vehicle_drive_state_changed.emit(is_driving, speed_mps)
	_noise_accum += delta
	if _noise_accum < 1.0:
		return
	_noise_accum = 0.0
	var loud: float = 0.35 + 0.5 * clampf(absf(speed_mps) / MAX_FORWARD_MPS, 0.0, 1.0)
	Signals.noise_emitted.emit(global_position, loud, &"vehicle_engine")


func get_seat_world_position() -> Vector3:
	return global_transform * SEAT_LOCAL_POS


## Where the driver steps out: beside the driver door, or the first clear fallback spot
## (right side, left rear, behind) when that is inside a wall, rock or deep water.
func get_exit_world_position() -> Vector3:
	var primary: Vector3 = _grounded(global_transform * EXIT_LOCAL_POS)
	if is_exit_clear(primary):
		return primary
	for alt: Vector3 in ALT_EXIT_LOCAL_POS:
		var p: Vector3 = _grounded(global_transform * alt)
		if is_exit_clear(p):
			return p
	return primary


func has_clear_exit() -> bool:
	return is_exit_clear(get_exit_world_position())


func is_exit_clear(p: Vector3) -> bool:
	var gy: float = _sample_y(p.x, p.z)
	if not is_nan(gy) and gy < ReserveLayout.WATER_LEVEL_Y - 0.35:
		return false
	if not is_inside_tree():
		return true
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if space == null:
		return true
	var shape := CapsuleShape3D.new()
	shape.radius = EXIT_CLEARANCE_RADIUS_M
	shape.height = 1.6
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis.IDENTITY, p + Vector3(0.0, 0.95, 0.0))
	q.collision_mask = AppConfig.LAYER_ENVIRONMENT_STATIC
	q.exclude = _own_rids
	return space.intersect_shape(q, 1).is_empty()


func _grounded(p: Vector3) -> Vector3:
	var gy: float = _sample_y(p.x, p.z)
	return Vector3(p.x, (p.y if is_nan(gy) else gy) + 0.1, p.z)


## Free-parked placement from a save (position + heading), grounded on the terrain.
func place_free(world_pos: Vector3, yaw: float) -> void:
	yaw_rad = yaw
	speed_mps = 0.0
	steer = 0.0
	_fit_to_terrain(world_pos)
	current_stop_id = nearest_stop_id()
