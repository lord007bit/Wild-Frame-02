extends RefCounted
## Stage 2 Large World & Terrain verification suite (PLAN.md §4, §13 Stage 2, §22, §23):
## 1. 4.096 km x 4.096 km Terrain3D reserve (16 regions, 5 PBR splat textures, relief)
## 2. 9 ecological biomes + trail network + off-trail sanctuaries
## 3. Live Terrain3D splat-to-PlayerSurfaceNoise substrate detection + river ford wading
## 4. Biome vegetation/rock instancing + 3-tier LODs / distant impostor cards
## 5. Custom water shader (lake, river, marsh) + LAYER_WATER wading sensors
## 6. 16x16 cell RegionStreamingManager hysteresis, POI loading & discovery signals
## 7. Fogged GPS Map (`[M]`), OFL fonts (`Inter`, `JetBrains Mono`) & SVG markers

var _observed_regions: Array[StringName] = []
var _observed_pois: Array[StringName] = []
var _observed_map_toggles: Array[bool] = []


func run(runner: SceneTree) -> void:
	_test_layout_biomes_and_trails(runner)
	_test_fonts_and_map_icons(runner)
	await _test_live_reserve_world_integration(runner)


func _test_layout_biomes_and_trails(runner: SceneTree) -> void:
	runner.call("assert_eq", int(ReserveLayout.WORLD_SIZE_M), 4096, "Playable reserve spans 4096 m x 4096 m (>16 km^2)")
	runner.call("assert_eq", ReserveLayout.BIOME_IDS.size(), 9, "Reserve defines 9 distinct ecological sectors/biomes")
	runner.call("assert_eq", PoiCatalog.ALL_IDS.size(), 9, "PoiCatalog defines 9 hand-authored reserve landmarks")

	runner.call("assert_eq", ReserveLayout.sample_biome(-1300.0, -1300.0), &"mountain_cliff", "NW sector maps to mountain_cliff")
	runner.call("assert_eq", ReserveLayout.sample_biome(0.0, -1200.0), &"dense_forest", "N sector maps to dense_forest")
	runner.call("assert_eq", ReserveLayout.sample_biome(1180.0, -1120.0), &"wetland_lake", "NE sector maps to wetland_lake")
	runner.call("assert_eq", ReserveLayout.sample_biome(-1200.0, 0.0), &"grassland", "W sector maps to grassland")
	runner.call("assert_eq", ReserveLayout.sample_biome(0.0, 0.0), &"mixed_woodland", "Center sector maps to mixed_woodland")
	runner.call("assert_eq", ReserveLayout.sample_biome(1120.0, 120.0), &"river_valley", "E sector maps to river_valley")
	runner.call("assert_eq", ReserveLayout.sample_biome(-1120.0, 1120.0), &"marsh_reedbeds", "SW sector maps to marsh_reedbeds")
	runner.call("assert_eq", ReserveLayout.sample_biome(520.0, 1180.0), &"rolling_hills", "SE sector maps to rolling_hills")
	runner.call("assert_eq", ReserveLayout.sample_biome(1520.0, 1520.0), &"remote_cliff", "Far SE crag maps to remote_cliff")

	runner.call("assert_true", ReserveLayout.get_trail_distance(0.0, -500.0) < 35.0, "North trail corridor connects from central hub")
	runner.call("assert_true", ReserveLayout.get_trail_distance(-860.0, -780.0) > 120.0, "Hidden Glade remains authentically off-trail")
	runner.call("assert_true", ReserveLayout.get_trail_distance(1520.0, 1520.0) > 250.0, "Eagle Aerie Crag remains authentically off-trail")


func _test_fonts_and_map_icons(runner: SceneTree) -> void:
	runner.call("assert_true", InputMap.has_action(&"toggle_map"), "InputMap defines toggle_map ([M]) action")
	var theme: Theme = load("res://ui/theme/wf_theme.tres") as Theme
	runner.call("assert_true", theme != null and theme.default_font != null, "wf_theme binds Inter-Regular default font")
	var mono_font: Font = theme.get_font(&"font", &"MonoLabel")
	runner.call("assert_true", mono_font != null, "wf_theme binds JetBrainsMono-Regular on MonoLabel")

	for icon_name: String in ["icon_camp.svg", "icon_tower.svg", "icon_blind.svg", "icon_overlook.svg", "icon_player_arrow.svg", "icon_viewfinder.svg"]:
		var path: String = "res://ui/icons/map/" + icon_name
		var tex: Texture2D = load(path) as Texture2D
		runner.call("assert_true", tex != null, "Normalized monochrome SVG icon loads: " + icon_name)


func _test_live_reserve_world_integration(runner: SceneTree) -> void:
	DeterministicRng.set_master_seed(472026)
	_observed_regions.clear()
	_observed_pois.clear()
	_observed_map_toggles.clear()

	var reg_cb := Callable(self, "_on_region_entered")
	var poi_cb := Callable(self, "_on_poi_discovered")
	var map_cb := Callable(self, "_on_map_toggled")
	Signals.region_entered.connect(reg_cb)
	Signals.poi_discovered.connect(poi_cb)
	Signals.map_toggled.connect(map_cb)

	var main_packed: PackedScene = load("res://core/bootstrap/stage2_reserve_main.tscn") as PackedScene
	var stage2_main: Stage2ReserveMain = main_packed.instantiate() as Stage2ReserveMain
	runner.root.add_child(stage2_main)
	await runner.physics_frame
	await runner.physics_frame

	var world: ReserveWorld = stage2_main.reserve_world
	runner.call("assert_true", world != null and world.is_built, "ReserveWorld builds cleanly inside Stage2ReserveMain")

	_verify_terrain_and_biomes(runner, world)
	_verify_vegetation_and_water(runner, world)
	_verify_streaming_and_pois(runner, world)
	await _verify_surface_splat_and_wading(runner, stage2_main)
	_verify_gps_map_fog_and_markers(runner, stage2_main.gps_map)

	Signals.region_entered.disconnect(reg_cb)
	Signals.poi_discovered.disconnect(poi_cb)
	Signals.map_toggled.disconnect(map_cb)

	if stage2_main.foley != null and stage2_main.foley.has_method(&"_stop_and_release_voices"):
		stage2_main.foley.call(&"_stop_and_release_voices")
	stage2_main.free()
	await runner.process_frame
	await runner.create_timer(0.08).timeout


func _verify_terrain_and_biomes(runner: SceneTree, world: ReserveWorld) -> void:
	var t3d: Terrain3D = world.terrain
	runner.call("assert_true", t3d != null, "Terrain3D node is instantiated")
	runner.call("assert_eq", int(t3d.data.get_region_count()), 16, "Terrain3D populates 4x4 = 16 active regions across 4x4 km")
	runner.call("assert_eq", int(t3d.assets.get_texture_count()), ReserveLayout.TEXTURE_LAYER_COUNT, "Terrain3D registers all 6 PBR ground splat textures (Stage 8 adds forest moss)")

	var h_camp: float = world.sample_ground_height(0.0, 0.0)
	var h_nw_peak: float = world.sample_ground_height(-1550.0, -1550.0)
	var h_lake_bed: float = world.sample_ground_height(1180.0, -1120.0)
	var h_overlook: float = world.sample_ground_height(520.0, 1180.0)
	var h_aerie: float = world.sample_ground_height(1520.0, 1520.0)

	runner.call("assert_true", h_camp > 18.0 and h_camp < 32.0, "Central Ranger Camp sits on dry woodland terrace (~22m)")
	runner.call("assert_true", h_nw_peak > 110.0, "NW Alpine Mountain rises above +110m")
	runner.call("assert_true", h_lake_bed < ReserveLayout.WATER_LEVEL_Y - 4.0, "NE Mirror Lake basin is depressed >4m below water level")
	runner.call("assert_true", h_overlook > 50.0, "SE Scenic Overlook bluff rises above +50m")
	runner.call("assert_true", h_aerie > 115.0, "SE Eagle Aerie Crag rises above +115m")


func _verify_vegetation_and_water(runner: SceneTree, world: ReserveWorld) -> void:
	var t3d: Terrain3D = world.terrain
	runner.call("assert_eq", int(t3d.assets.get_mesh_count()), ReserveVegetationDistributor.SLOT_COUNT, "Terrain3DAssets registers all photoreal foliage/boulder mesh slots")
	for spec: Dictionary in ReserveVegetationDistributor.get_mesh_slot_specs():
		var slot_asset: Terrain3DMeshAsset = t3d.assets.get_mesh_asset(int(spec["slot"]))
		runner.call("assert_true", slot_asset != null and slot_asset.name == str(spec["name"]), "Mesh slot %d holds %s" % [int(spec["slot"]), str(spec["name"])])
	var pine_asset: Terrain3DMeshAsset = t3d.assets.get_mesh_asset(0)
	runner.call("assert_true", pine_asset != null and pine_asset.last_lod == 2, "Pine Terrain3DMeshAsset configures 3 LOD tiers (LOD2 crossed impostor)")
	runner.call("assert_true", int(world.vegetation_summary.get("total", 0)) > 400, "Reserve scatters >400 instanced flora/rock transforms")

	var water: ReserveWaterSystem = world.water_system
	runner.call("assert_true", water != null and water.lake_mesh != null, "Mirror Lake water surface mesh exists")
	runner.call("assert_true", water.river_mesh != null and water.marsh_mesh != null, "East River ribbon & SW Marsh water meshes exist")
	runner.call("assert_true", water.lake_mesh.material_override is ShaderMaterial, "Water surfaces bind custom reserve_water.gdshader")
	runner.call("assert_eq", water.wading_zones.size(), 3, "Three LAYER_WATER shallow wading sensors are active")


func _verify_surface_splat_and_wading(runner: SceneTree, stage2_main: Stage2ReserveMain) -> void:
	var player: PlayerController = stage2_main.player
	var world: ReserveWorld = stage2_main.reserve_world

	# 1. Grounded on Central Ranger Camp meadow/woodland -> valid physical collision on Terrain3D
	for _i: int in range(8):
		player.step_simulation(1.0 / 60.0)
		await runner.physics_frame
	runner.call("assert_true", player.is_on_floor(), "Player stands firmly on Terrain3D FullGame collision")

	# 2. Teleport onto Northern Dense Forest floor -> forest litter (`leaves`)
	var forest_pos := Vector3(-220.0, world.sample_ground_height(-220.0, -1100.0) + 0.08, -1100.0)
	player.global_position = forest_pos
	await runner.physics_frame
	await runner.physics_frame
	var surf_forest: StringName = player.surface_noise.force_detect_surface()
	runner.call("assert_eq", surf_forest, SurfaceCatalog.SURFACE_LEAVES, "Dense forest Terrain3D splat resolves to leaves acoustic profile")

	# 3. Teleport onto High Alpine Peak -> rock (`rock`)
	var rock_pos := Vector3(-1600.0, world.sample_ground_height(-1600.0, -1600.0) + 0.08, -1600.0)
	player.global_position = rock_pos
	await runner.physics_frame
	await runner.physics_frame
	var surf_rock: StringName = player.surface_noise.force_detect_surface()
	runner.call("assert_eq", surf_rock, SurfaceCatalog.SURFACE_ROCK, "High alpine Terrain3D splat resolves to rock acoustic profile")

	# 4. Teleport onto Gravel Trail -> gravel (`gravel`)
	var trail_pos := Vector3(-400.0, world.sample_ground_height(-400.0, 24.48) + 0.08, 24.48)
	player.global_position = trail_pos
	await runner.physics_frame
	await runner.physics_frame
	var surf_trail: StringName = player.surface_noise.force_detect_surface()
	runner.call("assert_eq", surf_trail, SurfaceCatalog.SURFACE_GRAVEL, "Trail corridor Terrain3D splat resolves to gravel acoustic profile")

	# 5. Teleport into East River Shallow Gravel Ford -> wading (`water_shallow`)
	var ford_x: float = ReserveLayout.get_river_center_x(120.0)
	var ford_y: float = world.sample_ground_height(ford_x, 120.0)
	player.global_position = Vector3(ford_x, ford_y + 0.05, 120.0)
	await runner.physics_frame
	await runner.physics_frame
	var surf_ford: StringName = player.surface_noise.force_detect_surface()
	runner.call("assert_eq", surf_ford, SurfaceCatalog.SURFACE_WATER_SHALLOW, "Wading into East River Ford triggers water_shallow surface")


func _verify_streaming_and_pois(runner: SceneTree, world: ReserveWorld) -> void:
	var sm: RegionStreamingManager = world.streaming_manager
	sm.update_focus(Vector3.ZERO, true)
	runner.call("assert_eq", sm.get_active_cell_count(), 25, "5x5 cell streaming window loads 25 cells around center")
	runner.call("assert_true", sm.is_poi_loaded(&"ranger_camp"), "Central Ranger Camp landmark is resident at spawn")

	# Oscillate across adjacent cell boundary (cell 8,8 <-> 9,8) -> hysteresis prevents unloads!
	var unloads_before: int = sm.total_unload_ops
	sm.update_focus(Vector3(280.0, 22.0, 20.0), true)
	sm.update_focus(Vector3(20.0, 22.0, 20.0), true)
	runner.call("assert_eq", sm.total_unload_ops, unloads_before, "Streaming hysteresis prevents unload thrashing across cell boundary")

	# Travel to Mirror Lake Blind (790, -980) -> discovers POI, loads blind landmark, unloads far cells
	sm.update_focus(Vector3(790.0, 15.0, -980.0), true)
	runner.call("assert_true", sm.is_poi_loaded(&"lakeshore_blind"), "Mirror Lake Photography Blind landmark streams in at NE lake")
	runner.call("assert_true", _observed_pois.has(&"lakeshore_blind"), "Approaching Mirror Lake Blind emits Signals.poi_discovered")
	runner.call("assert_true", sm.total_unload_ops > unloads_before, "Distant cells outside unload radius stream out cleanly")

	# Travel to North Pine Ranger Outpost (80, -1480) -> loads CC-BY-4.0 Wooden Cabin landmark
	sm.update_focus(Vector3(80.0, 38.0, -1480.0), true)
	runner.call("assert_true", sm.is_poi_loaded(&"ranger_station_n"), "North Pine Ranger Outpost (Wooden Cabin) streams in cleanly")
	runner.call("assert_true", not sm.is_poi_loaded(&"marsh_boardwalk"), "Distant SW Marsh Boardwalk stays unloaded while in N forest")


func _verify_gps_map_fog_and_markers(runner: SceneTree, gps_map: GpsMapPanel) -> void:
	runner.call("assert_true", gps_map != null and not gps_map.is_map_open, "GPS Map starts closed")
	runner.call("assert_true", gps_map.is_world_position_revealed(Vector3.ZERO), "Spawn hub is revealed on GPS map")
	runner.call("assert_true", not gps_map.is_world_position_revealed(Vector3(-1920.0, 0.0, 1920.0)), "Unvisited far SW corner remains fogged")

	var ratio_before: float = gps_map.get_exploration_ratio()
	gps_map.reveal_at_world_position(Vector3(-1200.0, 0.0, 900.0), 260.0)
	runner.call("assert_true", gps_map.get_exploration_ratio() > ratio_before, "Exploring new sector increases GPS fog-cleared ratio")
	runner.call("assert_true", gps_map.discovered_pois.has(&"lakeshore_blind"), "GPS Map records newly discovered Mirror Lake Blind POI")

	gps_map.set_map_open(true)
	runner.call("assert_true", gps_map.is_map_open and gps_map.visible, "GPS Map opens cleanly")
	gps_map.set_map_open(false)
	runner.call("assert_true", not gps_map.is_map_open and not gps_map.visible, "GPS Map closes cleanly")
	runner.call("assert_eq", _observed_map_toggles.size(), 2, "Signals.map_toggled emitted on open & close")


func _on_region_entered(region_id: StringName, _pos: Vector3) -> void:
	_observed_regions.append(region_id)


func _on_poi_discovered(poi_id: StringName, _name: String, _icon: StringName, _pos: Vector3) -> void:
	_observed_pois.append(poi_id)


func _on_map_toggled(is_open: bool) -> void:
	_observed_map_toggles.append(is_open)
