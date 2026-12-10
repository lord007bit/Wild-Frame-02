extends RefCounted
## Stage 6 — Immersion: Day-Night, Weather, Audio & Polish test suite
## (`PLAN.md` §4, §7, §8.3, §10, §13 Stage 6, §23). Verifies:
## 1. All 10 rigged `.glb` hero species, exact animation clip playback (incl. avian
##    soar/flight & duck swim), and all 10 Field Guide silhouette SVGs.
## 2. Continuous 24-hour solar/lunar ephemeris, 8 retained `4K` `.hdr` panoramas,
##    and 4 calibrated `256x16` 3D color-grading LUTs (`ImageTexture3D` blending).
## 3. All 6 weather states (`clear`, `overcast`, `fog`, `rain`, `wind`, `storm`),
##    lightning/thunder delay, and gameplay coupling (perception, avian perching,
##    camera EV/Kelvin, handheld vs tripod wind buffeting).
## 4. Upgraded Gerstner wind-wave + concentric raindrop-ripple water shader &
##    wind-driven foliage shader.
## 5. Multi-stem `AmbientSoundscapeController` (14 `.ogg`s) & 3D spatial
##    `WildlifeAudioController` (36 `.wav`s, 5 bird landmarks, graceful missing-cue skip).
## 6. Full `Stage6ImmersionMain` sanctuary boot, clock/weather persistence, & clean teardown.

const TEST_SAVE_DIR: String = "user://test_saves_stage6"


func run(runner: SceneTree) -> void:
	_cleanup_test_save_dir()
	_test_ten_rigged_species_animations_and_svgs(runner)
	_test_luts_hdris_and_day_night_ephemeris(runner)
	_test_six_weathers_lightning_and_gameplay_coupling(runner)
	_test_water_and_foliage_wind_shaders(runner)
	_test_ambient_soundscape_and_3d_wildlife_audio(runner)
	await _test_stage6_full_main_and_save_roundtrip(runner)
	_cleanup_test_save_dir()
	_restore_clock_defaults()


func _test_ten_rigged_species_animations_and_svgs(runner: SceneTree) -> void:
	runner.assert_eq(SpeciesCatalog.ALL_SPECIES_IDS.size(), 18, "Catalog defines all 18 hero species (10 Stage 6 + 8 Stage 7)")
	runner.assert_eq(SpeciesCatalog.RIGGED_GLB_SPECIES_IDS.size(), 18, "All 18 hero species have rigged GLBs")

	for sp_id: StringName in SpeciesCatalog.ALL_SPECIES_IDS:
		var svg_path: String = str(FieldGuidePanel.SILHOUETTE_PATHS.get(sp_id, ""))
		runner.assert_true(ResourceLoader.exists(svg_path), "%s silhouette SVG exists" % String(sp_id))
		var svg_tex: Texture2D = load(svg_path) as Texture2D
		runner.assert_true(svg_tex != null, "%s silhouette SVG loads as Texture2D" % String(sp_id))

		var sp: SpeciesResource = SpeciesCatalog.create_species_resource(sp_id)
		runner.assert_true(sp.has_rigged_glb, "%s marked has_rigged_glb" % String(sp_id))
		var rig: Dictionary = CreatureRigBuilder.build_visual_rig(sp)
		var root_node: Node3D = rig["root"] as Node3D
		runner.assert_true(bool(rig["is_glb_rig"]), "%s instantiates rigged GLB" % String(sp_id))
		runner.assert_true(rig["anim_player"] is AnimationPlayer, "%s has AnimationPlayer" % String(sp_id))
		runner.assert_true(rig["skeleton"] is Skeleton3D, "%s has Skeleton3D" % String(sp_id))

		runner.root.add_child(root_node)
		for tag: StringName in [&"idle", &"walk", &"graze", &"drink", &"vigilance", &"flee"]:
			var spd: float = 1.5 if tag == &"walk" else (7.5 if tag == &"flee" else 0.0)
			CreatureRigBuilder.animate_rig(rig, 0.08, spd, tag, false, false)
			runner.assert_true(not String(rig["active_clip"]).is_empty(), "%s plays clip for %s" % [String(sp_id), String(tag)])

		if sp_id == &"white_tailed_eagle":
			CreatureRigBuilder.animate_rig(rig, 0.08, 6.5, &"roam", true, false)
			runner.assert_eq(String(rig["active_clip"]), "Soar", "White-tailed Eagle plays Soar when airborne")
		elif sp_id == &"mallard":
			CreatureRigBuilder.animate_rig(rig, 0.08, 0.6, &"roam", false, true)
			runner.assert_eq(String(rig["active_clip"]), "swim", "Mallard plays swim clip on water")
		elif sp_id == &"wild_boar":
			CreatureRigBuilder.animate_rig(rig, 0.08, 0.3, &"graze", false, false)
			runner.assert_eq(String(rig["active_clip"]), "Rooting", "Wild Boar plays Rooting clip while foraging")

		runner.root.remove_child(root_node)
		root_node.free()


func _test_luts_hdris_and_day_night_ephemeris(runner: SceneTree) -> void:
	for key_v: Variant in DayNightWeatherDirector.HDRI_PATHS.keys():
		var h_path: String = str(DayNightWeatherDirector.HDRI_PATHS[key_v])
		runner.assert_true(DayNightWeatherDirector.hdri_file_exists(h_path), "HDRI panorama exists: %s" % String(key_v))
		runner.assert_true(ResourceLoader.exists(h_path), "HDRI panorama is an imported resource that exports pack: %s" % String(key_v))
		var sky_tex: Texture2D = load(h_path) as Texture2D
		runner.assert_true(sky_tex != null and sky_tex.get_width() == 2048, "HDRI panorama loads as a 2K texture: %s" % String(key_v))

	var lut_lib := ColorGradingLutLibrary.new()
	runner.assert_eq(lut_lib.load_all_strips(), 4, "ColorGradingLutLibrary loads all 4 256x16 LUT strips")
	var mid_in := Color(0.50, 0.50, 0.50, 1.0)
	var tex_gold: ImageTexture3D = lut_lib.update_blended_lut_3d(
		ColorGradingLutLibrary.LUT_GOLDEN_HOUR, ColorGradingLutLibrary.LUT_GOLDEN_HOUR, 1.0
	)
	runner.assert_true(tex_gold != null and tex_gold.get_depth() == 16, "Builds 16x16x16 ImageTexture3D")
	var col_gold: Color = lut_lib.sample_blended_color(mid_in)
	lut_lib.update_blended_lut_3d(ColorGradingLutLibrary.LUT_COOL_TWILIGHT, ColorGradingLutLibrary.LUT_COOL_TWILIGHT, 1.0)
	var col_twi: Color = lut_lib.sample_blended_color(mid_in)
	runner.assert_true(col_gold.r > col_twi.r and col_twi.b > col_gold.b, "Golden hour LUT warms R while twilight LUT cools B")
	lut_lib.clear()

	var host := Node3D.new()
	var sun := DirectionalLight3D.new()
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.sky = sky
	env_node.environment = env
	var director := DayNightWeatherDirector.new()
	host.add_child(sun)
	host.add_child(env_node)
	host.add_child(director)
	runner.root.add_child(host)
	director.setup_director(sun, env_node)
	director.transition_weather(&"clear", 0.0, true)

	GameClock.set_time_hours(12.2)
	director.evaluate_immediate(0.0)
	var noon_sun_e: float = sun.light_energy
	var noon_moon_e: float = director.moon_light.light_energy
	runner.assert_true(noon_sun_e > 1.05, "Solar noon sun energy > 1.05")
	runner.assert_approx(noon_moon_e, 0.0, 0.02, "Moon energy ~0 at solar noon")
	runner.assert_eq(director.active_hdri_key, &"day_clear", "Noon clear selects day_clear HDRI")

	GameClock.set_time_hours(0.5)
	director.evaluate_immediate(0.0)
	runner.assert_approx(sun.light_energy, 0.0, 0.02, "Midnight sun energy drops to 0")
	runner.assert_true(director.moon_light.light_energy > 0.10, "Midnight moon fill light active")
	runner.assert_eq(director.active_hdri_key, &"night_clear", "Midnight selects night_clear HDRI")
	runner.assert_true(env.adjustment_enabled and env.adjustment_color_correction != null, "3D LUT grading active on Environment")

	runner.root.remove_child(host)
	host.free()


func _test_six_weathers_lightning_and_gameplay_coupling(runner: SceneTree) -> void:
	var host := Node3D.new()
	var sun := DirectionalLight3D.new()
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.sky = sky
	env_node.environment = env
	var director := DayNightWeatherDirector.new()
	host.add_child(sun)
	host.add_child(env_node)
	host.add_child(director)
	runner.root.add_child(host)
	GameClock.set_time_hours(10.0)
	director.setup_director(sun, env_node)

	director.transition_weather(&"clear", 0.0, true)
	var clear_fog: float = env.fog_density
	var clear_ev: float = CameraOpticsMath.compute_scene_ev100(10.0, &"clear", 0.0)

	director.transition_weather(&"fog", 0.85, true)
	runner.assert_true(env.fog_density > clear_fog * 4.0, "Fog weather raises fog_density > 4x")
	runner.assert_eq(director.active_hdri_key, &"dawn_mist", "Daytime fog selects misty_pines HDRI")

	director.transition_weather(&"wind", 0.80, true)
	runner.assert_true(GameClock.wind_speed_mps > 9.0, "Wind weather raises wind speed > 9 m/s")
	var cam_rig := PlayerCameraRig.new()
	var sway_hand: Vector2 = cam_rig.compute_wind_buffet_deg(1.3, 400.0, false)
	var sway_tripod: Vector2 = cam_rig.compute_wind_buffet_deg(1.3, 400.0, true)
	runner.assert_true(sway_hand.length() > 0.05, "High wind buffets handheld 400mm telephoto")
	runner.assert_true(sway_tripod.length() < sway_hand.length() * 0.12, "Tripod dampens wind buffeting by >88%")
	cam_rig.free()

	director.transition_weather(&"storm", 0.90, true)
	var storm_ev: float = CameraOpticsMath.compute_scene_ev100(10.0, &"storm", 0.90)
	runner.assert_true(storm_ev < clear_ev - 2.0, "Storm drops scene EV100 by >2 stops")
	runner.assert_eq(CameraOpticsMath.estimate_scene_kelvin(10.0, &"storm"), 6800, "Storm shifts scene Kelvin to 6800K")

	var eagle_storm_mod: float = SpeciesCatalog.weather_activity_modifier(&"white_tailed_eagle", &"storm", 0.9)
	var eagle_wind_mod: float = SpeciesCatalog.weather_activity_modifier(&"white_tailed_eagle", &"wind", 0.8)
	runner.assert_true(eagle_wind_mod > 1.10 and eagle_storm_mod < 0.40, "Eagle soars in wind and shelters in storm")

	var thunder_box: Array[int] = [0]
	var cb: Callable = func(_i: float, _d: float) -> void: thunder_box[0] += 1
	Signals.thunder_triggered.connect(cb)
	director.trigger_storm_lightning(0.95, 0.3)
	runner.assert_true(director.lightning_flash_energy > 0.8, "Lightning flash spikes sky energy")
	director.evaluate_immediate(1.2)
	runner.assert_eq(thunder_box[0], 1, "Delayed thunder_triggered signal fires after acoustic travel time")
	Signals.thunder_triggered.disconnect(cb)

	runner.root.remove_child(host)
	host.free()


func _test_water_and_foliage_wind_shaders(runner: SceneTree) -> void:
	var water_sh: Shader = load("res://world/water/reserve_water.gdshader") as Shader
	var foliage_sh: Shader = load("res://world/vegetation/foliage_wind.gdshader") as Shader
	runner.assert_true(water_sh != null, "Upgraded reserve_water.gdshader compiles cleanly")
	runner.assert_true(foliage_sh != null, "foliage_wind.gdshader compiles cleanly")

	var water_sys := ReserveWaterSystem.new()
	runner.root.add_child(water_sys)
	water_sys.build_water_bodies()
	var st_calm: Dictionary = water_sys.get_water_shader_state()
	runner.assert_eq(int(st_calm["material_count"]), 3, "ReserveWaterSystem binds ShaderMaterial to lake, marsh, and river")

	GameClock.set_wind(Vector2(0.0, -1.0), 12.4)
	GameClock.set_weather(&"storm", 0.85)
	var st_storm: Dictionary = water_sys.get_water_shader_state()
	runner.assert_approx(float(st_storm["wind_speed_mps"]), 12.4, 0.05, "Water shader receives storm wind speed")
	runner.assert_true(float(st_storm["rain_intensity"]) > 0.80, "Water shader activates concentric raindrop ripples in storm")
	var lake_mat: ShaderMaterial = water_sys.lake_mesh.material_override as ShaderMaterial
	runner.assert_approx(float(lake_mat.get_shader_parameter("rain_intensity")), float(st_storm["rain_intensity"]), 0.01, "MirrorLake material rain_intensity synced")

	runner.root.remove_child(water_sys)
	water_sys.free()


func _test_ambient_soundscape_and_3d_wildlife_audio(runner: SceneTree) -> void:
	var amb := AmbientSoundscapeController.new()
	var w_audio := WildlifeAudioController.new()
	runner.root.add_child(amb)
	runner.root.add_child(w_audio)

	var snap0: Dictionary = amb.get_mix_snapshot()
	runner.assert_eq(int(snap0["loaded_loop_count"]), 14, "AmbientSoundscapeController loads all 14 48kHz OGG loops (13 + Stage 9 camp hearth)")
	runner.assert_true(bool(snap0["has_thunder_stream"]), "AmbientSoundscapeController loads distant thunder OGG")

	GameClock.set_time_hours(6.2)
	GameClock.set_weather(&"clear", 0.0)
	Signals.player_heading_changed.emit(0.0, Vector3(0.0, 20.0, 0.0))
	amb.evaluate_mix_targets(true)
	runner.assert_eq((amb.active_stems["circadian"] as StringName), &"dawn_chorus", "Dawn woodland plays dawn chorus stem")
	runner.assert_approx(float(amb.target_gains["rain"]), 0.0, 0.001, "Rain stem muted in clear weather")

	# Move near Mirror Lake shoreline at night during rain
	GameClock.set_time_hours(23.0)
	GameClock.set_weather(&"rain", 0.80)
	Signals.player_heading_changed.emit(45.0, Vector3(835.0, 15.0, -980.0))
	amb.evaluate_mix_targets(true)
	runner.assert_eq((amb.active_stems["circadian"] as StringName), &"night_crickets", "Night switches circadian stem to crickets")
	runner.assert_eq((amb.active_stems["water"] as StringName), &"lakeshore_lap", "Mirror Lake shoreline activates lakeshore lapping")
	runner.assert_true(float(amb.target_gains["water"]) > 0.35, "Lakeshore water gain rises near shore")
	runner.assert_true(float(amb.target_gains["rain"]) > 0.55, "Rain stem rises during rain")
	Signals.thunder_triggered.emit(0.85, 0.0)
	runner.assert_eq(amb.thunder_play_count, 1, "Thunder one-shot triggers on Signals.thunder_triggered")

	# Verify WildlifeAudioController 54 clips (36 Stage 6 + 15 Stage 7 + 3 Stage 9) + graceful missing-cue handling + 5 landmarks
	runner.assert_eq(w_audio.get_loaded_clip_count(), 54, "WildlifeAudioController loads all 54 curated WAVs")
	w_audio.observer_pos = Vector3(0.0, 18.0, 0.0)
	runner.assert_true(w_audio.play_species_cue_3d(&"red_deer", &"call", Vector3(12.0, 18.0, -15.0), 0.85), "Red Deer stag bellow plays")
	runner.assert_true(w_audio.play_species_cue_3d(&"wild_boar", &"alarm", Vector3(8.0, 18.0, -10.0), 0.80), "Wild Boar snort plays")
	runner.assert_true(w_audio.play_species_cue_3d(&"mallard", &"call", Vector3(10.0, 14.0, -12.0), 0.75), "Mallard drake quack plays")
	runner.assert_true(w_audio.play_species_cue_3d(&"white_tailed_eagle", &"call", Vector3(15.0, 32.0, -20.0), 0.90), "White-tailed Eagle call plays")

	# Cues a species has no clip for (fox wingbeats, robin water) must skip cleanly with zero errors
	var prev_skips: int = w_audio.skipped_missing_cue_count
	runner.assert_true(not w_audio.play_species_cue_3d(&"red_fox", &"wingbeats", Vector3(5.0, 18.0, -5.0), 0.7), "Missing fox wingbeat cue gracefully returns false")
	runner.assert_true(not w_audio.play_species_cue_3d(&"european_robin", &"water", Vector3(5.0, 18.0, -5.0), 0.7), "Missing robin water cue gracefully returns false")
	runner.assert_eq(w_audio.skipped_missing_cue_count, prev_skips + 2, "Graceful missing-cue counter tracks skipped cues")

	for lm_def: Dictionary in WildlifeAudioController.LANDMARK_DEFINITIONS:
		runner.assert_true(w_audio.trigger_landmark_by_id(lm_def["id"] as StringName), "Triggers 3D bird landmark: %s" % String(lm_def["id"]))
	runner.assert_eq(w_audio.landmark_trigger_count, 5, "All 5 3D bird acoustic landmarks trigger cleanly")

	runner.root.remove_child(amb)
	runner.root.remove_child(w_audio)
	amb.free()
	w_audio.free()


func _test_stage6_full_main_and_save_roundtrip(runner: SceneTree) -> void:
	_restore_clock_defaults()
	var packed: PackedScene = load("res://core/bootstrap/stage6_immersion_main.tscn") as PackedScene
	runner.assert_true(packed != null, "stage6_immersion_main.tscn loads cleanly")
	var main_node: Stage6ImmersionMain = packed.instantiate() as Stage6ImmersionMain
	runner.root.add_child(main_node)
	main_node.save_manager.configure(TEST_SAVE_DIR)
	await runner.physics_frame
	await runner.physics_frame

	runner.assert_true(main_node.reserve_world.atmosphere_director != null, "Stage6ImmersionMain wires DayNightWeatherDirector")
	runner.assert_true(main_node.ambient_soundscape != null, "Stage6ImmersionMain wires AmbientSoundscapeController")
	runner.assert_true(main_node.wildlife_audio != null, "Stage6ImmersionMain wires WildlifeAudioController")
	runner.assert_eq(main_node.tracking_spawner.spawned_clues.size(), 18, "TrackingClueSpawner places clues across all 18 species")

	main_node.advance_field_rest_hours(12.0)
	main_node.reserve_world.atmosphere_director.transition_weather(&"rain", 0.74, true)
	runner.assert_true(main_node.hud.displayed_atmosphere_text.contains("Rain"), "HUD atmosphere pill reflects Rain weather")
	runner.assert_true(main_node.save_game_to_slot(&"stage6_slot"), "Saves Stage 6 state atomically")

	main_node.advance_field_rest_hours(5.0)
	main_node.reserve_world.atmosphere_director.transition_weather(&"clear", 0.0, true)
	runner.assert_true(main_node.load_game_from_slot(&"stage6_slot"), "Reloads Stage 6 state from slot")
	runner.assert_eq(GameClock.weather_id, &"rain", "Restores Rain weather across save/load")
	runner.assert_approx(GameClock.hour_24, 18.5, 0.15, "Restores 18:30 dusk clock across save/load")

	main_node.shutdown_cleanly()
	runner.root.remove_child(main_node)
	main_node.free()
	await runner.process_frame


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


func _restore_clock_defaults() -> void:
	if GameClock != null:
		GameClock.set_time_hours(6.5)
		GameClock.set_weather(&"clear", 0.0)
		GameClock.set_wind(Vector2(0.948683, 0.316228), 3.2)
		GameClock.wind_gust_mps = 0.25
