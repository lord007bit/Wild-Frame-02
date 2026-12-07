class_name ReserveVegetationDistributor
extends RefCounted
## Deterministic biome-driven vegetation, boulder, and distant impostor-LOD
## scatterer backed by `Terrain3DInstancer` + `Terrain3DMeshAsset` (PLAN.md §4,
## §13 Stage 2, §17). Zero trees spawn in water, on trails, on >34 deg cliffs,
## or inside POI footprints.

const SLOT_PINE_TREE: int = 0
const SLOT_OAK_TREE: int = 1
const SLOT_SHRUB: int = 2
const SLOT_REED_GRASS: int = 3
const SLOT_BOULDER: int = 4

const FOLIAGE_WIND_SHADER_PATH: String = "res://world/vegetation/foliage_wind.gdshader"


static func populate_vegetation(
	terrain: Terrain3D,
	rng: RandomNumberGenerator,
	sample_step_m: float = 34.0
) -> Dictionary:
	_register_mesh_assets(terrain.assets)

	var xforms_by_slot: Array[Array] = [[], [], [], [], []]
	var colors_by_slot: Array[PackedColorArray] = [
		PackedColorArray(),
		PackedColorArray(),
		PackedColorArray(),
		PackedColorArray(),
		PackedColorArray(),
	]

	var half_ext: float = ReserveLayout.WORLD_HALF_EXTENT_M - 48.0
	var z: float = -half_ext
	while z <= half_ext:
		var x: float = -half_ext
		while x <= half_ext:
			var jx: float = x + rng.randf_range(-sample_step_m * 0.42, sample_step_m * 0.42)
			var jz: float = z + rng.randf_range(-sample_step_m * 0.42, sample_step_m * 0.42)
			_evaluate_scatter_candidate(terrain, rng, jx, jz, xforms_by_slot, colors_by_slot)
			x += sample_step_m
		z += sample_step_m

	var summary: Dictionary = {"total": 0, "by_slot": {}}
	for slot_id: int in range(5):
		var xf_arr: Array = xforms_by_slot[slot_id]
		summary["by_slot"][slot_id] = xf_arr.size()
		summary["total"] = int(summary["total"]) + xf_arr.size()
		if not xf_arr.is_empty():
			terrain.instancer.add_transforms(slot_id, xf_arr, colors_by_slot[slot_id], true)
	return summary


static func _evaluate_scatter_candidate(
	terrain: Terrain3D,
	rng: RandomNumberGenerator,
	wx: float,
	wz: float,
	xforms_by_slot: Array[Array],
	colors_by_slot: Array[PackedColorArray]
) -> void:
	var pos_check := Vector3(wx, 0.0, wz)
	var wy: float = float(terrain.data.get_height(pos_check))
	if is_nan(wy):
		return
	if _is_inside_poi_or_trail(wx, wz):
		return

	var normal: Vector3 = terrain.data.get_normal(pos_check)
	var slope_deg: float = rad_to_deg(acos(clampf(normal.y, -1.0, 1.0)))
	var biome: StringName = ReserveLayout.sample_biome(wx, wz)
	var roll: float = rng.randf()

	# Shoreline & marsh reedbeds (waterline -0.12m .. +1.35m)
	if wy >= ReserveLayout.WATER_LEVEL_Y - 0.12 and wy <= ReserveLayout.WATER_LEVEL_Y + 1.35:
		if slope_deg < 24.0 and roll < 0.72:
			_append_instance(
				SLOT_REED_GRASS, wx, wy, wz, rng, 0.9, 1.55,
				Color(0.86, 0.92, 0.78, 1.0), xforms_by_slot, colors_by_slot
			)
		return

	if wy < ReserveLayout.WATER_LEVEL_Y + 0.25:
		return

	# Steep cliffs (>34 deg): granite boulders only, never trees
	if slope_deg > 34.0:
		if roll < 0.34:
			_append_instance(
				SLOT_BOULDER, wx, wy - 0.25, wz, rng, 1.2, 2.8,
				Color(0.88, 0.88, 0.90, 1.0), xforms_by_slot, colors_by_slot
			)
		return

	_scatter_biome_flora(biome, roll, wx, wy, wz, rng, xforms_by_slot, colors_by_slot)


static func _scatter_biome_flora(
	biome: StringName,
	roll: float,
	wx: float,
	wy: float,
	wz: float,
	rng: RandomNumberGenerator,
	xforms_by_slot: Array[Array],
	colors_by_slot: Array[PackedColorArray]
) -> void:
	match biome:
		&"dense_forest":
			if roll < 0.52:
				_append_instance(SLOT_PINE_TREE, wx, wy, wz, rng, 2.6, 4.4, Color(0.86, 0.94, 0.86), xforms_by_slot, colors_by_slot)
			elif roll < 0.76:
				_append_instance(SLOT_OAK_TREE, wx, wy, wz, rng, 2.4, 3.8, Color(0.90, 0.95, 0.84), xforms_by_slot, colors_by_slot)
			elif roll < 0.90:
				_append_instance(SLOT_SHRUB, wx, wy, wz, rng, 1.1, 1.9, Color(0.88, 0.94, 0.84), xforms_by_slot, colors_by_slot)
		&"mixed_woodland":
			if roll < 0.32:
				_append_instance(SLOT_OAK_TREE, wx, wy, wz, rng, 2.3, 3.7, Color(0.94, 0.96, 0.86), xforms_by_slot, colors_by_slot)
			elif roll < 0.50:
				_append_instance(SLOT_PINE_TREE, wx, wy, wz, rng, 2.2, 3.6, Color(0.88, 0.95, 0.88), xforms_by_slot, colors_by_slot)
			elif roll < 0.68:
				_append_instance(SLOT_SHRUB, wx, wy, wz, rng, 1.0, 1.8, Color(0.90, 0.95, 0.85), xforms_by_slot, colors_by_slot)
		&"grassland":
			if roll < 0.06:
				_append_instance(SLOT_OAK_TREE, wx, wy, wz, rng, 2.5, 3.9, Color(0.96, 0.96, 0.84), xforms_by_slot, colors_by_slot)
			elif roll < 0.22:
				_append_instance(SLOT_SHRUB, wx, wy, wz, rng, 0.9, 1.5, Color(0.95, 0.94, 0.80), xforms_by_slot, colors_by_slot)
		&"mountain_cliff", &"remote_cliff":
			if wy < 112.0 and roll < 0.24:
				_append_instance(SLOT_PINE_TREE, wx, wy, wz, rng, 1.9, 3.1, Color(0.82, 0.90, 0.84), xforms_by_slot, colors_by_slot)
			elif roll < 0.52:
				_append_instance(SLOT_BOULDER, wx, wy - 0.2, wz, rng, 1.1, 2.9, Color(0.86, 0.87, 0.90), xforms_by_slot, colors_by_slot)
		_:
			if roll < 0.18:
				_append_instance(SLOT_OAK_TREE, wx, wy, wz, rng, 2.1, 3.4, Color(0.92, 0.95, 0.86), xforms_by_slot, colors_by_slot)
			elif roll < 0.36:
				_append_instance(SLOT_SHRUB, wx, wy, wz, rng, 1.0, 1.7, Color(0.90, 0.94, 0.84), xforms_by_slot, colors_by_slot)
			elif roll < 0.44:
				_append_instance(SLOT_BOULDER, wx, wy - 0.15, wz, rng, 0.8, 1.8, Color(0.88, 0.88, 0.88), xforms_by_slot, colors_by_slot)


static func _append_instance(
	slot_id: int,
	wx: float,
	wy: float,
	wz: float,
	rng: RandomNumberGenerator,
	min_scale: float,
	max_scale: float,
	tint: Color,
	xforms_by_slot: Array[Array],
	colors_by_slot: Array[PackedColorArray]
) -> void:
	var s: float = rng.randf_range(min_scale, max_scale)
	var yaw: float = rng.randf_range(0.0, TAU)
	var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(s, s, s))
	xforms_by_slot[slot_id].append(Transform3D(basis, Vector3(wx, wy, wz)))
	var jitter: float = rng.randf_range(0.90, 1.06)
	colors_by_slot[slot_id].append(Color(tint.r * jitter, tint.g * jitter, tint.b * jitter, 1.0))


static func _is_inside_poi_or_trail(wx: float, wz: float) -> bool:
	if ReserveLayout.get_trail_distance(wx, wz) < 5.2:
		return true
	var p := Vector2(wx, wz)
	for poi_id: StringName in PoiCatalog.ALL_IDS:
		var def: Dictionary = PoiCatalog.DEFINITIONS[poi_id]
		var center: Vector2 = def["xz"]
		if p.distance_to(center) < float(def["pad_radius_m"]) + 3.5:
			return true
	return false


static func _register_mesh_assets(assets: Terrain3DAssets) -> void:
	var wind_shader: Shader = load(FOLIAGE_WIND_SHADER_PATH) as Shader
	var specs: Array[Dictionary] = [
		{"slot": SLOT_PINE_TREE, "name": "ConiferPine", "glb": "res://world/foliage/tree_pineTallA_detailed.glb", "impostor_tint": Color(0.18, 0.30, 0.20), "impostor_size": Vector2(2.6, 5.2), "r0": 95.0, "r1": 260.0, "r2": 1150.0, "sway": 0.08, "flutter": 0.032, "height": 5.2},
		{"slot": SLOT_OAK_TREE, "name": "BroadleafOak", "glb": "res://world/foliage/tree_oak_dark.glb", "impostor_tint": Color(0.24, 0.34, 0.18), "impostor_size": Vector2(3.2, 4.6), "r0": 95.0, "r1": 260.0, "r2": 1150.0, "sway": 0.10, "flutter": 0.048, "height": 4.6},
		{"slot": SLOT_SHRUB, "name": "WoodlandShrub", "glb": "res://world/foliage/plant_bushLarge.glb", "impostor_tint": Color(0.25, 0.36, 0.20), "impostor_size": Vector2(1.4, 1.1), "r0": 55.0, "r1": 140.0, "r2": 360.0, "sway": 0.22, "flutter": 0.055, "height": 1.2},
		{"slot": SLOT_REED_GRASS, "name": "WetlandReeds", "glb": "res://world/foliage/grass_large.glb", "impostor_tint": Color(0.36, 0.42, 0.24), "impostor_size": Vector2(1.0, 1.1), "r0": 48.0, "r1": 120.0, "r2": 280.0, "sway": 0.34, "flutter": 0.068, "height": 1.1},
		{"slot": SLOT_BOULDER, "name": "GraniteBoulder", "glb": "res://world/foliage/rock_tallA.glb", "impostor_tint": Color(0.42, 0.43, 0.45), "impostor_size": Vector2(1.8, 1.6), "r0": 85.0, "r1": 240.0, "r2": 900.0, "sway": 0.0, "flutter": 0.0, "height": 1.6},
	]
	for spec: Dictionary in specs:
		var ma := Terrain3DMeshAsset.new()
		var slot: int = int(spec["slot"])
		var sway_flex: float = float(spec["sway"])
		ma.name = str(spec["name"])
		ma.scene_file = _build_lod_packed_scene(
			str(spec["glb"]),
			spec["impostor_size"] as Vector2,
			spec["impostor_tint"] as Color,
			wind_shader if sway_flex > 0.0 else null,
			sway_flex,
			float(spec["flutter"]),
			float(spec["height"])
		)
		ma.lod0_range = float(spec["r0"])
		ma.lod1_range = float(spec["r1"])
		ma.lod2_range = float(spec["r2"])
		ma.last_lod = 2
		ma.last_shadow_lod = 1
		ma.fade_margin = 24.0
		assets.set_mesh_asset(slot, ma)


static func _build_lod_packed_scene(
	glb_path: String,
	impostor_size: Vector2,
	impostor_color: Color,
	wind_shader: Shader,
	sway_flex: float,
	flutter_amp: float,
	canopy_h: float
) -> PackedScene:
	var root := Node3D.new()
	root.name = "FoliageLODRoot"

	var base_mesh: Mesh = _extract_first_mesh(glb_path)
	if wind_shader != null and base_mesh is ArrayMesh:
		base_mesh = _apply_wind_shader_to_mesh(base_mesh as ArrayMesh, wind_shader, sway_flex, flutter_amp, canopy_h)
	var lod0 := MeshInstance3D.new()
	lod0.name = "MeshLOD0"
	lod0.mesh = base_mesh
	root.add_child(lod0)
	lod0.owner = root

	var lod1 := MeshInstance3D.new()
	lod1.name = "MeshLOD1"
	lod1.mesh = base_mesh
	root.add_child(lod1)
	lod1.owner = root

	var lod2 := MeshInstance3D.new()
	lod2.name = "MeshLOD2"
	lod2.mesh = _build_crossed_impostor_mesh(impostor_size, impostor_color, wind_shader, sway_flex * 0.65, canopy_h)
	root.add_child(lod2)
	lod2.owner = root

	var packed := PackedScene.new()
	packed.pack(root)
	root.free()
	return packed


static func _apply_wind_shader_to_mesh(
	src_mesh: ArrayMesh,
	wind_shader: Shader,
	sway_flex: float,
	flutter_amp: float,
	canopy_h: float
) -> ArrayMesh:
	var dup_mesh: ArrayMesh = src_mesh.duplicate() as ArrayMesh
	for surf_idx: int in range(dup_mesh.get_surface_count()):
		var orig_mat: Material = dup_mesh.surface_get_material(surf_idx)
		var smat := ShaderMaterial.new()
		smat.shader = wind_shader
		smat.set_shader_parameter("sway_flexibility", sway_flex)
		smat.set_shader_parameter("flutter_amp", flutter_amp)
		smat.set_shader_parameter("canopy_height_m", canopy_h)
		if orig_mat is BaseMaterial3D:
			var bmat: BaseMaterial3D = orig_mat as BaseMaterial3D
			smat.set_shader_parameter("albedo_tint", bmat.albedo_color)
			smat.set_shader_parameter("base_roughness", bmat.roughness)
			if bmat.albedo_texture != null:
				smat.set_shader_parameter("albedo_tex", bmat.albedo_texture)
				smat.set_shader_parameter("use_albedo_tex", true)
			if bmat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
				smat.set_shader_parameter("alpha_scissor", bmat.alpha_scissor_threshold)
		dup_mesh.surface_set_material(surf_idx, smat)
	return dup_mesh


static func _extract_first_mesh(glb_path: String) -> Mesh:
	var res: Resource = load(glb_path)
	if res is PackedScene:
		var inst: Node = (res as PackedScene).instantiate()
		var found: Mesh = _find_mesh_recursive(inst)
		inst.free()
		if found != null:
			return found
	var fallback := CylinderMesh.new()
	fallback.top_radius = 0.2
	fallback.bottom_radius = 0.8
	fallback.height = 3.2
	return fallback


static func _find_mesh_recursive(node: Node) -> Mesh:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		return (node as MeshInstance3D).mesh
	for child: Node in node.get_children():
		var m: Mesh = _find_mesh_recursive(child)
		if m != null:
			return m
	return null


static func _build_crossed_impostor_mesh(
	size: Vector2,
	tint: Color,
	wind_shader: Shader = null,
	sway_flex: float = 0.0,
	canopy_h: float = 3.0
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw: float = size.x * 0.5
	var h: float = size.y
	for plane_idx: int in range(2):
		var a := Vector3(-hw, 0.0, 0.0) if plane_idx == 0 else Vector3(0.0, 0.0, -hw)
		var b := Vector3(hw, 0.0, 0.0) if plane_idx == 0 else Vector3(0.0, 0.0, hw)
		var c := Vector3(hw, h, 0.0) if plane_idx == 0 else Vector3(0.0, h, hw)
		var d := Vector3(-hw, h, 0.0) if plane_idx == 0 else Vector3(0.0, h, -hw)
		var n := Vector3(0.0, 0.4, 0.9165) if plane_idx == 0 else Vector3(0.9165, 0.4, 0.0)
		st.set_normal(n)
		st.add_vertex(a)
		st.add_vertex(b)
		st.add_vertex(c)
		st.add_vertex(a)
		st.add_vertex(c)
		st.add_vertex(d)
	var mesh: ArrayMesh = st.commit()
	if wind_shader != null and sway_flex > 0.0:
		var smat := ShaderMaterial.new()
		smat.shader = wind_shader
		smat.set_shader_parameter("albedo_tint", tint)
		smat.set_shader_parameter("sway_flexibility", sway_flex)
		smat.set_shader_parameter("flutter_amp", 0.015)
		smat.set_shader_parameter("canopy_height_m", canopy_h)
		mesh.surface_set_material(0, smat)
		return mesh
	var mat := StandardMaterial3D.new()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = tint
	mat.roughness = 0.88
	mesh.surface_set_material(0, mat)
	return mesh
