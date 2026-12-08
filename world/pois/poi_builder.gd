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
				# Normalize centimeter-authored Sketchfab cabin (~640 units) to ~6.8 m width
				var bounds: AABB = _compute_visual_aabb(inst)
				if bounds.size.x > 40.0:
					var s: float = 6.8 / maxf(bounds.size.x, 1.0)
					inst.scale = Vector3(s, s, s)
					inst.position.y = -bounds.position.y * s
			elif model_key == &"timber_boardwalk":
				inst.position = Vector3(-1.1, -0.35, -11.0)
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
	if model_key == &"timber_boardwalk":
		_add_static_box(
			root, "BoardwalkDeckCollider", Vector3(0.0, 0.92, 0.0),
			Vector3(3.2, 0.30, 22.8), SurfaceCatalog.SURFACE_WOOD
		)
	elif model_key == &"lakeshore_blind":
		_add_static_box(
			root, "BlindDeckCollider", Vector3(0.0, 1.32, 0.0),
			Vector3(4.2, 0.25, 4.6), SurfaceCatalog.SURFACE_WOOD
		)
		var spur: Node3D = _instantiate_glb(str(MODEL_PATHS[&"timber_boardwalk"]), scene_cache)
		if spur != null:
			spur.name = "ApproachBoardwalk"
			spur.position = Vector3(-1.0, -0.3, -24.0)
			root.add_child(spur)
	elif model_key == &"observation_tower":
		_add_static_box(
			root, "TowerBasePad", Vector3(0.0, 0.2, 0.0),
			Vector3(5.6, 0.4, 5.6), SurfaceCatalog.SURFACE_WOOD
		)
	elif model_key == &"ranger_camp_cabin" or model_key == &"ranger_station_cabin":
		_add_static_box(
			root, "CabinBodyCollider", Vector3(0.0, 2.2, 0.0),
			Vector3(7.4, 4.4, 6.2), SurfaceCatalog.SURFACE_WOOD
		)
		_add_static_box(
			root, "CabinPorchDeck", Vector3(0.0, 0.28, 4.2),
			Vector3(7.4, 0.56, 2.6), SurfaceCatalog.SURFACE_WOOD
		)
		if poi_id == &"ranger_camp":
			var pack_inst: Node3D = _instantiate_glb(str(MODEL_PATHS[&"photographer_backpack"]), scene_cache)
			if pack_inst != null:
				pack_inst.name = "PhotographerBackpackProp"
				pack_inst.position = Vector3(2.2, 0.56, 4.1)
				root.add_child(pack_inst)

	var prop := InteractableProp.new()
	prop.name = "FieldStationPost"
	prop.interact_id = poi_id
	prop.interact_kind = &"inspect_poi"
	prop.prompt_label = "Inspect " + str(def.get("display_name", "Landmark"))
	prop.position = Vector3(3.6, 0.0, 4.4)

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
