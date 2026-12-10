extends RefCounted
## Stage 7 Visual & Art Pass verification suite (PLAN.md §8.3, §13 Stage 7). Covers:
## 1. 8 new rigged species: grounded `-Z` GLBs, skeleton/anims, behaviour helpers, audio, SVGs.
## 2. Photoreal flora: every vegetation slot loads a real-scale mesh, LOD tiers, wind shader + normal map.
## 3. Landmark dressing: signposts, cairns, fences, picnic table, footbridge, oak grove, spotting scopes.
## 4. Tracking clue soil decals + GLB pop-up blind.
## 5. Player gear: R5 Mk II body & 24-105mm lens swap on the viewmodel.
## 6. Full `Stage7VisualMain` boot: Safari Cruiser fast travel, deck hide, scope scan, save/load.

const TEST_SAVE_DIR: String = "user://test_saves_stage7"
const STAGE7_SPECIES: Array[StringName] = [
	&"common_kingfisher", &"eurasian_eagle_owl", &"european_robin", &"red_squirrel",
	&"eurasian_otter", &"european_badger", &"common_frog", &"great_spotted_woodpecker",
]


func run(runner: SceneTree) -> void:
	_cleanup_test_save_dir()
	_test_stage7_species_assets(runner)
	_test_photoreal_flora_slots(runner)
	_test_landmark_dressing(runner)
	_test_clue_decals_and_blind(runner)
	await _test_player_gear_viewmodel(runner)
	await _test_stage7_main_cruiser_and_save(runner)
	_cleanup_test_save_dir()


func _test_stage7_species_assets(runner: SceneTree) -> void:
	for sp_id: StringName in STAGE7_SPECIES:
		runner.assert_true(SpeciesCatalog.ALL_SPECIES_IDS.has(sp_id), "%s is in the species catalog" % String(sp_id))
		var spec: Dictionary = SpeciesCatalog.get_spec(sp_id)
		runner.assert_true(not spec.is_empty(), "%s has a catalog spec" % String(sp_id))
		var sp: SpeciesResource = SpeciesCatalog.create_species_resource(sp_id)
		var rig: Dictionary = CreatureRigBuilder.build_visual_rig(sp)
		var root_node: Node3D = rig["root"] as Node3D
		runner.assert_true(bool(rig["is_glb_rig"]), "%s instantiates its optimized GLB rig" % String(sp_id))
		var aabb: AABB = _visual_aabb(root_node, Transform3D.IDENTITY)
		runner.assert_true(aabb.size.length() > 0.05, "%s GLB has non-degenerate bounds" % String(sp_id))
		runner.assert_true(absf(aabb.position.y) < 0.06, "%s GLB is grounded at Y=0 (minY %.3f)" % [String(sp_id), aabb.position.y])
		var expected_len: float = maxf(aabb.size.x, aabb.size.z)
		runner.assert_true(aabb.size.z >= aabb.size.x * 0.6 or sp_id == &"eurasian_eagle_owl", "%s is authored facing the Z axis (len %.2f)" % [String(sp_id), expected_len])
		root_node.free()
		var svg_path: String = str(FieldGuidePanel.SILHOUETTE_PATHS.get(sp_id, ""))
		runner.assert_true(ResourceLoader.exists(svg_path), "%s field guide silhouette exists" % String(sp_id))
		runner.assert_true(WildlifeAudioController.SPECIES_CLIP_TABLE.has(sp_id), "%s has wildlife audio cues" % String(sp_id))

	runner.assert_true(SpeciesCatalog.is_avian(&"common_kingfisher"), "Kingfisher is avian")
	runner.assert_true(SpeciesCatalog.is_swimmer(&"eurasian_otter"), "Otter swims")
	runner.assert_true(not SpeciesCatalog.is_avian(&"european_badger"), "Badger is terrestrial")


func _test_photoreal_flora_slots(runner: SceneTree) -> void:
	var specs: Array[Dictionary] = ReserveVegetationDistributor.get_mesh_slot_specs()
	runner.assert_eq(specs.size(), ReserveVegetationDistributor.SLOT_COUNT, "Every vegetation slot has a photoreal spec")
	for spec: Dictionary in specs:
		var glb: String = str(spec["glb"])
		runner.assert_true(not glb.contains("Kenney") and not glb.contains("pineTall"), "%s no longer uses a Kenney placeholder" % str(spec["name"]))
		runner.assert_true(ResourceLoader.exists(glb), "%s GLB exists (%s)" % [str(spec["name"]), glb])
		var mesh: Mesh = ReserveVegetationDistributor._extract_first_mesh(glb)
		runner.assert_true(mesh != null, "%s yields a scatterable mesh" % str(spec["name"]))
		if mesh == null:
			continue
		var h: float = mesh.get_aabb().size.y
		runner.assert_true(absf(h - float(spec["height"])) < float(spec["height"]) * 0.25, "%s mesh is real-scale (%.2f m vs %.2f m)" % [str(spec["name"]), h, float(spec["height"])])
		if bool(spec.get("authored_lods", false)):
			var lods: Array[Mesh] = ReserveVegetationDistributor.extract_authored_lod_meshes(glb)
			runner.assert_eq(lods.size(), ReserveVegetationDistributor.AUTHORED_LOD_COUNT, "%s returns LOD0..LOD3" % str(spec["name"]))
			runner.assert_eq(_triangle_count(lods[3]), 4, "%s LOD3 is the authored 4-triangle impostor" % str(spec["name"]))
			runner.assert_true(_triangle_count(lods[0]) > _triangle_count(lods[1]) and _triangle_count(lods[1]) > _triangle_count(lods[2]), "%s LOD0 > LOD1 > LOD2 in detail" % str(spec["name"]))
	var pine: Mesh = ReserveVegetationDistributor._extract_first_mesh(str(specs[0]["glb"]))
	runner.assert_true(pine != null and pine.get_aabb().size.y > 12.0, "Baltic pine stands over 12 m at unit scale")
	var shader: Shader = load("res://world/vegetation/foliage_wind.gdshader") as Shader
	runner.assert_true(shader != null and shader.code.contains("normal_tex"), "Foliage wind shader samples photoreal normal maps")


func _triangle_count(mesh: Mesh) -> int:
	var tris: int = 0
	for s: int in range(mesh.get_surface_count()):
		var arrays: Array = mesh.surface_get_arrays(s)
		var idx: Variant = arrays[Mesh.ARRAY_INDEX]
		tris += ((idx as PackedInt32Array).size() if idx != null else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return tris


func _test_landmark_dressing(runner: SceneTree) -> void:
	var cache: Dictionary = {}
	for key_v: Variant in PoiDressingBuilder.PROP_PATHS.keys():
		var path: String = str(PoiDressingBuilder.PROP_PATHS[key_v])
		runner.assert_true(ResourceLoader.exists(path), "Landmark prop %s exists" % String(key_v))
	var counts: Dictionary = {}
	for poi_id: StringName in PoiCatalog.ALL_IDS:
		var def: Dictionary = PoiCatalog.get_definition(poi_id)
		var node: Node3D = PoiBuilder.build_poi_node(poi_id, def, 20.0, cache)
		_count_dressing(node, counts)
		node.free()
	for key: StringName in [&"wooden_trail_fence", &"camp_picnic_table_bench", &"wooden_footbridge", &"wayfinding_cairn", &"english_oak_set", &"tower_spotting_telescope"]:
		runner.assert_true(int(counts.get(key, 0)) > 0, "POIs place %s dressing" % String(key))
	runner.assert_true(int(counts.get(&"tower_spotting_telescope", 0)) >= 3, "Towers and the aerie overlook get spotting telescopes")
	runner.assert_true(int(counts.get(&"signpost", 0)) >= 3, "Field stations use the photoreal trailhead signpost")


func _count_dressing(node: Node, counts: Dictionary) -> void:
	if node.has_meta(&"dressing_key"):
		var k: StringName = node.get_meta(&"dressing_key") as StringName
		counts[k] = int(counts.get(k, 0)) + 1
	if node.name == &"TrailheadSignpost":
		counts[&"signpost"] = int(counts.get(&"signpost", 0)) + 1
	for ch: Node in node.get_children():
		_count_dressing(ch, counts)


func _test_clue_decals_and_blind(runner: SceneTree) -> void:
	for path: String in [
		"res://world/textures/clues/clue_hoof_tracks.png",
		"res://world/textures/clues/clue_paw_tracks.png",
		"res://world/textures/clues/clue_bird_tracks_feathers.png",
		"res://world/textures/clues/clue_scat_antler_rub.png",
	]:
		var tex: Texture2D = load(path) as Texture2D
		runner.assert_true(tex != null, "Clue decal texture loads: %s" % path.get_file())
		if tex == null:
			continue
		var img: Image = tex.get_image()
		if img != null and img.is_compressed():
			img.decompress()
		if img != null:
			var mean_a: float = _mean_alpha(img)
			runner.assert_true(mean_a > 0.55, "%s keeps an opaque soil frame (mean alpha %.2f)" % [path.get_file(), mean_a])
	runner.assert_true(ResourceLoader.exists(TrackingClueSpawner.BLIND_MODEL_PATH), "Portable pop-up blind GLB exists")


func _mean_alpha(img: Image) -> float:
	var total: float = 0.0
	var n: int = 0
	var step: int = maxi(1, img.get_width() / 48)
	for y: int in range(0, img.get_height(), step):
		for x: int in range(0, img.get_width(), step):
			total += img.get_pixel(x, y).a
			n += 1
	return total / float(maxi(n, 1))


func _test_player_gear_viewmodel(runner: SceneTree) -> void:
	runner.assert_true(ResourceLoader.exists(PlayerEquipmentRig.MODEL_CAMERA_BODY_R5), "Harrier R5 Mk II body GLB exists")
	runner.assert_true(ResourceLoader.exists(PlayerEquipmentRig.MODEL_LENS_24_105), "24-105mm lens GLB exists")
	var rig := PlayerEquipmentRig.new()
	var cam := Camera3D.new()
	cam.add_child(rig)
	runner.root.add_child(cam)
	await runner.process_frame
	rig._on_camera_settings_changed({"lens_id": &"harrier_24_105", "body_id": &"body_harrier_r5_mk2"})
	runner.assert_eq(rig.active_body_id, &"body_harrier_r5_mk2", "Viewmodel swaps to the R5 Mk II body")
	runner.assert_eq(rig.active_lens_id, &"harrier_24_105", "Viewmodel mounts the 24-105mm lens")
	runner.assert_true(rig._body_r5_node != null and rig._body_r5_node.visible, "R5 body mesh is visible when equipped")
	runner.assert_true(rig._lens_24_105_node != null and rig._lens_24_105_node.visible, "24-105mm mesh is visible when equipped")
	runner.assert_true(rig._body_m1_node == null or not rig._body_m1_node.visible, "M1 body hides when R5 is equipped")
	rig._on_camera_settings_changed({"lens_id": &"harrier_100_400", "body_id": &"body_harrier_m1"})
	runner.assert_true(rig._lens_24_105_node == null or not rig._lens_24_105_node.visible, "24-105mm hides after swapping back")
	runner.root.remove_child(cam)
	cam.free()


func _test_stage7_main_cruiser_and_save(runner: SceneTree) -> void:
	var packed: PackedScene = load("res://core/bootstrap/stage7_visual_main.tscn") as PackedScene
	runner.assert_true(packed != null, "stage7_visual_main.tscn loads cleanly")
	# Stage 8 moved the main scene to the front-end, which launches the Stage 8 world.
	runner.assert_eq(str(ProjectSettings.get_setting("application/run/main_scene")), "res://core/bootstrap/frontend_main.tscn", "front-end is the main scene (Stage 8+)")
	var main_node: Stage7VisualMain = packed.instantiate() as Stage7VisualMain
	runner.root.add_child(main_node)
	main_node.save_manager.configure(TEST_SAVE_DIR)
	await runner.physics_frame
	await runner.physics_frame

	var cruiser: SafariCruiserVehicle = main_node.safari_cruiser
	runner.assert_true(cruiser != null and cruiser.is_inside_tree(), "Stage7VisualMain spawns the Safari Cruiser")
	runner.assert_eq(cruiser.current_stop_id, &"ranger_camp", "Cruiser parks at the Ranger Camp")
	runner.assert_true(cruiser.drive_prop != null and cruiser.deck_prop != null, "Cruiser exposes Drive + Deck interactables")
	var camp_xz: Vector2 = PoiCatalog.get_definition(&"ranger_camp")["xz"] as Vector2
	runner.assert_true(Vector2(cruiser.global_position.x, cruiser.global_position.z).distance_to(camp_xz) < 30.0, "Cruiser parks beside the camp pad")
	runner.assert_true(cruiser.model_root != null and cruiser.model_root.get_child_count() > 0, "Cruiser GLB model instantiated")

	var no_route: Dictionary = main_node.drive_safari_cruiser()
	runner.assert_true(not bool(no_route.get("ok", true)), "Cruiser refuses to drive with only one discovered landmark")

	var ford_def: Dictionary = PoiCatalog.get_definition(&"river_ford")
	Signals.poi_discovered.emit(&"river_ford", str(ford_def["display_name"]), &"poi", Vector3(1045.0, 0.0, 120.0))
	var hour_before: float = GameClock.hour_24
	var noise_hits: Array[int] = [0]
	var noise_cb := func(_p: Vector3, _l: float, src: StringName) -> void:
		if src == &"vehicle_engine":
			noise_hits[0] += 1
	Signals.noise_emitted.connect(noise_cb)
	Signals.interaction_performed.emit(&"cruiser_driver_door", SafariCruiserVehicle.KIND_DRIVE, cruiser.global_position)
	Signals.noise_emitted.disconnect(noise_cb)
	runner.assert_eq(cruiser.current_stop_id, &"river_ford", "[E] Drive fast-travels the cruiser to the next discovered landmark")
	runner.assert_eq(noise_hits[0], 1, "Engine arrival emits a wildlife-flushing noise event")
	var dh: float = fposmod(GameClock.hour_24 - hour_before, 24.0)
	runner.assert_true(dh > 0.02 and dh < 0.5, "Drive costs in-game time (%.3f h)" % dh)
	runner.assert_true(main_node.player.global_position.distance_to(cruiser.get_deck_world_position()) < 0.5, "Player arrives on the spotting deck")

	runner.assert_true(cruiser.is_deck_occupied, "Boarding the deck after a drive activates the vehicle hide")
	var off_deck: Vector3 = cruiser.get_deck_world_position() + Vector3(8.0, -1.3, 0.0)
	var hide_states: Array[bool] = []
	var hide_cb := func(occ: bool, _p: Vector3) -> void:
		hide_states.append(occ)
	Signals.vehicle_hide_changed.connect(hide_cb)
	cruiser.update_deck_occupancy(off_deck)
	cruiser.update_deck_occupancy(cruiser.get_deck_world_position())
	cruiser.update_deck_occupancy(off_deck)
	Signals.vehicle_hide_changed.disconnect(hide_cb)
	runner.assert_true(hide_states == [false, true, false], "Deck occupancy toggles the vehicle hide %s" % str(hide_states))

	var scan: Dictionary = main_node.wildlife_manager.scan_from_spotting_scope(cruiser.global_position, 4000.0)
	runner.assert_true(scan.size() > 0, "Spotting scope sweep identifies species in range (%d)" % scan.size())

	runner.assert_true(main_node.save_game_to_slot(&"stage7_slot"), "Saves Stage 7 state")
	cruiser.park_at(&"ranger_camp")
	runner.assert_true(main_node.load_game_from_slot(&"stage7_slot"), "Reloads Stage 7 state")
	runner.assert_eq(cruiser.current_stop_id, &"river_ford", "Cruiser parking stop persists across save/load")

	main_node.shutdown_cleanly()
	runner.root.remove_child(main_node)
	main_node.free()
	await runner.process_frame


func _visual_aabb(node: Node, xf: Transform3D) -> AABB:
	var out := AABB()
	var has: bool = false
	var local_xf: Transform3D = xf
	if node is Node3D:
		local_xf = xf * (node as Node3D).transform
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		out = local_xf * (node as MeshInstance3D).mesh.get_aabb()
		has = true
	for ch: Node in node.get_children():
		var c_aabb: AABB = _visual_aabb(ch, local_xf)
		if c_aabb.size == Vector3.ZERO:
			continue
		out = c_aabb if not has else out.merge(c_aabb)
		has = true
	return out


func _cleanup_test_save_dir() -> void:
	var abs_dir: String = ProjectSettings.globalize_path(TEST_SAVE_DIR)
	var d: DirAccess = DirAccess.open(abs_dir)
	if d == null:
		return
	d.list_dir_begin()
	var fn: String = d.get_next()
	while fn != "":
		if not d.current_is_dir():
			d.remove(fn)
		fn = d.get_next()
	d.list_dir_end()
	DirAccess.remove_absolute(abs_dir)
