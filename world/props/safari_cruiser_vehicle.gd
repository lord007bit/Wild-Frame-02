class_name SafariCruiserVehicle
extends Node3D
## Interactive open-top Safari Cruiser (`res://world/props/`, PLAN.md §6, §13 Stage 7).
## - Persistent (non-streamed) reserve vehicle parked at a discovered POI.
## - `[E] Drive` fast-travels along the reserve track network to the next discovered
##   landmark: costs in-game time (distance / 9 m/s) and the engine flushes nearby
##   wildlife on arrival (`Signals.noise_emitted`), so it is a trade-off, not a free warp.
## - `[E] Climb` puts the player on the raised rear spotting deck (~1.3 m) — an elevated
##   vantage point; while standing on the deck the habituated reserve wildlife treats the
##   parked vehicle as a hide (`Signals.vehicle_hide_changed`).

const MODEL_PATH: String = "res://world/landmarks/safari_cruiser.glb"
const DRIVE_SPEED_MPS: float = 9.0
const TRACK_WINDING_FACTOR: float = 1.28
const ARRIVAL_NOISE_LOUDNESS: float = 0.92
## Rear tiered-bench deck, local space (vehicle faces -Z, rear is +Z).
const DECK_LOCAL_POS: Vector3 = Vector3(0.0, 1.32, 1.35)
const DECK_HIDE_RADIUS_M: float = 1.9
const KIND_DRIVE: StringName = &"safari_cruiser_drive"
const KIND_DECK: StringName = &"safari_cruiser_deck"

var height_sampler: Callable = Callable()
var current_stop_id: StringName = &"ranger_camp"
var travel_count: int = 0
var total_distance_m: float = 0.0
var is_deck_occupied: bool = false
var model_root: Node3D
var anim_player: AnimationPlayer
var drive_prop: InteractableProp
var deck_prop: InteractableProp


func _ready() -> void:
	_build_visual()
	_build_colliders()
	_build_interactables()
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
	_play_clip(&"Drive_Forward")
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
	add_child(model_root)
	anim_player = _find_anim_player(model_root)
	_play_clip(&"Suspension_Travel")


func _build_colliders() -> void:
	_add_box("ChassisCollider", Vector3(0.0, 0.62, -1.15), Vector3(2.3, 0.9, 2.9))
	_add_box("SpottingDeck", Vector3(0.0, 1.17, 1.35), Vector3(2.1, 0.3, 2.6))
	_add_box("RearStep", Vector3(0.0, 0.5, 2.82), Vector3(1.1, 0.24, 0.42))


func _build_interactables() -> void:
	drive_prop = _make_prop("CruiserDriverDoor", KIND_DRIVE, "Drive Safari Cruiser to next landmark", Vector3(-1.35, 1.0, -0.55))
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


func _play_clip(clip: StringName) -> void:
	if anim_player == null or AppConfig.headless_mode:
		return
	if anim_player.has_animation(clip):
		anim_player.play(clip, 0.25)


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
