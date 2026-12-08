class_name TrackingClueSpawner
extends Node3D
## Spawns deterministic biome-matched wildlife tracking clues (prints, scat,
## antler rubs, pellets, digging, bark chips) for all 18 species as terrain-projected
## photoreal soil `Decal`s, AND renders the player's deployable pop-up camo blind
## (`portable_popup_blind.glb`) (`res://world/props/`, PLAN.md §6.2, §7.3, §13 Stage 5–7).

const CLUE_SPECS: Array[Dictionary] = [
	{"id": &"clue_roe_camp_trail", "sp": &"roe_deer", "kind": &"tracks", "xz": Vector2(-28.0, -18.0), "age": 8.0, "dir": Vector2(-0.6, -0.8)},
	{"id": &"clue_red_deer_upland", "sp": &"red_deer", "kind": &"antler_rub", "xz": Vector2(-185.0, -145.0), "age": 16.0, "dir": Vector2(-0.8, -0.6)},
	{"id": &"clue_fox_meadow_edge", "sp": &"red_fox", "kind": &"scat", "xz": Vector2(115.0, -85.0), "age": 22.0, "dir": Vector2(0.7, -0.7)},
	{"id": &"clue_lynx_crag_pass", "sp": &"eurasian_lynx", "kind": &"tracks", "xz": Vector2(-420.0, -520.0), "age": 14.0, "dir": Vector2(0.3, -0.95)},
	{"id": &"clue_moose_marsh_bank", "sp": &"eurasian_moose", "kind": &"tracks", "xz": Vector2(-540.0, 480.0), "age": 11.0, "dir": Vector2(-0.5, 0.86)},
	{"id": &"clue_hare_grassland", "sp": &"european_hare", "kind": &"tracks", "xz": Vector2(210.0, 140.0), "age": 6.0, "dir": Vector2(0.92, 0.38)},
	{"id": &"clue_heron_lake_silt", "sp": &"grey_heron", "kind": &"tracks", "xz": Vector2(540.0, -840.0), "age": 9.0, "dir": Vector2(0.85, -0.52)},
	{"id": &"clue_boar_oak_rooting", "sp": &"wild_boar", "kind": &"rooting", "xz": Vector2(-95.0, 74.0), "age": 7.0, "dir": Vector2(-0.74, 0.67)},
	{"id": &"clue_mallard_lake_mud", "sp": &"mallard", "kind": &"tracks", "xz": Vector2(785.0, -965.0), "age": 5.0, "dir": Vector2(0.62, -0.78)},
	{"id": &"clue_eagle_crag_perch", "sp": &"white_tailed_eagle", "kind": &"feathers", "xz": Vector2(1465.0, 1470.0), "age": 12.0, "dir": Vector2(-0.55, -0.83)},
	{"id": &"clue_kingfisher_ford_perch", "sp": &"common_kingfisher", "kind": &"feathers", "xz": Vector2(1028.0, 142.0), "age": 10.0, "dir": Vector2(0.94, -0.34)},
	{"id": &"clue_owl_crag_pellets", "sp": &"eurasian_eagle_owl", "kind": &"pellets", "xz": Vector2(1432.0, 1508.0), "age": 26.0, "dir": Vector2(-0.70, -0.71)},
	{"id": &"clue_robin_camp_litter", "sp": &"european_robin", "kind": &"tracks", "xz": Vector2(34.0, -22.0), "age": 4.0, "dir": Vector2(0.55, -0.84)},
	{"id": &"clue_squirrel_pine_stump", "sp": &"red_squirrel", "kind": &"tracks", "xz": Vector2(-330.0, -410.0), "age": 9.0, "dir": Vector2(-0.42, -0.91)},
	{"id": &"clue_otter_ford_bank", "sp": &"eurasian_otter", "kind": &"tracks", "xz": Vector2(1062.0, 96.0), "age": 13.0, "dir": Vector2(0.20, 0.98)},
	{"id": &"clue_badger_sett_digging", "sp": &"european_badger", "kind": &"digging", "xz": Vector2(-140.0, 210.0), "age": 18.0, "dir": Vector2(-0.86, 0.51)},
	{"id": &"clue_frog_reedbed_silt", "sp": &"common_frog", "kind": &"tracks", "xz": Vector2(-1050.0, 1030.0), "age": 3.0, "dir": Vector2(0.71, 0.70)},
	{"id": &"clue_woodpecker_snag_chips", "sp": &"great_spotted_woodpecker", "kind": &"bark_chips", "xz": Vector2(-382.0, -628.0), "age": 15.0, "dir": Vector2(0.33, -0.94)},
]

const CLUE_TEXTURE_DIR: String = "res://world/textures/clues/"
const BLIND_MODEL_PATH: String = "res://world/landmarks/portable_popup_blind.glb"
const HOOF_SPECIES: Array[StringName] = [&"roe_deer", &"red_deer", &"eurasian_moose", &"wild_boar"]
## Ground sign kinds that read as disturbed earth / scat / wood debris rather than prints.
const DEBRIS_KINDS: Array[StringName] = [&"scat", &"antler_rub", &"rooting", &"pellets", &"digging", &"bark_chips"]
const DECAL_SIZE_M: Vector3 = Vector3(1.15, 0.9, 1.15)

var spawned_clues: Array[TrackingClueProp] = []
var height_sampler: Callable = Callable()

var _blind_visual_root: Node3D
var _fallback_noise: FastNoiseLite
var _decal_textures: Dictionary = {}


func _ready() -> void:
	var seed_val: int = DeterministicRng.get_master_seed() if DeterministicRng != null else 20261205
	_fallback_noise = ReserveLayout.make_terrain_noise(seed_val)
	_build_portable_blind_mesh()
	spawn_default_reserve_clues()
	Signals.portable_blind_changed.connect(_on_portable_blind_changed)


func _exit_tree() -> void:
	if Signals.portable_blind_changed.is_connected(_on_portable_blind_changed):
		Signals.portable_blind_changed.disconnect(_on_portable_blind_changed)
	height_sampler = Callable()
	spawned_clues.clear()
	_decal_textures.clear()


func spawn_default_reserve_clues() -> void:
	for c: TrackingClueProp in spawned_clues:
		if is_instance_valid(c):
			c.free()
	spawned_clues.clear()

	for d: Dictionary in CLUE_SPECS:
		var xz: Vector2 = d["xz"] as Vector2
		var gy: float = _sample_y(xz.x, xz.y)
		var prop: TrackingClueProp = create_clue_at(
			d["id"] as StringName,
			d["sp"] as StringName,
			d["kind"] as StringName,
			Vector3(xz.x, gy, xz.y),
			float(d["age"]),
			(d["dir"] as Vector2).normalized()
		)
		spawned_clues.append(prop)


func create_clue_at(
	clue_id: StringName,
	species_id: StringName,
	clue_kind: StringName,
	world_pos: Vector3,
	age_min: float,
	dir_xz: Vector2
) -> TrackingClueProp:
	var sp_res: SpeciesResource = SpeciesCatalog.create_species_resource(species_id)
	var prop := TrackingClueProp.new()
	prop.name = String(clue_id)
	prop.interact_id = clue_id
	prop.interact_kind = &"tracking_clue"
	prop.species_id = species_id
	prop.clue_kind = clue_kind
	prop.age_minutes = age_min
	prop.heading_xz = dir_xz.normalized() if dir_xz.length_squared() > 0.001 else Vector2(0.0, -1.0)
	var freshness: String = "fresh" if age_min <= 15.0 else "weathered"
	prop.prompt_label = "Inspect %s %s %s" % [freshness, sp_res.common_name, String(clue_kind).replace("_", " ")]
	prop.position = world_pos

	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.72
	col.shape = sph
	col.position = Vector3(0.0, 0.35, 0.0)
	prop.add_child(col)

	_attach_clue_visual(prop, clue_kind, prop.heading_xz)
	add_child(prop)
	return prop


static func resolve_decal_set(species_id: StringName, kind: StringName) -> StringName:
	if DEBRIS_KINDS.has(kind):
		return &"clue_scat_antler_rub"
	if SpeciesCatalog.is_avian(species_id) or kind == &"feathers":
		return &"clue_bird_tracks_feathers"
	if HOOF_SPECIES.has(species_id):
		return &"clue_hoof_tracks"
	return &"clue_paw_tracks"


func _attach_clue_visual(prop: TrackingClueProp, kind: StringName, dir_xz: Vector2) -> void:
	# Terrain-conforming photoreal soil decal: opaque mud framing, organic feathered rim,
	# matching normal map — reads clearly top-down without a UI-marker look.
	var set_id: StringName = resolve_decal_set(prop.species_id, kind)
	var decal := Decal.new()
	decal.name = "ClueDecal"
	decal.size = DECAL_SIZE_M
	decal.position = Vector3(0.0, 0.25, 0.0)
	decal.rotation.y = atan2(-dir_xz.x, -dir_xz.y)
	decal.texture_albedo = _load_clue_texture(String(set_id))
	decal.texture_normal = _load_clue_texture(String(set_id) + "_normal")
	decal.normal_fade = 0.45
	decal.upper_fade = 0.25
	decal.lower_fade = 0.35
	decal.albedo_mix = 1.0
	decal.distance_fade_enabled = true
	decal.distance_fade_begin = 70.0
	decal.distance_fade_length = 25.0
	decal.set_meta(&"decal_set", set_id)
	prop.add_child(decal)


func _load_clue_texture(file_stem: String) -> Texture2D:
	if _decal_textures.has(file_stem):
		return _decal_textures[file_stem] as Texture2D
	var path: String = CLUE_TEXTURE_DIR + file_stem + ".png"
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_decal_textures[file_stem] = tex
	return tex


func _build_portable_blind_mesh() -> void:
	_blind_visual_root = Node3D.new()
	_blind_visual_root.name = "PortableBlindVisual"
	_blind_visual_root.visible = false
	add_child(_blind_visual_root)

	if ResourceLoader.exists(BLIND_MODEL_PATH):
		var packed: PackedScene = load(BLIND_MODEL_PATH) as PackedScene
		if packed != null:
			var inst: Node3D = packed.instantiate() as Node3D
			if inst != null:
				inst.name = "PopupBlindModel"
				_blind_visual_root.add_child(inst)
				_blind_visual_root.set_meta(&"is_glb_blind", true)
				return

	# Procedural fallback hub if the GLB is unavailable.
	var fabric_mat := StandardMaterial3D.new()
	fabric_mat.albedo_color = Color(0.19, 0.24, 0.16, 1.0)
	fabric_mat.roughness = 0.92
	fabric_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var dome := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.88
	cyl.bottom_radius = 1.18
	cyl.height = 1.55
	cyl.radial_segments = 8
	dome.mesh = cyl
	dome.material_override = fabric_mat
	dome.position = Vector3(0.0, 0.77, 0.0)
	_blind_visual_root.add_child(dome)
	_blind_visual_root.set_meta(&"is_glb_blind", false)


func _on_portable_blind_changed(is_deployed: bool, world_pos: Vector3) -> void:
	if _blind_visual_root == null:
		return
	_blind_visual_root.visible = is_deployed
	if is_deployed:
		var gy: float = _sample_y(world_pos.x, world_pos.z)
		_blind_visual_root.global_position = Vector3(world_pos.x, gy, world_pos.z)


func _sample_y(wx: float, wz: float) -> float:
	if height_sampler.is_valid():
		var h: Variant = height_sampler.call(wx, wz)
		if h is float and not is_nan(float(h)):
			return float(h)
	return ReserveLayout.sample_height(wx, wz, _fallback_noise)
