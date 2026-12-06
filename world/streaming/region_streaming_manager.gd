class_name RegionStreamingManager
extends Node3D
## Cell-based streaming manager across the 4096 m x 4096 m reserve (16 x 16 cells
## of 256 m x 256 m). Streams POI landmarks and cell detail props with hysteresis
## (`load_radius_cells` < `unload_radius_cells`) and per-frame operation budgets
## so region crossings never hitch or thrash (PLAN.md §4, §13 Stage 2, §17).

const CELL_SIZE_M: float = 256.0
const GRID_DIM: int = 16

@export var load_radius_cells: int = 2
@export var unload_radius_cells: int = 3
@export var max_cell_ops_per_frame: int = 3

var active_cells: Dictionary = {} # Vector2i -> Node3D
var discovered_pois: Dictionary = {} # StringName -> bool
var current_biome_id: StringName = &""
var current_center_cell: Vector2i = Vector2i(-999, -999)
var total_load_ops: int = 0
var total_unload_ops: int = 0

var _terrain: Terrain3D
var _poi_buckets: Dictionary = {} # Vector2i -> Array[StringName]
var _pending_loads: Array[Vector2i] = []
var _pending_unloads: Array[Vector2i] = []
var _scene_cache: Dictionary = {}


func setup(terrain: Terrain3D) -> void:
	_terrain = terrain
	_poi_buckets.clear()
	discovered_pois.clear()
	for poi_id: StringName in PoiCatalog.ALL_IDS:
		var def: Dictionary = PoiCatalog.DEFINITIONS[poi_id]
		var xz: Vector2 = def["xz"]
		var cell: Vector2i = world_to_cell(Vector3(xz.x, 0.0, xz.y))
		if not _poi_buckets.has(cell):
			_poi_buckets[cell] = []
		(_poi_buckets[cell] as Array).append(poi_id)
		if bool(def.get("discovered_by_default", false)):
			discovered_pois[poi_id] = true


func _exit_tree() -> void:
	_scene_cache.clear()


func world_to_cell(world_pos: Vector3) -> Vector2i:
	var cx: int = clampi(
		int(floor((world_pos.x + ReserveLayout.WORLD_HALF_EXTENT_M) / CELL_SIZE_M)),
		0,
		GRID_DIM - 1
	)
	var cz: int = clampi(
		int(floor((world_pos.z + ReserveLayout.WORLD_HALF_EXTENT_M) / CELL_SIZE_M)),
		0,
		GRID_DIM - 1
	)
	return Vector2i(cx, cz)


func update_focus(world_pos: Vector3, flush_now: bool = false) -> void:
	var biome: StringName = ReserveLayout.sample_biome(world_pos.x, world_pos.z)
	if biome != current_biome_id:
		current_biome_id = biome
		Signals.region_entered.emit(biome, world_pos)

	_check_poi_discoveries(world_pos)

	var center: Vector2i = world_to_cell(world_pos)
	if center != current_center_cell:
		current_center_cell = center
		_requeue_streaming_window(center)

	if flush_now:
		flush_pending()
	else:
		_process_budget(max_cell_ops_per_frame)


func flush_pending() -> void:
	while not _pending_unloads.is_empty() or not _pending_loads.is_empty():
		_process_budget(64)


func get_active_cell_count() -> int:
	return active_cells.size()


func is_poi_loaded(poi_id: StringName) -> bool:
	if not PoiCatalog.has_poi(poi_id):
		return false
	var xz: Vector2 = PoiCatalog.DEFINITIONS[poi_id]["xz"]
	var cell: Vector2i = world_to_cell(Vector3(xz.x, 0.0, xz.y))
	if not active_cells.has(cell):
		return false
	var cell_root: Node3D = active_cells[cell] as Node3D
	return cell_root != null and cell_root.has_node("POI_" + String(poi_id))


func _requeue_streaming_window(center: Vector2i) -> void:
	_pending_loads.clear()
	_pending_unloads.clear()

	# Unload cells outside unload_radius_cells (hysteresis prevents edge thrashing)
	for existing_cell: Vector2i in active_cells.keys():
		var dist: int = maxi(absi(existing_cell.x - center.x), absi(existing_cell.y - center.y))
		if dist > unload_radius_cells:
			_pending_unloads.append(existing_cell)

	# Load cells inside load_radius_cells sorted nearest-first
	var candidates: Array[Vector2i] = []
	for dz: int in range(-load_radius_cells, load_radius_cells + 1):
		for dx: int in range(-load_radius_cells, load_radius_cells + 1):
			var c := Vector2i(center.x + dx, center.y + dz)
			if c.x < 0 or c.x >= GRID_DIM or c.y < 0 or c.y >= GRID_DIM:
				continue
			if not active_cells.has(c):
				candidates.append(c)

	candidates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return (a - center).length_squared() < (b - center).length_squared()
	)
	_pending_loads = candidates


func _process_budget(budget: int) -> void:
	var ops: int = 0
	var changed: bool = false
	while ops < budget and not _pending_unloads.is_empty():
		var cell_u: Vector2i = _pending_unloads.pop_front()
		if active_cells.has(cell_u):
			var node_u: Node3D = active_cells[cell_u] as Node3D
			active_cells.erase(cell_u)
			if node_u != null:
				node_u.free()
			total_unload_ops += 1
			ops += 1
			changed = true

	while ops < budget and not _pending_loads.is_empty():
		var cell_l: Vector2i = _pending_loads.pop_front()
		if not active_cells.has(cell_l):
			var cell_node: Node3D = _instantiate_cell(cell_l)
			add_child(cell_node)
			active_cells[cell_l] = cell_node
			total_load_ops += 1
			ops += 1
			changed = true

	if changed:
		Signals.streaming_cells_changed.emit(active_cells.size(), current_center_cell)


func _instantiate_cell(cell: Vector2i) -> Node3D:
	var cell_root := Node3D.new()
	cell_root.name = "Cell_%02d_%02d" % [cell.x, cell.y]
	if _poi_buckets.has(cell):
		var poi_list: Array = _poi_buckets[cell]
		for poi_id: StringName in poi_list:
			var def: Dictionary = PoiCatalog.DEFINITIONS[poi_id]
			var xz: Vector2 = def["xz"]
			var gy: float = _sample_ground_y(xz.x, xz.y)
			var poi_node: Node3D = PoiBuilder.build_poi_node(poi_id, def, gy, _scene_cache)
			cell_root.add_child(poi_node)
	return cell_root


func _sample_ground_y(wx: float, wz: float) -> float:
	if _terrain != null and _terrain.data != null:
		var h: float = float(_terrain.data.get_height(Vector3(wx, 0.0, wz)))
		if not is_nan(h):
			return h
	return 22.0


func _check_poi_discoveries(world_pos: Vector3) -> void:
	var p2 := Vector2(world_pos.x, world_pos.z)
	for poi_id: StringName in PoiCatalog.ALL_IDS:
		if discovered_pois.has(poi_id):
			continue
		var def: Dictionary = PoiCatalog.DEFINITIONS[poi_id]
		var xz: Vector2 = def["xz"]
		if p2.distance_to(xz) <= float(def.get("discover_radius_m", 45.0)):
			discovered_pois[poi_id] = true
			var gy: float = _sample_ground_y(xz.x, xz.y)
			Signals.poi_discovered.emit(
				poi_id,
				str(def.get("display_name", String(poi_id))),
				def.get("icon_kind", &"overlook") as StringName,
				Vector3(xz.x, gy, xz.y)
			)
