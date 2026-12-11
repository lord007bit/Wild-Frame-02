class_name PoiBuilder
extends RefCounted
## Instantiates hand-authored landmark POIs (`PoiCatalog`) on the reserve terrain
## with grounded footings, surface-tagged collision (`wood` boardwalks/decks,
## `rock` crags), and `InteractableProp` field stations (PLAN.md §13 Stage 2, §22).
## Stage 7: field stations use the photoreal trailhead signpost, non-building POIs get
## a stacked wayfinding cairn, and `PoiDressingBuilder` adds fences, picnic tables,
## the ford footbridge, the oak grove and interactive spotting telescopes.

const MODEL_PATHS: Dictionary = {
	&"ranger_camp_cabin": "res://world/landmarks/ranger_camp_cabin.glb",
	&"ranger_station_cabin": "res://world/landmarks/ranger_station_cabin.glb",
	&"observation_tower": "res://world/landmarks/observation_tower.glb",
	&"lakeshore_blind": "res://world/landmarks/lakeshore_blind.glb",
	&"timber_boardwalk": "res://world/landmarks/timber_boardwalk.glb",
	&"nordic_cliff": "res://world/foliage/nordic_cliff.glb",
	&"photographer_backpack": "res://world/landmarks/photographer_backpack.glb",
}


static func build_poi_node(
	poi_id: StringName,
	def: Dictionary,
	ground_y: float,
	scene_cache: Dictionary
) -> Node3D:
	var root := Node3D.new()
	root.name = "POI_" + String(poi_id)
	var xz: Vector2 = def["xz"]
	root.position = Vector3(xz.x, ground_y, xz.y)
	root.rotation.y = deg_to_rad(float(def.get("yaw_deg", 0.0)))
	root.set_meta(&"poi_id", poi_id)

	var model_key: StringName = def.get("model_key", &"")
	_attach_primary_landmark(root, model_key, scene_cache)
	_attach_poi_colliders_and_interactable(root, poi_id, def, model_key, scene_cache)
	PoiDressingBuilder.attach_dressing(root, poi_id, scene_cache)
	return root


static func _attach_primary_landmark(
	root: Node3D,
	model_key: StringName,
	scene_cache: Dictionary
) -> void:
	if MODEL_PATHS.has(model_key):
		var path: String = str(MODEL_PATHS[model_key])
		var inst: Node3D = _instantiate_glb(path, scene_cache)
		if inst != null:
			inst.name = "LandmarkVisual"
			if model_key == &"ranger_station_cabin":
				_normalize_station_cabin(inst)
			# The boardwalk GLB is already centred on its deck; no offset (#8).
			root.add_child(inst)
			return

	# Natural sanctuary / ford wayfinding cairn for non-building POIs
	var cairn_glb: Node3D = PoiDressingBuilder.build_wayfinding_cairn(scene_cache)
	if cairn_glb != null:
		cairn_glb.name = "SanctuaryCairn"
		cairn_glb.scale = Vector3(1.25, 1.25, 1.25)
		root.add_child(cairn_glb)
		return
	var cairn := MeshInstance3D.new()
	cairn.name = "SanctuaryCairn"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.35
	cyl.bottom_radius = 0.65
	cyl.height = 1.35
	cairn.mesh = cyl
	cairn.position = Vector3(0.0, 0.67, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.42, 0.44, 0.41)
	mat.roughness = 0.92
	cairn.material_override = mat
	root.add_child(cairn)


static func _attach_poi_colliders_and_interactable(
	root: Node3D,
	poi_id: StringName,
	def: Dictionary,
	model_key: StringName,
	scene_cache: Dictionary
) -> void:
	var visual: Node3D = root.get_node_or_null("LandmarkVisual") as Node3D
	if model_key == &"timber_boardwalk":
		StructureColliders.build_boardwalk(root)
		StructureColliders.build_boardwalk_end_rail(root)
	elif model_key == &"lakeshore_blind":
		StructureColliders.build_lakeshore_blind(root, visual)
		var spur: Node3D = _instantiate_glb(str(MODEL_PATHS[&"timber_boardwalk"]), scene_cache)
		if spur != null:
			spur.name = "ApproachBoardwalk"
			spur.position = StructureColliders.SPUR_POSITION
			spur.rotation.y = StructureColliders.SPUR_YAW_RAD
			root.add_child(spur)
			StructureColliders.build_boardwalk(spur)
	elif model_key == &"observation_tower":
		StructureColliders.build_observation_tower(root)
	elif model_key == &"ranger_camp_cabin":
		StructureColliders.build_camp_cabin(root, visual)
		if poi_id == &"ranger_camp":
			_add_backpack_pickup(root, scene_cache)
	elif model_key == &"ranger_station_cabin":
		_add_station_cabin_colliders(root, visual)

	var prop := InteractableProp.new()
	prop.name = "FieldStationPost"
	prop.interact_id = poi_id
	prop.interact_kind = &"inspect_poi"
	prop.prompt_label = "Inspect " + str(def.get("display_name", "Landmark"))
	prop.inspect_text = str(FIELD_STATION_NOTES.get(poi_id, def.get("display_name", "Landmark")))
	prop.position = FIELD_STATION_OFFSETS.get(model_key, Vector3(3.6, 0.0, 4.4)) as Vector3

	var post_col := CollisionShape3D.new()
	var box_s := BoxShape3D.new()
	box_s.size = Vector3(1.2, 1.7, 0.6)
	post_col.shape = box_s
	post_col.position = Vector3(0.0, 0.86, 0.0)
	prop.add_child(post_col)
	root.add_child(prop)

	var sign_glb: Node3D = PoiDressingBuilder.build_station_signpost(scene_cache)
	if sign_glb != null:
		sign_glb.name = "TrailheadSignpost"
		prop.add_child(sign_glb)
		return

	var post_mesh := MeshInstance3D.new()
	post_mesh.position = Vector3(0.0, 0.68, 0.0)
	var sign_box := BoxMesh.new()
	sign_box.size = Vector3(0.55, 1.35, 0.16)
	post_mesh.mesh = sign_box
	var sign_mat := StandardMaterial3D.new()
	sign_mat.albedo_color = Color(0.32, 0.24, 0.16)
	sign_mat.roughness = 0.85
	post_mesh.material_override = sign_mat
	prop.add_child(post_mesh)


## Field-station signposts sit clear of each structure's stairs and porches.
const FIELD_STATION_OFFSETS: Dictionary = {
	&"ranger_camp_cabin": Vector3(4.6, 0.0, 6.4),
	&"observation_tower": Vector3(-1.2, 0.0, 5.6),
	&"lakeshore_blind": Vector3(-3.4, 0.0, 3.6),
	&"timber_boardwalk": Vector3(-4.2, 0.0, -12.8),
}

const FIELD_STATION_NOTES: Dictionary = {
	&"ranger_camp": "Central Ranger Camp. Base for the reserve: the cabin is open, the porch chairs face the clearing. Grab the field pack from the porch table.",
	&"tower_nw": "Alpine Ridge Watchtower. Climb to the deck: the spotting telescope reaches the far ridges.",
	&"tower_se": "South Overlook Watchtower. Deck telescope covers the southern meadows and the river bends.",
	&"ranger_station_n": "North Pine Ranger Outpost. Quiet pine country; listen for woodpeckers at dawn.",
	&"lakeshore_blind": "Mirror Lake Photography Blind. Sit at a viewing port: wildlife cannot see you inside.",
	&"marsh_boardwalk": "Southwest Reedbed Boardwalk. Walk the planks over the reeds; frogs and waders at dusk.",
	&"river_ford": "East Valley Gravel Ford. Animals cross here; check the gravel bars for tracks.",
	&"hidden_glade": "Secluded Old-Growth Glade. Ancient oaks; deer bed down in the shade at midday.",
	&"eagle_aerie_cliff": "Eagle Aerie Granite Crag. Scan the cliff with the telescope for nesting raptors.",
}


static func _add_backpack_pickup(root: Node3D, scene_cache: Dictionary) -> void:
	var pickup := PickupProp.new()
	pickup.name = "PhotographerBackpack"
	pickup.interact_id = &"photographer_backpack"
	pickup.interact_kind = &"pickup"
	pickup.item_id = &"photographer_backpack"
	pickup.display_name = "Photographer's field pack"
	pickup.prompt_label = "Pick up field pack"
	pickup.pickup_message = "Field pack collected · flashlight on R"
	pickup.blocks_movement = false
	# On the porch table between the two chairs (table top y 1.12).
	pickup.position = Vector3(-2.94, 1.12, 2.09)
	pickup.rotation.y = deg_to_rad(-20.0)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.5, 0.6, 0.4)
	cs.shape = box
	cs.position = Vector3(0.0, 0.3, 0.0)
	pickup.add_child(cs)
	var pack_inst: Node3D = _instantiate_glb(str(MODEL_PATHS[&"photographer_backpack"]), scene_cache)
	if pack_inst != null:
		pack_inst.name = "PhotographerBackpackProp"
		pickup.add_child(pack_inst)
	root.add_child(pickup)


## The North Pine cabin is centimetre-authored with an off-centre pivot: scale it to a
## ~6.8 m width and re-centre x/z on the POI so the collider matches (X5).
static func _normalize_station_cabin(inst: Node3D) -> void:
	var bounds: AABB = _compute_visual_aabb(inst)
	var s: float = 1.0
	if bounds.size.x > 40.0:
		s = 6.8 / maxf(bounds.size.x, 1.0)
	inst.scale = Vector3(s, s, s)
	var c: Vector3 = bounds.get_center()
	inst.position = Vector3(-c.x * s, -bounds.position.y * s, -c.z * s)
	inst.set_meta(&"normalized_size", bounds.size * s)


static func _add_station_cabin_colliders(root: Node3D, visual: Node3D) -> void:
	var size: Vector3 = Vector3(7.4, 4.4, 6.2)
	if visual != null and visual.has_meta(&"normalized_size"):
		size = visual.get_meta(&"normalized_size") as Vector3
	var body_h: float = clampf(size.y * 0.62, 2.6, 5.0)
	_add_static_box(
		root, "CabinBodyCollider", Vector3(0.0, body_h * 0.5, 0.0),
		Vector3(size.x * 0.96, body_h, size.z * 0.9), SurfaceCatalog.SURFACE_WOOD
	)


static func _add_static_box(
	parent: Node3D,
	col_name: String,
	local_pos: Vector3,
	size: Vector3,
	surface_id: StringName
) -> void:
	var body := StaticBody3D.new()
	body.name = col_name
	body.collision_layer = AppConfig.LAYER_ENVIRONMENT_STATIC
	body.collision_mask = 0
	body.position = local_pos
	body.set_meta(&"surface_id", surface_id)

	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body)


static func _instantiate_glb(path: String, scene_cache: Dictionary) -> Node3D:
	var packed: PackedScene = scene_cache.get(path) as PackedScene
	if packed == null and ResourceLoader.exists(path):
		packed = load(path) as PackedScene
		if packed != null:
			scene_cache[path] = packed
	if packed == null:
		return null
	return packed.instantiate() as Node3D


static func _compute_visual_aabb(node: Node) -> AABB:
	var result := AABB()
	var has_any: bool = false
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D and (cur as MeshInstance3D).mesh != null:
			var b: AABB = (cur as MeshInstance3D).mesh.get_aabb()
			result = b if not has_any else result.merge(b)
			has_any = true
		for ch: Node in cur.get_children():
			stack.append(ch)
	return result
