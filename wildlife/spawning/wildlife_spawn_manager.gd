class_name WildlifeSpawnManager
extends Node3D
## Biome-weighted, cell-streamed wildlife population manager & distance-tiered
## AI scheduler (`wildlife/spawning/`, PLAN.md §4.4, §13 Stage 3, §22, §23).
## Zero direct dependencies on `player/`, `world/`, `ui/`, or `audio/` — binds
## via `Signals`, `ReserveLayout` (`data/`), and `terrain_3d_provider` group.

const CELL_SIZE_M: float = 256.0
const GRID_DIM: int = 16
## Pop-up blind shell half-width is ~0.85 m: concealment only counts inside it.
const PORTABLE_BLIND_INSIDE_M: float = 1.2
const HIDE_SEAT_KINDS: Array[StringName] = [&"portable_blind", &"hide_port"]

@export var spawn_radius_cells: int = 2
@export var despawn_radius_cells: int = 3
@export var max_active_creatures: int = 160
@export var auto_populate_on_ready: bool = true

var active_creatures: Array[Creature] = []
var cell_populations: Dictionary = {} # Vector2i -> Array[Creature]
var current_center_cell: Vector2i = Vector2i(-999, -999)

var _observer_pos: Vector3 = Vector3.ZERO
var _observer_prev_pos: Vector3 = Vector3.ZERO
var _observer_yaw_deg: float = 0.0
var _observer_stance: StringName = &"idle"
var _observer_speed_mps: float = 0.0
var _observer_valid: bool = false
var _binoculars_active: bool = false
var _binoculars_hold_sec: float = 0.0
## Stage 8: binocular species-ID reach (thermal monocular raises it to 290 m).
var binocular_id_range_m: float = 180.0
var _portable_blind_active: bool = false
var _portable_blind_pos: Vector3 = Vector3.ZERO
var _vehicle_hide_active: bool = false
## Sitting inside the pop-up blind or at a fixed hide's viewing port conceals fully.
var _seated_in_hide: bool = false
var _vehicle_hide_pos: Vector3 = Vector3.ZERO
var _last_call_time_sec: float = -100.0
var _elapsed_sec: float = 0.0
var _mid_accum_sec: float = 0.0
var _far_accum_sec: float = 0.0
var _fallback_noise: FastNoiseLite


func _ready() -> void:
	var seed_val: int = DeterministicRng.get_master_seed() if DeterministicRng != null else 20261205
	_fallback_noise = ReserveLayout.make_terrain_noise(seed_val)
	_connect_signals()
	if auto_populate_on_ready:
		update_streaming_focus(Vector3.ZERO)


func _exit_tree() -> void:
	_disconnect_signals()
	clear_all_creatures()


func _physics_process(delta: float) -> void:
	if active_creatures.is_empty():
		return
	if _observer_valid and delta > 0.0001:
		var inst_spd: float = _observer_pos.distance_to(_observer_prev_pos) / delta
		_observer_speed_mps = lerpf(_observer_speed_mps, clampf(inst_spd, 0.0, 14.0), 0.35)
		_observer_prev_pos = _observer_pos

	_elapsed_sec += delta
	_mid_accum_sec += delta
	_far_accum_sec += delta
	var run_mid: bool = _mid_accum_sec >= 0.10
	var run_far: bool = _far_accum_sec >= 0.50
	var mid_dt: float = _mid_accum_sec
	var far_dt: float = _far_accum_sec
	if run_mid:
		_mid_accum_sec = 0.0
	if run_far:
		_far_accum_sec = 0.0

	var eff_stance: StringName = _observer_stance
	# Concealment needs the observer *inside* the pop-up blind (shell ~0.85 m), not
	# merely near it; seated at a blind window or a fixed hide port always counts.
	if _seated_in_hide or (_portable_blind_active and _observer_pos.distance_to(_portable_blind_pos) <= PORTABLE_BLIND_INSIDE_M):
		eff_stance = &"blind"
	# Reserve wildlife is habituated to the parked safari cruiser: its deck acts as a hide.
	if _vehicle_hide_active and _observer_pos.distance_to(_vehicle_hide_pos) <= 3.4:
		eff_stance = &"blind"

	for c: Creature in active_creatures:
		if not is_instance_valid(c):
			continue
		c.set_observer_state(_observer_pos, _observer_valid, eff_stance, _observer_speed_mps)
		var dist: float = c.global_position.distance_to(_observer_pos)
		if dist <= 140.0:
			c.step_ai(delta)
		elif dist <= 360.0 and run_mid:
			c.step_ai(mid_dt)
		elif dist > 360.0 and run_far:
			c.step_ai(far_dt)

	if _binoculars_active and _observer_valid:
		_evaluate_binocular_identification(delta)


func clear_all_creatures() -> void:
	for c: Creature in active_creatures:
		if is_instance_valid(c):
			c.free()
	active_creatures.clear()
	cell_populations.clear()
	current_center_cell = Vector2i(-999, -999)


func spawn_species_group(
	species_id: StringName,
	anchor_xz: Vector2,
	count: int,
	group_seed: int
) -> Array[Creature]:
	var rng := RandomNumberGenerator.new()
	rng.seed = group_seed
	var spawned: Array[Creature] = []
	var water_xz: Vector2 = _nearest_water_point(anchor_xz)

	for i: int in range(count):
		if active_creatures.size() >= max_active_creatures:
			break
		var sp_res: SpeciesResource = SpeciesCatalog.create_species_resource(species_id)
		var offset_r: float = 0.0 if i == 0 else rng.randf_range(2.8, 8.5)
		var offset_ang: float = rng.randf_range(0.0, TAU)
		var wx: float = anchor_xz.x + cos(offset_ang) * offset_r
		var wz: float = anchor_xz.y + sin(offset_ang) * offset_r
		var wy: float = sample_ground_height(wx, wz)
		if sp_res.water_affinity >= 0.8:
			wy = maxf(wy, ReserveLayout.WATER_LEVEL_Y - 0.18)

		var creature := Creature.new()
		creature.name = "%s_%d_%d" % [String(species_id), abs(group_seed % 10000), i]
		creature.auto_tick_in_physics = false
		creature.height_sampler = Callable(self, "sample_ground_height")
		creature.neighbor_provider = Callable(self, "get_conspecific_neighbors")
		creature.setup_creature(sp_res, Vector3(wx, wy, wz), group_seed + i * 7919, water_xz)
		add_child(creature)
		active_creatures.append(creature)
		spawned.append(creature)
	return spawned


func get_conspecific_neighbors(requester: Creature, radius_m: float) -> Array[Creature]:
	var found: Array[Creature] = []
	if requester == null or requester.species == null:
		return found
	var r_sq: float = radius_m * radius_m
	var sp_id: StringName = requester.species.species_id
	for other: Creature in active_creatures:
		if is_instance_valid(other) and other != requester and other.species != null:
			if other.species.species_id == sp_id:
				if requester.global_position.distance_squared_to(other.global_position) <= r_sq:
					found.append(other)
	return found


func update_streaming_focus(world_pos: Vector3) -> void:
	var cx: int = clampi(int(floor((world_pos.x + ReserveLayout.WORLD_HALF_EXTENT_M) / CELL_SIZE_M)), 0, GRID_DIM - 1)
	var cz: int = clampi(int(floor((world_pos.z + ReserveLayout.WORLD_HALF_EXTENT_M) / CELL_SIZE_M)), 0, GRID_DIM - 1)
	var center := Vector2i(cx, cz)
	if center == current_center_cell:
		return
	current_center_cell = center

	# Despawn cells beyond despawn_radius_cells (hysteresis prevents thrashing)
	var to_remove: Array[Vector2i] = []
	for cell_k: Vector2i in cell_populations.keys():
		var dist_c: int = maxi(absi(cell_k.x - center.x), absi(cell_k.y - center.y))
		if dist_c > despawn_radius_cells:
			to_remove.append(cell_k)
	for rem: Vector2i in to_remove:
		var pop: Array = cell_populations[rem]
		cell_populations.erase(rem)
		for c_v: Variant in pop:
			var c: Creature = c_v as Creature
			if is_instance_valid(c):
				active_creatures.erase(c)
				c.free()

	# Populate cells inside spawn_radius_cells
	for dz: int in range(-spawn_radius_cells, spawn_radius_cells + 1):
		for dx: int in range(-spawn_radius_cells, spawn_radius_cells + 1):
			var cell := Vector2i(center.x + dx, center.y + dz)
			if cell.x < 0 or cell.x >= GRID_DIM or cell.y < 0 or cell.y >= GRID_DIM:
				continue
			if not cell_populations.has(cell):
				cell_populations[cell] = _populate_cell_ecologically(cell)


func sample_ground_height(wx: float, wz: float) -> float:
	if is_inside_tree():
		var t3d: Node = get_tree().get_first_node_in_group(&"terrain_3d_provider")
		if t3d != null:
			var data_v: Variant = t3d.get("data")
			if data_v is Object and (data_v as Object).has_method(&"get_height"):
				var h: float = float((data_v as Object).call(&"get_height", Vector3(wx, 0.0, wz)))
				if not is_nan(h):
					return h
	return ReserveLayout.sample_height(wx, wz, _fallback_noise)


func get_species_counts() -> Dictionary:
	var counts: Dictionary = {}
	for c: Creature in active_creatures:
		if is_instance_valid(c) and c.species != null:
			var sid: StringName = c.species.species_id
			counts[sid] = int(counts.get(sid, 0)) + 1
	return counts


func _populate_cell_ecologically(cell: Vector2i) -> Array[Creature]:
	var spawned_in_cell: Array[Creature] = []
	if active_creatures.size() >= max_active_creatures:
		return spawned_in_cell

	var base_seed: int = DeterministicRng.get_master_seed() if DeterministicRng != null else 20261205
	var cell_seed: int = int((base_seed * 73856093) ^ (cell.x * 19349663) ^ (cell.y * 83492791)) & 0x7FFFFFFF
	var rng := RandomNumberGenerator.new()
	rng.seed = cell_seed

	var cell_min_x: float = -ReserveLayout.WORLD_HALF_EXTENT_M + float(cell.x) * CELL_SIZE_M
	var cell_min_z: float = -ReserveLayout.WORLD_HALF_EXTENT_M + float(cell.y) * CELL_SIZE_M

	# 1–2 ecological encounter groups per 256x256m cell
	var encounter_slots: int = rng.randi_range(1, 2)
	for slot: int in range(encounter_slots):
		var ax: float = cell_min_x + rng.randf_range(36.0, CELL_SIZE_M - 36.0)
		var az: float = cell_min_z + rng.randf_range(36.0, CELL_SIZE_M - 36.0)
		if _is_near_poi_hub(ax, az):
			continue
		var biome: StringName = ReserveLayout.sample_biome(ax, az)
		var sp_id: StringName = SpeciesCatalog.pick_species_for_biome(biome, rng)
		var sp_spec: Dictionary = SpeciesCatalog.get_spec(sp_id)

		# Snap wetland waders near water, land mammals onto dry ground
		var ay: float = sample_ground_height(ax, az)
		if float(sp_spec["water_affinity"]) >= 0.8:
			var w_pt: Vector2 = _nearest_water_point(Vector2(ax, az))
			ax = lerpf(ax, w_pt.x, 0.72)
			az = lerpf(az, w_pt.y, 0.72)
		elif ay < ReserveLayout.WATER_LEVEL_Y + 0.6:
			continue

		var grp_count: int = rng.randi_range(int(sp_spec["group_min"]), int(sp_spec["group_max"]))
		var grp: Array[Creature] = spawn_species_group(sp_id, Vector2(ax, az), grp_count, cell_seed + slot * 997)
		spawned_in_cell.append_array(grp)

	return spawned_in_cell


func _is_near_poi_hub(wx: float, wz: float) -> bool:
	var p := Vector2(wx, wz)
	for poi_id: StringName in PoiCatalog.ALL_IDS:
		var xz: Vector2 = PoiCatalog.DEFINITIONS[poi_id]["xz"]
		if p.distance_to(xz) < 38.0:
			return true
	return false


func _nearest_water_point(from_xz: Vector2) -> Vector2:
	var lake_dir: Vector2 = from_xz - ReserveLayout.LAKE_CENTER_XZ
	var lake_shore: Vector2 = ReserveLayout.LAKE_CENTER_XZ + (
		lake_dir.normalized() if lake_dir.length_squared() > 1.0 else Vector2(-1.0, 0.0)
	) * (ReserveLayout.LAKE_RADIUS_M - 12.0)

	var clamped_z: float = clampf(from_xz.y, -980.0, 1920.0)
	var river_bank := Vector2(ReserveLayout.get_river_center_x(clamped_z) - 24.0, clamped_z)

	var marsh_pt: Vector2 = ReserveLayout.MARSH_CENTER_XZ + Vector2(85.0, -65.0)
	var best: Vector2 = lake_shore
	var best_d: float = from_xz.distance_to(lake_shore)
	for cand: Vector2 in [river_bank, marsh_pt]:
		var d: float = from_xz.distance_to(cand)
		if d < best_d:
			best_d = d
			best = cand
	return best


func _evaluate_binocular_identification(delta: float) -> void:
	var yaw_rad: float = deg_to_rad(_observer_yaw_deg)
	var look_xz := Vector2(-sin(yaw_rad), -cos(yaw_rad)).normalized()
	for c: Creature in active_creatures:
		if not is_instance_valid(c):
			continue
		var to_c := Vector2(c.global_position.x - _observer_pos.x, c.global_position.z - _observer_pos.z)
		var d: float = to_c.length()
		if d > 4.0 and d < binocular_id_range_m and look_xz.dot(to_c / d) > 0.985:
			_binoculars_hold_sec += delta
			if _binoculars_hold_sec >= 0.45:
				_binoculars_hold_sec = 0.0
				Signals.wildlife_observed.emit(c.species.species_id, c.current_behavior_tag, d)
			return
	_binoculars_hold_sec = 0.0


func _connect_signals() -> void:
	Signals.player_heading_changed.connect(_on_player_heading_changed)
	Signals.player_state_changed.connect(_on_player_state_changed)
	Signals.noise_emitted.connect(_on_noise_emitted)
	Signals.equipment_changed.connect(_on_equipment_changed)
	Signals.portable_blind_changed.connect(_on_portable_blind_changed)
	Signals.vehicle_hide_changed.connect(_on_vehicle_hide_changed)
	Signals.player_seat_changed.connect(_on_player_seat_changed)
	Signals.spotting_scope_used.connect(_on_spotting_scope_used)
	Signals.wildlife_call_used.connect(_on_wildlife_call_used)
	Signals.field_modifiers_changed.connect(_on_field_modifiers_changed)


func _disconnect_signals() -> void:
	if Signals.player_heading_changed.is_connected(_on_player_heading_changed):
		Signals.player_heading_changed.disconnect(_on_player_heading_changed)
	if Signals.player_state_changed.is_connected(_on_player_state_changed):
		Signals.player_state_changed.disconnect(_on_player_state_changed)
	if Signals.noise_emitted.is_connected(_on_noise_emitted):
		Signals.noise_emitted.disconnect(_on_noise_emitted)
	if Signals.equipment_changed.is_connected(_on_equipment_changed):
		Signals.equipment_changed.disconnect(_on_equipment_changed)
	if Signals.portable_blind_changed.is_connected(_on_portable_blind_changed):
		Signals.portable_blind_changed.disconnect(_on_portable_blind_changed)
	if Signals.vehicle_hide_changed.is_connected(_on_vehicle_hide_changed):
		Signals.vehicle_hide_changed.disconnect(_on_vehicle_hide_changed)
	if Signals.player_seat_changed.is_connected(_on_player_seat_changed):
		Signals.player_seat_changed.disconnect(_on_player_seat_changed)
	if Signals.spotting_scope_used.is_connected(_on_spotting_scope_used):
		Signals.spotting_scope_used.disconnect(_on_spotting_scope_used)
	if Signals.wildlife_call_used.is_connected(_on_wildlife_call_used):
		Signals.wildlife_call_used.disconnect(_on_wildlife_call_used)
	if Signals.field_modifiers_changed.is_connected(_on_field_modifiers_changed):
		Signals.field_modifiers_changed.disconnect(_on_field_modifiers_changed)
	WildlifePerception.reset_observer_modifiers()


func _on_player_heading_changed(yaw_deg: float, world_pos: Vector3) -> void:
	if not _observer_valid:
		_observer_prev_pos = world_pos
	_observer_valid = true
	_observer_yaw_deg = yaw_deg
	_observer_pos = world_pos
	update_streaming_focus(world_pos)


func _on_player_state_changed(_prev: StringName, new_state: StringName) -> void:
	_observer_stance = new_state


func _on_noise_emitted(world_pos: Vector3, loudness: float, _source_tag: StringName) -> void:
	var max_r_sq: float = 115.0 * 115.0
	for c: Creature in active_creatures:
		if is_instance_valid(c) and c.global_position.distance_squared_to(world_pos) <= max_r_sq:
			c.receive_noise_event(world_pos, loudness)


func _on_equipment_changed(equipment_id: StringName, is_raised: bool) -> void:
	_binoculars_active = is_raised and equipment_id == &"binoculars"
	if not _binoculars_active:
		_binoculars_hold_sec = 0.0


func _on_portable_blind_changed(is_deployed: bool, world_pos: Vector3) -> void:
	_portable_blind_active = is_deployed
	_portable_blind_pos = world_pos


func _on_player_seat_changed(is_seated: bool, seat_kind: StringName) -> void:
	_seated_in_hide = is_seated and HIDE_SEAT_KINDS.has(seat_kind)


func _on_vehicle_hide_changed(is_occupied: bool, world_pos: Vector3) -> void:
	_vehicle_hide_active = is_occupied
	_vehicle_hide_pos = world_pos


## Fixed tower/overlook spotting telescope: identifies the nearest individual of every
## species within the scan radius (a long-range, stationary binocular sweep).
func scan_from_spotting_scope(scope_pos: Vector3, scan_radius_m: float) -> Dictionary:
	var nearest: Dictionary = {}
	for c: Creature in active_creatures:
		if not is_instance_valid(c) or c.species == null:
			continue
		var d: float = c.global_position.distance_to(scope_pos)
		if d > scan_radius_m:
			continue
		var sid: StringName = c.species.species_id
		if not nearest.has(sid) or d < float((nearest[sid] as Dictionary)["dist"]):
			nearest[sid] = {"dist": d, "tag": c.current_behavior_tag}
	for sid_v: Variant in nearest.keys():
		var rec: Dictionary = nearest[sid_v] as Dictionary
		Signals.wildlife_observed.emit(sid_v as StringName, rec["tag"] as StringName, float(rec["dist"]))
	return nearest


func _on_spotting_scope_used(_scope_id: StringName, world_pos: Vector3, scan_radius_m: float) -> void:
	scan_from_spotting_scope(world_pos, scan_radius_m)


func _on_wildlife_call_used(
	target_group: StringName,
	world_pos: Vector3,
	effective_radius_m: float
) -> void:
	var is_overused: bool = (_elapsed_sec - _last_call_time_sec) < 5.5
	_last_call_time_sec = _elapsed_sec
	var max_r_sq: float = effective_radius_m * effective_radius_m
	for c: Creature in active_creatures:
		if not is_instance_valid(c) or c.species == null:
			continue
		if c.global_position.distance_squared_to(world_pos) > max_r_sq:
			continue
		var sp_id: StringName = c.species.species_id
		var matches: bool = false
		if target_group == &"cervid":
			matches = sp_id in [&"roe_deer", &"red_deer", &"eurasian_moose"]
		elif target_group == &"predator":
			matches = sp_id in [&"red_fox", &"eurasian_lynx"]
		elif target_group == &"woodland_small":
			matches = sp_id in [&"european_robin", &"red_squirrel", &"great_spotted_woodpecker"]
		else:
			matches = (sp_id == target_group)
		if matches:
			c.receive_lure_call(world_pos, is_overused)


## Stage 8: passive fieldcraft (scent cover, ghillie suit, thermal monocular).
func _on_field_modifiers_changed(modifiers: Dictionary) -> void:
	binocular_id_range_m = float(modifiers.get("binocular_id_range_m", 180.0))
	WildlifePerception.observer_sight_mult = clampf(float(modifiers.get("sight_mult", 1.0)), 0.2, 1.0)
	WildlifePerception.observer_scent_mult = clampf(float(modifiers.get("scent_mult", 1.0)), 0.2, 1.0)


## Stage 8: remove specific (non-streamed) creatures, e.g. a finished rare encounter.
func despawn_creatures(creatures: Array[Creature]) -> void:
	for c: Creature in creatures:
		if is_instance_valid(c):
			active_creatures.erase(c)
			c.queue_free()
