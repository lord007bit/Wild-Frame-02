class_name PoiDressingBuilder
extends RefCounted
## Stage 7 landmark set-dressing for hand-authored POIs (`res://world/pois/`,
## PLAN.md §13 Stage 7, §22): trailhead signposts, wayfinding cairns, timber trail
## fences, camp picnic tables, the river-ford footbridge, the old-growth English oak
## grove, and interactive `SpottingScopeProp` telescopes at towers/overlooks.
## All props are real-scale `-Z`-forward grounded `.glb`s with box colliders.

const PROP_PATHS: Dictionary = {
	&"trailhead_signpost": "res://world/landmarks/trailhead_signpost.glb",
	&"wayfinding_cairn": "res://world/landmarks/wayfinding_cairn.glb",
	&"wooden_trail_fence": "res://world/landmarks/wooden_trail_fence.glb",
	&"camp_picnic_table_bench": "res://world/landmarks/camp_picnic_table_bench.glb",
	&"tower_spotting_telescope": "res://world/landmarks/tower_spotting_telescope.glb",
	&"wooden_footbridge": "res://world/landmarks/wooden_footbridge.glb",
	&"english_oak_set": "res://world/foliage/english_oak_set.glb",
}

## Collider half-extent sizes (m) and centre heights per prop.
const PROP_COLLIDERS: Dictionary = {
	&"wayfinding_cairn": [Vector3(0.7, 1.0, 0.66), 0.5],
	&"wooden_trail_fence": [Vector3(3.6, 1.15, 0.2), 0.58],
	&"wooden_footbridge": [Vector3(7.2, 0.22, 1.6), 1.05],
}

## Per-POI dressing rows: [prop_key, local position, yaw degrees].
const POI_DRESSING: Dictionary = {
	&"ranger_camp": [
		[&"camp_picnic_table_bench", Vector3(-6.0, 0.0, 8.2), 14.0],
		[&"wooden_trail_fence", Vector3(-10.5, 0.0, -4.0), 90.0],
		[&"wooden_trail_fence", Vector3(-10.5, 0.0, -0.3), 90.0],
		[&"wooden_trail_fence", Vector3(-8.6, 0.0, -6.0), 0.0],
		[&"wayfinding_cairn", Vector3(9.5, 0.0, 9.0), 25.0],
	],
	# Tower telescopes stand on the lookout deck (y 7.22), south side, aimed outward (X6).
	&"tower_nw": [
		[&"tower_spotting_telescope", Vector3(-0.6, 7.22, 2.36), 180.0],
		[&"wooden_trail_fence", Vector3(7.4, 0.0, 0.6), 90.0],
	],
	&"tower_se": [
		[&"tower_spotting_telescope", Vector3(-0.6, 7.22, 2.36), 180.0],
		[&"wooden_trail_fence", Vector3(-6.8, 0.0, -0.4), 90.0],
		[&"camp_picnic_table_bench", Vector3(5.8, 0.0, 5.0), -20.0],
	],
	&"ranger_station_n": [
		[&"camp_picnic_table_bench", Vector3(6.0, 0.0, 7.0), 8.0],
		[&"wooden_trail_fence", Vector3(-6.4, 0.0, 6.4), 0.0],
	],
	&"lakeshore_blind": [
		[&"wayfinding_cairn", Vector3(-4.6, 0.0, -9.5), 0.0],
	],
	&"marsh_boardwalk": [
		[&"wayfinding_cairn", Vector3(3.2, 0.0, 9.0), 40.0],
	],
	&"river_ford": [
		[&"wooden_footbridge", Vector3(0.0, 0.25, -6.0), 0.0],
		[&"wayfinding_cairn", Vector3(-6.4, 0.0, 4.0), 10.0],
	],
	&"hidden_glade": [
		[&"english_oak_set", Vector3(-19.7, -0.3, -4.0), 0.0],
		[&"wayfinding_cairn", Vector3(2.5, 0.0, 3.0), 0.0],
	],
	&"eagle_aerie_cliff": [
		[&"tower_spotting_telescope", Vector3(7.5, 0.0, 6.5), -135.0],
	],
}


static func attach_dressing(root: Node3D, poi_id: StringName, scene_cache: Dictionary) -> int:
	var rows: Array = POI_DRESSING.get(poi_id, []) as Array
	var placed: int = 0
	for row_v: Variant in rows:
		var row: Array = row_v as Array
		var key: StringName = row[0] as StringName
		var node: Node3D = _build_prop(key, poi_id, scene_cache)
		if node == null:
			continue
		node.position = row[1] as Vector3
		node.rotation.y = deg_to_rad(float(row[2]))
		root.add_child(node)
		placed += 1
	return placed


static func build_station_signpost(scene_cache: Dictionary) -> Node3D:
	return instantiate_glb(str(PROP_PATHS[&"trailhead_signpost"]), scene_cache)


static func build_wayfinding_cairn(scene_cache: Dictionary) -> Node3D:
	return instantiate_glb(str(PROP_PATHS[&"wayfinding_cairn"]), scene_cache)


static func _build_prop(key: StringName, poi_id: StringName, scene_cache: Dictionary) -> Node3D:
	if key == &"tower_spotting_telescope":
		return _build_spotting_scope(poi_id, scene_cache)
	if key == &"camp_picnic_table_bench":
		return _build_picnic_table(scene_cache)
	var visual: Node3D = instantiate_glb(str(PROP_PATHS.get(key, "")), scene_cache)
	if visual == null:
		return null
	var holder := Node3D.new()
	holder.name = String(key).to_pascal_case()
	holder.set_meta(&"dressing_key", key)
	holder.add_child(visual)
	if PROP_COLLIDERS.has(key):
		var spec: Array = PROP_COLLIDERS[key] as Array
		var surface: StringName = SurfaceCatalog.SURFACE_ROCK if key == &"wayfinding_cairn" else SurfaceCatalog.SURFACE_WOOD
		_add_box_collider(holder, spec[0] as Vector3, float(spec[1]), surface)
	return holder


static func _build_spotting_scope(poi_id: StringName, scene_cache: Dictionary) -> Node3D:
	var prop := SpottingScopeProp.new()
	prop.name = "SpottingTelescope"
	prop.interact_id = StringName("scope_" + String(poi_id))
	prop.interact_kind = &"spotting_scope"
	prop.prompt_label = "Scan with spotting telescope"
	prop.set_meta(&"dressing_key", &"tower_spotting_telescope")
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.4, 1.45, 0.66)
	cs.shape = shape
	cs.position = Vector3(0.0, 0.72, 0.0)
	prop.add_child(cs)
	var visual: Node3D = instantiate_glb(str(PROP_PATHS[&"tower_spotting_telescope"]), scene_cache)
	if visual != null:
		prop.add_child(visual)
	return prop


## Picnic table: a solid table body plus two bench `SeatProp`s (seat top y 0.47) that
## face the table, so the player can sit down on either side (#3).
static func _build_picnic_table(scene_cache: Dictionary) -> Node3D:
	var visual: Node3D = instantiate_glb(str(PROP_PATHS[&"camp_picnic_table_bench"]), scene_cache)
	if visual == null:
		return null
	var holder := Node3D.new()
	holder.name = "CampPicnicTableBench"
	holder.set_meta(&"dressing_key", &"camp_picnic_table_bench")
	holder.add_child(visual)
	var top := StaticBody3D.new()
	top.name = "TableCollider"
	top.collision_layer = AppConfig.LAYER_ENVIRONMENT_STATIC
	top.collision_mask = 0
	top.set_meta(&"surface_id", SurfaceCatalog.SURFACE_WOOD)
	var tcs := CollisionShape3D.new()
	var tbox := BoxShape3D.new()
	tbox.size = Vector3(2.06, 0.77, 0.9)
	tcs.shape = tbox
	tcs.position = Vector3(0.0, 0.385, 0.0)
	top.add_child(tcs)
	holder.add_child(top)
	for side: float in [1.0, -1.0]:
		var seat := SeatProp.new()
		seat.name = "BenchSeat" + ("South" if side > 0.0 else "North")
		seat.interact_id = &"picnic_bench"
		seat.prompt_label = "Sit on bench"
		seat.seat_kind = &"bench"
		seat.position = Vector3(0.0, 0.0, 0.7 * side)
		seat.rotation.y = 0.0 if side > 0.0 else PI
		seat.eye_local = Vector3(0.0, 1.22, 0.04)
		seat.exit_local = Vector3(0.0, 0.05, 0.75)
		seat.yaw_limit_deg = 120.0
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(2.06, 0.47, 0.3)
		cs.shape = box
		cs.position = Vector3(0.0, 0.235, 0.0)
		seat.add_child(cs)
		holder.add_child(seat)
	return holder


static func _add_box_collider(parent: Node3D, size: Vector3, center_y: float, surface_id: StringName) -> void:
	var body := StaticBody3D.new()
	body.name = "PropCollider"
	body.collision_layer = AppConfig.LAYER_ENVIRONMENT_STATIC
	body.collision_mask = 0
	body.position = Vector3(0.0, center_y, 0.0)
	body.set_meta(&"surface_id", surface_id)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body)


static func instantiate_glb(path: String, scene_cache: Dictionary) -> Node3D:
	if path.is_empty():
		return null
	var packed: PackedScene = scene_cache.get(path) as PackedScene
	if packed == null and ResourceLoader.exists(path):
		packed = load(path) as PackedScene
		if packed != null:
			scene_cache[path] = packed
	if packed == null:
		return null
	return packed.instantiate() as Node3D
