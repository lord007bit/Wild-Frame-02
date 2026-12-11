class_name ReserveVegetationDistributor
extends RefCounted
## Deterministic biome-driven vegetation, boulder, and distant impostor-LOD
## scatterer backed by `Terrain3DInstancer` + `Terrain3DMeshAsset` (PLAN.md §4,
## §13 Stage 2, §17). Zero trees spawn in water, on trails, on >34 deg cliffs,
## or inside POI footprints. Stage 7 replaces every Kenney placeholder with
## real-scale photoreal flora (Baltic pine, black alder, goat willow, European
## spindle) plus Megascans reeds/ferns/grass clumps/mossy rocks and Poly Haven
## Namaqualand boulders, with a secondary understory pass per candidate.

const SLOT_PINE_TREE: int = 0
const SLOT_BROADLEAF_TREE: int = 1
const SLOT_SHRUB: int = 2
const SLOT_REED_GRASS: int = 3
const SLOT_BOULDER: int = 4
const SLOT_WILLOW_TREE: int = 5
const SLOT_FERN: int = 6
const SLOT_MOSSY_ROCKS: int = 7
const SLOT_GRASS_CLUMP: int = 8
const SLOT_SILVER_BIRCH: int = 9
const SLOT_SCOTS_PINE: int = 10
const SLOT_NORWAY_SPRUCE: int = 11
const SLOT_EUROPEAN_BEECH: int = 12
const SLOT_ENGLISH_OAK: int = 13
const SLOT_COUNT: int = 14
## Stage 9 tree GLBs ship their own LOD0..LOD2 meshes plus a textured LOD3 impostor.
const AUTHORED_LOD_COUNT: int = 4

const FOLIAGE_WIND_SHADER_PATH: String = "res://world/vegetation/foliage_wind.gdshader"


static func populate_vegetation(
	terrain: Terrain3D,
	rng: RandomNumberGenerator,
	sample_step_m: float = 34.0
) -> Dictionary:
	_register_mesh_assets(terrain.assets)

	var xforms_by_slot: Array[Array] = []
	var colors_by_slot: Array[PackedColorArray] = []
	for _i: int in range(SLOT_COUNT):
		xforms_by_slot.append([])
		colors_by_slot.append(PackedColorArray())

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
	for slot_id: int in range(SLOT_COUNT):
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
		if slope_deg < 24.0 and roll < 0.66:
			_append_instance(
				SLOT_REED_GRASS, wx, wy, wz, rng, 1.5, 2.6,
				Color(0.86, 0.92, 0.78, 1.0), xforms_by_slot, colors_by_slot
			)
		elif slope_deg < 18.0 and roll > 0.90 and wy > ReserveLayout.WATER_LEVEL_Y + 0.35:
			_append_instance(
				SLOT_WILLOW_TREE, wx, wy, wz, rng, 0.8, 1.15,
				Color(0.92, 0.96, 0.88, 1.0), xforms_by_slot, colors_by_slot
			)
		return

	if wy < ReserveLayout.WATER_LEVEL_Y + 0.25:
		return

	# Steep cliffs (>34 deg): granite boulders only, never trees
	if slope_deg > 34.0:
		if roll < 0.34:
			_append_instance(
				SLOT_BOULDER, wx, wy - 0.25, wz, rng, 1.1, 2.6,
				Color(0.80, 0.84, 0.88, 1.0), xforms_by_slot, colors_by_slot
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
	# Each row: [cumulative roll threshold, slot, min scale, max scale, y offset]
	var table: Array = _biome_scatter_table(biome, wy)
	for row_v: Variant in table:
		var row: Array = row_v as Array
		if roll < float(row[0]):
			_append_instance(
				int(row[1]), wx, wy + float(row[4]), wz, rng, float(row[2]), float(row[3]),
				_slot_tint(int(row[1])), xforms_by_slot, colors_by_slot
			)
			break
	_scatter_understory(biome, wx, wy, wz, rng, xforms_by_slot, colors_by_slot)


static func _biome_scatter_table(biome: StringName, wy: float) -> Array:
	match biome:
		&"dense_forest":
			return [[0.24, SLOT_NORWAY_SPRUCE, 0.50, 0.85, 0.0], [0.40, SLOT_SCOTS_PINE, 0.55, 0.85, 0.0], [0.48, SLOT_PINE_TREE, 0.85, 1.20, 0.0], [0.57, SLOT_SILVER_BIRCH, 0.60, 0.95, 0.0], [0.62, SLOT_BROADLEAF_TREE, 0.85, 1.15, 0.0], [0.77, SLOT_SHRUB, 0.75, 1.20, 0.0], [0.84, SLOT_MOSSY_ROCKS, 0.7, 1.3, -0.04]]
		&"mixed_woodland":
			return [[0.11, SLOT_EUROPEAN_BEECH, 0.55, 0.85, 0.0], [0.21, SLOT_ENGLISH_OAK, 0.60, 0.90, 0.0], [0.31, SLOT_SILVER_BIRCH, 0.60, 0.95, 0.0], [0.38, SLOT_SCOTS_PINE, 0.55, 0.85, 0.0], [0.43, SLOT_NORWAY_SPRUCE, 0.50, 0.80, 0.0], [0.48, SLOT_BROADLEAF_TREE, 0.80, 1.15, 0.0], [0.62, SLOT_SHRUB, 0.70, 1.15, 0.0], [0.68, SLOT_MOSSY_ROCKS, 0.6, 1.2, -0.04]]
		&"grassland":
			return [[0.03, SLOT_ENGLISH_OAK, 0.65, 0.95, 0.0], [0.05, SLOT_SILVER_BIRCH, 0.60, 0.90, 0.0], [0.16, SLOT_SHRUB, 0.65, 1.05, 0.0], [0.48, SLOT_GRASS_CLUMP, 1.4, 2.4, 0.0]]
		&"rolling_hills":
			return [[0.04, SLOT_ENGLISH_OAK, 0.60, 0.90, 0.0], [0.06, SLOT_EUROPEAN_BEECH, 0.55, 0.80, 0.0], [0.08, SLOT_SILVER_BIRCH, 0.60, 0.90, 0.0], [0.20, SLOT_SHRUB, 0.65, 1.05, 0.0], [0.42, SLOT_GRASS_CLUMP, 1.3, 2.2, 0.0], [0.48, SLOT_BOULDER, 0.7, 1.6, -0.15]]
		&"river_valley", &"marsh_reedbeds", &"wetland_lake":
			return [[0.16, SLOT_WILLOW_TREE, 0.80, 1.15, 0.0], [0.23, SLOT_BROADLEAF_TREE, 0.80, 1.10, 0.0], [0.28, SLOT_SILVER_BIRCH, 0.55, 0.85, 0.0], [0.42, SLOT_SHRUB, 0.70, 1.10, 0.0], [0.62, SLOT_GRASS_CLUMP, 1.3, 2.2, 0.0]]
		&"mountain_cliff", &"remote_cliff":
			if wy < 112.0:
				return [[0.13, SLOT_SCOTS_PINE, 0.45, 0.70, 0.0], [0.19, SLOT_NORWAY_SPRUCE, 0.42, 0.65, 0.0], [0.24, SLOT_PINE_TREE, 0.65, 0.95, 0.0], [0.52, SLOT_BOULDER, 1.0, 2.6, -0.2]]
			return [[0.48, SLOT_BOULDER, 1.0, 2.6, -0.2]]
		_:
			return [[0.08, SLOT_SILVER_BIRCH, 0.60, 0.90, 0.0], [0.14, SLOT_ENGLISH_OAK, 0.60, 0.90, 0.0], [0.18, SLOT_BROADLEAF_TREE, 0.80, 1.10, 0.0], [0.36, SLOT_SHRUB, 0.70, 1.10, 0.0], [0.44, SLOT_BOULDER, 0.6, 1.4, -0.15]]


static func _scatter_understory(
	biome: StringName,
	wx: float,
	wy: float,
	wz: float,
	rng: RandomNumberGenerator,
	xforms_by_slot: Array[Array],
	colors_by_slot: Array[PackedColorArray]
) -> void:
	# Secondary ground layer offset from the canopy candidate: ferns under forest,
	# grass clumps on open ground. Height re-used (offset <= 6 m keeps it grounded).
	var u_roll: float = rng.randf()
	var ox: float = wx + rng.randf_range(-6.0, 6.0)
	var oz: float = wz + rng.randf_range(-6.0, 6.0)
	if biome == &"dense_forest" or biome == &"mixed_woodland":
		if u_roll < 0.42:
			_append_instance(SLOT_FERN, ox, wy - 0.03, oz, rng, 0.8, 1.45, _slot_tint(SLOT_FERN), xforms_by_slot, colors_by_slot)
	elif biome == &"grassland" or biome == &"rolling_hills" or biome == &"river_valley":
		if u_roll < 0.36:
			_append_instance(SLOT_GRASS_CLUMP, ox, wy - 0.02, oz, rng, 1.2, 2.2, _slot_tint(SLOT_GRASS_CLUMP), xforms_by_slot, colors_by_slot)


static func _slot_tint(slot_id: int) -> Color:
	match slot_id:
		SLOT_PINE_TREE:
			return Color(0.94, 0.97, 0.94)
		SLOT_SILVER_BIRCH, SLOT_SCOTS_PINE, SLOT_NORWAY_SPRUCE, SLOT_EUROPEAN_BEECH, SLOT_ENGLISH_OAK:
			return Color(1.0, 1.0, 1.0)
		SLOT_BROADLEAF_TREE, SLOT_WILLOW_TREE:
			return Color(0.95, 0.97, 0.92)
		SLOT_BOULDER:
			return Color(0.80, 0.84, 0.88)
		SLOT_MOSSY_ROCKS:
			return Color(0.95, 0.97, 0.93)
		_:
			return Color(0.93, 0.96, 0.90)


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


## Photoreal Stage 7 vegetation slot table. Sizes/heights are in unit (mesh-local) metres;
## the scatter pass applies per-instance scale on top.
static func get_mesh_slot_specs() -> Array[Dictionary]:
	return [
		{"slot": SLOT_PINE_TREE, "name": "BalticPine", "glb": "res://world/foliage/tree_baltic_pine_01.glb", "impostor_tint": Color(0.16, 0.24, 0.15), "impostor_size": Vector2(10.0, 16.6), "r0": 110.0, "r1": 300.0, "r2": 650.0, "sway": 0.14, "flutter": 0.022, "height": 16.6},
		{"slot": SLOT_BROADLEAF_TREE, "name": "BlackAlder", "glb": "res://world/foliage/tree_black_alder_01.glb", "impostor_tint": Color(0.20, 0.30, 0.15), "impostor_size": Vector2(10.5, 12.8), "r0": 110.0, "r1": 300.0, "r2": 650.0, "sway": 0.16, "flutter": 0.040, "height": 12.8},
		{"slot": SLOT_SHRUB, "name": "EuropeanSpindle", "glb": "res://world/foliage/shrub_european_spindle_01.glb", "impostor_tint": Color(0.24, 0.33, 0.18), "impostor_size": Vector2(3.2, 3.0), "r0": 60.0, "r1": 150.0, "r2": 240.0, "sway": 0.24, "flutter": 0.050, "height": 2.96},
		{"slot": SLOT_REED_GRASS, "name": "MegascansReeds", "glb": "res://world/foliage/reed_grass_megascans.glb", "impostor_tint": Color(0.40, 0.42, 0.26), "impostor_size": Vector2(0.4, 0.83), "r0": 48.0, "r1": 90.0, "r2": 140.0, "sway": 0.40, "flutter": 0.060, "height": 0.83},
		{"slot": SLOT_BOULDER, "name": "NamaqualandBoulder", "glb": "res://world/foliage/boulder_namaqualand_a.glb", "impostor_tint": Color(0.46, 0.40, 0.36), "impostor_size": Vector2(1.7, 0.9), "r0": 90.0, "r1": 240.0, "r2": 600.0, "sway": 0.0, "flutter": 0.0, "height": 0.91},
		{"slot": SLOT_WILLOW_TREE, "name": "GoatWillow", "glb": "res://world/foliage/tree_goat_willow_01.glb", "impostor_tint": Color(0.24, 0.32, 0.18), "impostor_size": Vector2(9.5, 9.7), "r0": 110.0, "r1": 300.0, "r2": 620.0, "sway": 0.18, "flutter": 0.046, "height": 9.66},
		{"slot": SLOT_FERN, "name": "MegascansFern", "glb": "res://world/foliage/fern_common_megascans.glb", "impostor_tint": Color(0.22, 0.32, 0.16), "impostor_size": Vector2(1.3, 0.67), "r0": 40.0, "r1": 80.0, "r2": 120.0, "sway": 0.30, "flutter": 0.050, "height": 0.67},
		{"slot": SLOT_MOSSY_ROCKS, "name": "MegascansMossyRocks", "glb": "res://world/foliage/rock_mossy_cluster_megascans.glb", "impostor_tint": Color(0.30, 0.32, 0.24), "impostor_size": Vector2(2.4, 0.28), "r0": 60.0, "r1": 120.0, "r2": 170.0, "sway": 0.0, "flutter": 0.0, "height": 0.28},
		{"slot": SLOT_GRASS_CLUMP, "name": "MegascansGrassClumps", "glb": "res://world/foliage/grass_clumps_megascans.glb", "impostor_tint": Color(0.38, 0.44, 0.24), "impostor_size": Vector2(0.6, 0.21), "r0": 36.0, "r1": 70.0, "r2": 100.0, "sway": 0.36, "flutter": 0.060, "height": 0.21},
		{"slot": SLOT_SILVER_BIRCH, "name": "SilverBirch", "glb": "res://world/foliage/trees/tree_silver_birch.glb", "authored_lods": true, "r0": 55.0, "r1": 130.0, "r2": 300.0, "r3": 1250.0, "sway": 0.20, "flutter": 0.050, "height": 18.4},
		{"slot": SLOT_SCOTS_PINE, "name": "ScotsPine", "glb": "res://world/foliage/trees/tree_scots_pine.glb", "authored_lods": true, "r0": 55.0, "r1": 130.0, "r2": 300.0, "r3": 1250.0, "sway": 0.12, "flutter": 0.020, "height": 24.5},
		{"slot": SLOT_NORWAY_SPRUCE, "name": "NorwaySpruce", "glb": "res://world/foliage/trees/tree_norway_spruce.glb", "authored_lods": true, "r0": 55.0, "r1": 130.0, "r2": 300.0, "r3": 1250.0, "sway": 0.10, "flutter": 0.018, "height": 27.0},
		{"slot": SLOT_EUROPEAN_BEECH, "name": "EuropeanBeech", "glb": "res://world/foliage/trees/tree_european_beech.glb", "authored_lods": true, "r0": 55.0, "r1": 130.0, "r2": 300.0, "r3": 1250.0, "sway": 0.14, "flutter": 0.040, "height": 23.2},
		{"slot": SLOT_ENGLISH_OAK, "name": "EnglishOak", "glb": "res://world/foliage/trees/tree_english_oak.glb", "authored_lods": true, "r0": 55.0, "r1": 130.0, "r2": 300.0, "r3": 1250.0, "sway": 0.12, "flutter": 0.036, "height": 21.4},
	]


static func _register_mesh_assets(assets: Terrain3DAssets) -> void:
	var wind_shader: Shader = load(FOLIAGE_WIND_SHADER_PATH) as Shader
	var specs: Array[Dictionary] = get_mesh_slot_specs()
	# Terrain3DAssets appends when an id is past the end, so ids must be set in order.
	specs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["slot"]) < int(b["slot"]))
	for spec: Dictionary in specs:
		var ma := Terrain3DMeshAsset.new()
		var slot: int = int(spec["slot"])
		var sway_flex: float = float(spec["sway"])
		ma.name = str(spec["name"])
		if bool(spec.get("authored_lods", false)):
			ma.scene_file = _build_authored_lod_scene(
				str(spec["glb"]), wind_shader, sway_flex, float(spec["flutter"]), float(spec["height"])
			)
			ma.lod0_range = float(spec["r0"])
			ma.lod1_range = float(spec["r1"])
			ma.lod2_range = float(spec["r2"])
			ma.lod3_range = float(spec["r3"])
			ma.last_lod = AUTHORED_LOD_COUNT - 1
			ma.last_shadow_lod = 2
			# Wider cross-fade band so LOD swaps dissolve instead of popping (#20).
			ma.fade_margin = 40.0
			assets.set_mesh_asset(slot, ma)
			continue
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
		ma.fade_margin = 32.0 if float(spec["height"]) > 6.0 else 12.0
		assets.set_mesh_asset(slot, ma)


static func _build_lod_packed_scene(
	glb_path: String,
	_impostor_size: Vector2,
	_impostor_color: Color,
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

	# Legacy slots have no impostor atlas: LOD2 keeps the textured mesh (Godot's import
	# mesh-LODs thin it with distance) and the slot culls earlier, instead of drawing two
	# untextured crossed quads that read as green `+` shapes (#21, X16).
	var lod2 := MeshInstance3D.new()
	lod2.name = "MeshLOD2"
	lod2.mesh = base_mesh
	lod2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(lod2)
	lod2.owner = root

	var packed := PackedScene.new()
	packed.pack(root)
	root.free()
	return packed


## Builds a Terrain3D LOD scene from a GLB whose MeshInstance3D nodes end in
## `_LOD0` .. `_LOD3` (the last being the textured impostor card). Missing levels
## reuse the previous mesh so the instancer always gets AUTHORED_LOD_COUNT children.
static func _build_authored_lod_scene(
	glb_path: String,
	wind_shader: Shader,
	sway_flex: float,
	flutter_amp: float,
	canopy_h: float
) -> PackedScene:
	var lod_meshes: Array[Mesh] = extract_authored_lod_meshes(glb_path)
	var root := Node3D.new()
	root.name = "FoliageLODRoot"
	for lod_idx: int in range(AUTHORED_LOD_COUNT):
		var mesh: Mesh = lod_meshes[lod_idx]
		if wind_shader != null and mesh is ArrayMesh:
			var is_impostor: bool = lod_idx == AUTHORED_LOD_COUNT - 1
			var flutter: float = 0.0 if is_impostor else flutter_amp
			var sway: float = sway_flex * 0.65 if is_impostor else sway_flex
			mesh = _apply_wind_shader_to_mesh(mesh as ArrayMesh, wind_shader, sway, flutter, canopy_h, is_impostor)
		var mi := MeshInstance3D.new()
		mi.name = "MeshLOD%d" % lod_idx
		mi.mesh = mesh
		root.add_child(mi)
		mi.owner = root
	var packed := PackedScene.new()
	packed.pack(root)
	root.free()
	return packed


## Returns exactly AUTHORED_LOD_COUNT meshes ordered LOD0..LOD3 from a tree GLB.
static func extract_authored_lod_meshes(glb_path: String) -> Array[Mesh]:
	var found: Array[Mesh] = []
	found.resize(AUTHORED_LOD_COUNT)
	var res: Resource = load(glb_path)
	if res is PackedScene:
		var inst: Node = (res as PackedScene).instantiate()
		var stack: Array[Node] = [inst]
		while not stack.is_empty():
			var node: Node = stack.pop_back()
			stack.append_array(node.get_children())
			if not (node is MeshInstance3D) or (node as MeshInstance3D).mesh == null:
				continue
			var lod_at: int = String(node.name).to_upper().rfind("_LOD")
			if lod_at < 0:
				continue
			var digit: String = String(node.name).substr(lod_at + 4, 1)
			if digit.is_valid_int() and int(digit) < AUTHORED_LOD_COUNT:
				found[int(digit)] = (node as MeshInstance3D).mesh
		inst.free()
	for i: int in range(AUTHORED_LOD_COUNT):
		if found[i] == null:
			found[i] = found[i - 1] if i > 0 and found[i - 1] != null else _extract_first_mesh(glb_path)
	return found


static func _apply_wind_shader_to_mesh(
	src_mesh: ArrayMesh,
	wind_shader: Shader,
	sway_flex: float,
	flutter_amp: float,
	canopy_h: float,
	impostor: bool = false
) -> ArrayMesh:
	var dup_mesh: ArrayMesh = ensure_mesh_tangents(src_mesh.duplicate() as ArrayMesh)
	for surf_idx: int in range(dup_mesh.get_surface_count()):
		var orig_mat: Material = dup_mesh.surface_get_material(surf_idx)
		var smat := ShaderMaterial.new()
		smat.shader = wind_shader
		smat.set_shader_parameter("sway_flexibility", sway_flex)
		smat.set_shader_parameter("flutter_amp", flutter_amp)
		smat.set_shader_parameter("canopy_height_m", canopy_h)
		smat.set_shader_parameter("impostor_mode", impostor)
		if orig_mat is BaseMaterial3D:
			var bmat: BaseMaterial3D = orig_mat as BaseMaterial3D
			smat.set_shader_parameter("albedo_tint", bmat.albedo_color)
			smat.set_shader_parameter("base_roughness", bmat.roughness)
			if bmat.albedo_texture != null:
				smat.set_shader_parameter("albedo_tex", bmat.albedo_texture)
				smat.set_shader_parameter("use_albedo_tex", true)
			if bmat.normal_enabled and bmat.normal_texture != null:
				smat.set_shader_parameter("normal_tex", bmat.normal_texture)
				smat.set_shader_parameter("use_normal_tex", true)
			if bmat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
				smat.set_shader_parameter("alpha_scissor", bmat.alpha_scissor_threshold)
		dup_mesh.surface_set_material(surf_idx, smat)
	return dup_mesh


## Returns `mesh` with a tangent array on every triangle surface. Surfaces imported
## without UVs get no tangents from `ensure_tangents`; give them a tangent orthogonal to
## the normal so shaders that can write NORMAL_MAP draw without warnings.
static func ensure_mesh_tangents(mesh: ArrayMesh) -> ArrayMesh:
	if mesh == null:
		return mesh
	var needs_fix: bool = false
	for surf_idx: int in range(mesh.get_surface_count()):
		if (mesh.surface_get_format(surf_idx) & Mesh.ARRAY_FORMAT_TANGENT) == 0:
			needs_fix = true
	if not needs_fix:
		return mesh
	var fixed := ArrayMesh.new()
	for surf_idx: int in range(mesh.get_surface_count()):
		var arrays: Array = mesh.surface_get_arrays(surf_idx)
		var prim: Mesh.PrimitiveType = mesh.surface_get_primitive_type(surf_idx)
		if arrays[Mesh.ARRAY_TANGENT] == null and arrays[Mesh.ARRAY_NORMAL] != null:
			arrays[Mesh.ARRAY_TANGENT] = _orthogonal_tangents(arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)
		fixed.add_surface_from_arrays(prim, arrays)
		fixed.surface_set_material(surf_idx, mesh.surface_get_material(surf_idx))
		fixed.surface_set_name(surf_idx, mesh.surface_get_name(surf_idx))
	return fixed


static func _orthogonal_tangents(normals: PackedVector3Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(normals.size() * 4)
	for i: int in range(normals.size()):
		var n: Vector3 = normals[i]
		var ref: Vector3 = Vector3.UP if absf(n.y) < 0.95 else Vector3.RIGHT
		var t: Vector3 = ref.cross(n).normalized()
		out[i * 4] = t.x
		out[i * 4 + 1] = t.y
		out[i * 4 + 2] = t.z
		out[i * 4 + 3] = 1.0
	return out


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
		# UVs + generated tangents: the wind shader can write NORMAL_MAP, so Godot
		# requires tangents on every mesh it draws (else one warning per impostor slot).
		var quad: Array[Array] = [[a, Vector2(0.0, 1.0)], [b, Vector2(1.0, 1.0)], [c, Vector2(1.0, 0.0)], [a, Vector2(0.0, 1.0)], [c, Vector2(1.0, 0.0)], [d, Vector2(0.0, 0.0)]]
		for corner: Array in quad:
			st.set_normal(n)
			st.set_uv(corner[1] as Vector2)
			st.add_vertex(corner[0] as Vector3)
	st.generate_tangents()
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
