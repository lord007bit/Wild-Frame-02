class_name TrackingClueSpawner
extends Node3D
## Spawns deterministic biome-matched wildlife tracking clues (prints, scat,
## antler rubs) across the reserve AND renders the player's deployable 3D
## pop-up camo blind (`res://world/props/`, PLAN.md §6.2, §7.3, §13 Stage 5, §23).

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
]

var spawned_clues: Array[TrackingClueProp] = []
var height_sampler: Callable = Callable()

var _blind_visual_root: Node3D
var _fallback_noise: FastNoiseLite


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


func _attach_clue_visual(prop: TrackingClueProp, kind: StringName, dir_xz: Vector2) -> void:
	var vis := Node3D.new()
	vis.name = "ClueVisual"
	vis.rotation.y = atan2(-dir_xz.x, -dir_xz.y)
	prop.add_child(vis)

	var mud_mat := StandardMaterial3D.new()
	mud_mat.albedo_color = Color(0.24, 0.18, 0.13, 1.0)
	mud_mat.roughness = 0.94

	var sign_mat := StandardMaterial3D.new()
	sign_mat.albedo_color = Color(0.68, 0.52, 0.28, 1.0) if kind == &"antler_rub" else Color(0.16, 0.12, 0.09, 1.0)
	sign_mat.roughness = 0.88

	# Disturbed earth patch + directional print impressions
	for idx: int in range(3):
		var pad := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.075
		cyl.bottom_radius = 0.085
		cyl.height = 0.025
		pad.mesh = cyl
		pad.material_override = mud_mat if idx == 0 else sign_mat
		var side: float = -0.09 if (idx % 2 == 0) else 0.09
		pad.position = Vector3(side, 0.015, -float(idx) * 0.22 + 0.18)
		vis.add_child(pad)


func _build_portable_blind_mesh() -> void:
	_blind_visual_root = Node3D.new()
	_blind_visual_root.name = "PortableBlindVisual"
	_blind_visual_root.visible = false
	add_child(_blind_visual_root)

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
