extends RefCounted
## Stage 8 Content Expansion verification suite (PLAN.md §13 Stage 8). Covers:
## 1. Content catalogs: 25 assignments, 17 upgrades (fieldcraft tier), 6 ranks, 6 rare
##    encounters, 7 secrets, star floors, valid phase/weather ids and species.
## 2. World: 6 terrain layers incl. CC0 forest moss, secret-site dressing, parking clearance.
## 3. Drivable cruiser kinematics + procedural frog hop / woodpecker perch helpers.
## 4. Settings, save summaries and the front-end screens (splash, title, menu, loading,
##    intermission, pause) built headless with their pure helpers.
## 5. Full `Stage8ContentMain` boot: launch request, drive/exit, intermission fast
##    travel, secrets & rare encounters, content + vehicle save round-trip.

const TEST_SAVE_DIR: String = "user://test_saves_stage8"


func run(runner: SceneTree) -> void:
	_cleanup_test_save_dir()
	_test_catalogs(runner)
	_test_world_content(runner)
	_test_cruiser_kinematics(runner)
	_test_cruiser_world_rules(runner)
	_test_procedural_rig_states(runner)
	_test_settings(runner)
	_test_save_summaries(runner)
	await _test_frontend_screens(runner)
	await _test_stage8_main(runner)
	_cleanup_test_save_dir()


# Fence, wading depth and grade rules against injected terrain (no obstacle ray off-tree).
func _test_cruiser_world_rules(runner: SceneTree) -> void:
	var jeep: SafariCruiserVehicle = SafariCruiserVehicle.new()
	var fwd: Vector3 = Vector3(1.0, 0.0, 0.0)
	jeep.height_sampler = func(_x: float, _z: float) -> float: return 20.0
	runner.assert_eq(jeep.check_blocked(Vector3.ZERO, Vector3(1.0, 0.0, 0.0), fwd), "", "Flat dry ground is drivable")
	var lim: float = ReserveLayout.WORLD_HALF_EXTENT_M - SafariCruiserVehicle.FENCE_MARGIN_M
	runner.assert_true(jeep.check_blocked(Vector3(lim - 1.0, 0.0, 0.0), Vector3(lim + 1.0, 0.0, 0.0), fwd).contains("fence"), "The reserve fence stops the jeep")
	var shallow: float = ReserveLayout.WATER_LEVEL_Y - SafariCruiserVehicle.MAX_WADE_DEPTH_M * 0.5
	jeep.height_sampler = func(_x: float, _z: float) -> float: return shallow
	runner.assert_eq(jeep.check_blocked(Vector3.ZERO, Vector3(1.0, 0.0, 0.0), fwd), "", "The jeep fords shallow water")
	jeep.height_sampler = func(_x: float, _z: float) -> float: return ReserveLayout.WATER_LEVEL_Y - 1.0
	runner.assert_true(jeep.check_blocked(Vector3.ZERO, Vector3(1.0, 0.0, 0.0), fwd).contains("deep"), "Deep water stops the jeep")
	jeep.height_sampler = func(x: float, _z: float) -> float: return 20.0 + x * (SafariCruiserVehicle.MAX_GRADE + 0.2)
	runner.assert_true(jeep.check_blocked(Vector3.ZERO, Vector3(1.0, 0.0, 0.0), fwd).contains("steep"), "A grade over the limit stops the jeep")
	runner.assert_eq(jeep.check_blocked(Vector3(1.0, 0.0, 0.0), Vector3.ZERO, -fwd), "", "The same slope is fine going downhill")
	jeep.free()


# --- 1. Catalogs ----------------------------------------------------------------------

func _test_catalogs(runner: SceneTree) -> void:
	runner.assert_eq(AssignmentCatalog.ORDERED_IDS.size(), 25, "25 assignments")
	runner.assert_eq(UpgradeCatalog.ORDERED_ITEM_IDS.size(), 17, "17 upgrade items")
	runner.assert_eq(UpgradeCatalog.RANK_THRESHOLDS.size(), 6, "6 photographer ranks")
	for aid: StringName in AssignmentCatalog.ORDERED_IDS:
		runner.assert_true(AssignmentCatalog.DEFINITIONS.has(aid), "Assignment %s has a definition" % String(aid))
	runner.assert_eq(float(AssignmentCatalog.STAR_SCORE_FLOOR[4]), 74.0, "4-star floor is 74")
	var fieldcraft: int = 0
	for iid: StringName in UpgradeCatalog.ORDERED_ITEM_IDS:
		runner.assert_true(UpgradeCatalog.ITEMS.has(iid), "Upgrade %s has a definition" % String(iid))
		if UpgradeCatalog.get_item(iid).get("category", &"") == UpgradeCatalog.CATEGORY_FIELDCRAFT:
			fieldcraft += 1
	runner.assert_true(fieldcraft >= 3, "Fieldcraft tier has passive kit (%d)" % fieldcraft)
	var base: Dictionary = UpgradeCatalog.compute_field_modifiers(UpgradeCatalog.STARTER_UNLOCKED_IDS, &"guide_tier_1")
	runner.assert_approx(float(base["sight_mult"]), 1.0, 0.0001, "Starter kit has neutral sight")
	var all_owned: Array[StringName] = UpgradeCatalog.ORDERED_ITEM_IDS.duplicate()
	var full: Dictionary = UpgradeCatalog.compute_field_modifiers(all_owned, &"guide_tier_3")
	runner.assert_true(float(full["sight_mult"]) < 1.0 and float(full["scent_mult"]) < 1.0, "Fieldcraft lowers sight & scent detection")
	runner.assert_true(bool(full["rare_hints"]), "Guide tier 3 grants rare-encounter radio hints")

	runner.assert_eq(RareEncounterCatalog.ORDERED_IDS.size(), 6, "6 rare encounters")
	var phases: Array[StringName] = [&"dawn", &"day", &"dusk", &"night"]
	var weathers: Array[StringName] = [&"clear", &"overcast", &"fog", &"rain", &"wind", &"storm"]
	for eid: StringName in RareEncounterCatalog.ORDERED_IDS:
		var def: Dictionary = RareEncounterCatalog.get_definition(eid)
		runner.assert_true(SpeciesCatalog.ALL_SPECIES_IDS.has(def["species_id"]), "%s uses a real species" % String(eid))
		runner.assert_true(PoiCatalog.has_poi(def["poi_id"] as StringName), "%s is anchored to a landmark" % String(eid))
		for p_v: Variant in def["phases"] as Array:
			runner.assert_true(phases.has(p_v), "%s phase %s matches GameClock" % [String(eid), str(p_v)])
		for w_v: Variant in def["weathers"] as Array:
			runner.assert_true(weathers.has(w_v), "%s weather %s matches the weather director" % [String(eid), str(w_v)])
	runner.assert_true(RareEncounterCatalog.conditions_met(&"rare_monarch_stag", &"dawn", &"rain"), "Monarch stag appears at dawn in any weather")
	runner.assert_true(not RareEncounterCatalog.conditions_met(&"rare_monarch_stag", &"day", &"clear"), "Monarch stag never appears at midday")

	runner.assert_eq(SecretCatalog.ORDERED_IDS.size(), 7, "7 secret sites")
	var none: Array[StringName] = []
	var first_xz: Vector2 = SecretCatalog.get_definition(SecretCatalog.ORDERED_IDS[0])["xz"] as Vector2
	var near: Dictionary = SecretCatalog.nearest_undiscovered(first_xz + Vector2(3.0, 0.0), none)
	runner.assert_eq(near.get("id", &"") as StringName, SecretCatalog.ORDERED_IDS[0], "nearest_undiscovered finds the closest site")
	runner.assert_true(float(near.get("distance_m", 999.0)) < 4.0, "nearest_undiscovered reports the distance")


# --- 2. World -----------------------------------------------------------------------

func _test_world_content(runner: SceneTree) -> void:
	runner.assert_eq(ReserveLayout.TEXTURE_LAYER_COUNT, 6, "Terrain has 6 texture layers")
	runner.assert_eq(ReserveLayout.TEX_FOREST_MOSS, 5, "Forest moss is terrain layer 5")
	for f: String in ["res://world/textures/5_forest_moss_albedo_height.png", "res://world/textures/5_forest_moss_normal_rough.png",
			"res://world/props/textures/birch_bark_albedo.jpg", "res://world/props/textures/forest_moss_albedo.jpg"]:
		runner.assert_true(ResourceLoader.exists(f), "Stage 8 texture imported: %s" % f.get_file())
	var dressing := SecretSiteDressing.new()
	runner.root.add_child(dressing)
	dressing.build_all(func(_x: float, _z: float) -> float: return 20.0)
	runner.assert_true(dressing.get_child_count() >= SecretCatalog.ORDERED_IDS.size(), "Every secret site is dressed (%d nodes)" % dressing.get_child_count())
	runner.root.remove_child(dressing)
	dressing.free()
	# The cruiser must never park inside a secret site's dressing radius.
	for pid: StringName in PoiCatalog.ALL_IDS:
		var park: Transform3D = SafariCruiserVehicle.compute_parking_transform(pid, 0.0)
		var pxz := Vector2(park.origin.x, park.origin.z)
		for sid: StringName in SecretCatalog.ORDERED_IDS:
			var sxz: Vector2 = SecretCatalog.get_definition(sid)["xz"] as Vector2
			runner.assert_true(pxz.distance_to(sxz) > 30.0, "Parking at %s clears secret %s" % [String(pid), String(sid)])


# --- 3. Cruiser ---------------------------------------------------------------------

func _test_cruiser_kinematics(runner: SceneTree) -> void:
	var st: Dictionary = {"speed": 0.0, "steer": 0.0, "yaw": 0.0}
	for i: int in range(60):
		st = SafariCruiserVehicle.step_kinematics(st, {"throttle": 1.0}, 1.0 / 60.0)
	runner.assert_approx(float(st["speed"]), SafariCruiserVehicle.ACCEL_MPS2, 0.05, "Throttle accelerates at ACCEL_MPS2")
	for i: int in range(600):
		st = SafariCruiserVehicle.step_kinematics(st, {"throttle": 1.0}, 1.0 / 60.0)
	runner.assert_approx(float(st["speed"]), SafariCruiserVehicle.MAX_FORWARD_MPS, 0.001, "Top speed is capped")
	var turned: Dictionary = st
	for i: int in range(30):
		turned = SafariCruiserVehicle.step_kinematics(turned, {"throttle": 1.0, "steer": 1.0}, 1.0 / 60.0)
	runner.assert_true(float(turned["yaw"]) < 0.0, "Steering right turns clockwise (negative yaw)")
	var stopped: Dictionary = st
	for i: int in range(120):
		stopped = SafariCruiserVehicle.step_kinematics(stopped, {"handbrake": true}, 1.0 / 60.0)
	runner.assert_approx(float(stopped["speed"]), 0.0, 0.001, "Handbrake stops the jeep")
	var rev: Dictionary = {"speed": 0.0, "steer": 0.0, "yaw": 0.0}
	for i: int in range(900):
		rev = SafariCruiserVehicle.step_kinematics(rev, {"throttle": -1.0}, 1.0 / 60.0)
	runner.assert_approx(float(rev["speed"]), -SafariCruiserVehicle.MAX_REVERSE_MPS, 0.001, "Reverse speed is capped")
	var fwd: Vector3 = SafariCruiserVehicle.forward_from_yaw(0.0)
	runner.assert_true(fwd.is_equal_approx(Vector3(0, 0, -1)), "Yaw 0 faces -Z")
	var inp: Dictionary = Stage8ContentMain.read_drive_input(true, false, false, true, false)
	runner.assert_eq(float(inp["throttle"]), 1.0, "W maps to full throttle")
	runner.assert_eq(float(inp["steer"]), 1.0, "D maps to steer right")
	runner.assert_eq(PlayerHud.format_drive_readout(10.0), "Cruiser   36 km/h  D", "HUD speed readout in km/h")
	runner.assert_true(PlayerHud.format_drive_readout(-2.0).ends_with("R"), "HUD shows R when reversing")


func _test_procedural_rig_states(runner: SceneTree) -> void:
	var takeoff: Dictionary = CreatureRigBuilder.frog_hop_pose(0.0, 0.36)
	var apex: Dictionary = CreatureRigBuilder.frog_hop_pose(CreatureRigBuilder.FROG_AIR_FRACTION * 0.5, 0.36)
	var rest: Dictionary = CreatureRigBuilder.frog_hop_pose(0.9, 0.36)
	runner.assert_true(bool(apex["airborne"]) and float(apex["height"]) > float(takeoff["height"]), "Frog hop rises to an apex")
	runner.assert_true(not bool(rest["airborne"]) and float(rest["height"]) == 0.0, "Frog rests on the ground between hops")
	runner.assert_true(float(apex["kick"]) > 0.5, "Frog thighs kick mid-hop")
	var peck: float = 0.0
	for i: int in range(40):
		peck = maxf(peck, CreatureRigBuilder.woodpecker_head_pitch(i * 0.02, &"stalk_forage"))
	runner.assert_true(peck > 0.3, "Woodpecker drums while foraging (%.2f rad)" % peck)
	runner.assert_true(CreatureRigBuilder.woodpecker_head_pitch(1.0, &"vigilance") < 0.0, "Woodpecker lifts its head when alert")


# --- 4. Settings, saves, screens ----------------------------------------------------

func _test_settings(runner: SceneTree) -> void:
	runner.assert_eq(GameSettings.clamp_value("field_of_view", 200.0), 95.0, "FOV clamps to its maximum")
	runner.assert_eq(GameSettings.clamp_value("quality", 9), 3, "Quality clamps to Ultra")
	runner.assert_eq(GameSettings.clamp_value("vsync", 0), false, "Toggles coerce to bool")
	var prev_sens: Variant = GameSettings.get_value("look_sensitivity")
	var prev_fov: Variant = GameSettings.get_value("field_of_view")
	GameSettings.set_value("look_sensitivity", 2.0)
	runner.assert_approx(AppConfig.mouse_sensitivity, GameSettings.BASE_MOUSE_SENSITIVITY * 2.0, 1e-6, "Look sensitivity drives AppConfig")
	GameSettings.set_value("field_of_view", 80.0)
	runner.assert_approx(AppConfig.base_fov_deg, 80.0, 0.001, "FOV setting drives AppConfig")
	GameSettings.set_value("sfx_volume", 0.5)
	var idx: int = AudioServer.get_bus_index(&"SFX")
	runner.assert_approx(AudioServer.get_bus_volume_db(idx), linear_to_db(0.5), 0.01, "Effects volume drives the SFX bus")
	GameSettings.set_value("look_sensitivity", prev_sens)
	GameSettings.set_value("field_of_view", prev_fov)
	GameSettings.set_value("sfx_volume", 0.9)
	runner.assert_eq(FrontendSettingsPanel.format_value("field_of_view", 68.0), "68°", "FOV formats in degrees")
	runner.assert_eq(FrontendSettingsPanel.format_value("music_volume", 0.7), "70%", "Volumes format as percent")


func _test_save_summaries(runner: SceneTree) -> void:
	var payload: Dictionary = SaveSchemaMigrator.create_default_v1_payload()
	(payload["world_clock"] as Dictionary)["hour_24"] = 19.25
	(payload["content"] as Dictionary)["expedition_day"] = 3
	(payload["progression"] as Dictionary)["reputation"] = 150
	var card: Dictionary = SceneDirector.describe_payload(payload)
	runner.assert_eq(str(card["clock"]), "19:15", "Save card shows the field clock")
	runner.assert_eq(str(card["phase"]), "dusk", "Save card shows the light phase")
	runner.assert_eq(int(card["day"]), 3, "Save card shows the expedition day")
	runner.assert_true(not str(card["location"]).is_empty(), "Save card names the nearest landmark")
	runner.assert_eq(str(card["rank"]), UpgradeCatalog.compute_rank_title(150), "Save card shows the rank")
	runner.assert_eq(FrontendSavesPanel.format_saved_at("2026-12-05T08:41:13"), "05 Dec 2026 · 08:41", "Save timestamp formats for humans")
	var sm := SaveManager.new()
	sm.configure(TEST_SAVE_DIR)
	runner.assert_true(sm.save_payload_atomic(payload, &"peek_slot"), "Writes a slot to peek")
	var loads: Array[int] = [0]
	var cb := func(_s: StringName, _v: int) -> void: loads[0] += 1
	Signals.load_completed.connect(cb)
	var peek: Dictionary = sm.peek_payload(&"peek_slot")
	Signals.load_completed.disconnect(cb)
	runner.assert_true(bool(peek["ok"]), "peek_payload reads a verified slot")
	runner.assert_eq(loads[0], 0, "Peeking a slot for the menu never fires load_completed")


func _test_frontend_screens(runner: SceneTree) -> void:
	var host := Control.new()
	host.size = Vector2(1920, 1080)
	runner.root.add_child(host)
	var splash := SplashScreen.new()
	var title := TitleScreen.new()
	var menu := MainMenuScreen.new()
	var loading := LoadingScreen.new()
	for c: Control in [splash, title, menu, loading]:
		host.add_child(c)
	await runner.process_frame
	runner.assert_true(splash.get_child_count() > 3, "Splash screen builds its iris plate and wordmark")
	runner.assert_true(title.plate_to_screen(TitleScreen.SUBJECT_RECT.get_center()).x > 960.0, "Title reticle tracks the moose on the right")
	runner.assert_eq(menu._entries.size(), 9, "Main menu has the eight custom sections plus Controls")
	runner.assert_true(not menu.section_ids().has(&"credits") and not menu.section_ids().has(&"notes"), "Field notes & credits section is gone from the menu")
	runner.assert_eq(menu.section_ids()[0], &"continue", "Continue is the first journal entry")
	runner.assert_eq(menu.section_ids()[menu.section_ids().size() - 1], &"quit", "Exit is the last journal entry")
	runner.assert_eq(MainMenuScreen.print_caption_lines({}).size(), 1, "Last-frame print has an empty-state caption")
	var cap: Array[Dictionary] = MainMenuScreen.print_caption_lines({"subject": {"species_id": "red_fox"}, "star_rating": 4, "total_score": 81})
	runner.assert_true(str(cap[0]["text"]).begins_with("Red Fox"), "Last-frame print names the species")
	runner.assert_true(str(cap[0]["text"]).contains("★★★★☆"), "Last-frame print shows its star rating")
	await _test_frontend_journal(runner, host, menu)
	var fov_before: Variant = GameSettings.get_value("field_of_view")
	GameSettings.set_value("field_of_view", 80.0)
	runner.assert_true(GameSettings.is_save_pending(), "Settings writes are debounced while a slider moves")
	GameSettings.set_value("field_of_view", fov_before)
	GameSettings.flush_pending_save()
	runner.assert_true(not GameSettings.is_save_pending(), "Closing Settings flushes the pending write")
	runner.assert_eq(GameSettings.master_bus_linear(0.8, true), 0.0, "Mute in background silences the master bus")
	runner.assert_eq(GameSettings.master_bus_linear(0.8, false), 0.8, "Focused window keeps the master volume")
	runner.assert_approx(CameraSystem.capture_exposure_compensation(1.25) * 1.25, 1.0, 0.0001, "Capture camera cancels the display Brightness setting")
	loading.set_progress(0.5)
	loading.set_progress(0.2)
	var shown: float = 0.0
	for i: int in range(200):
		var nxt: float = LoadingScreen.step_shown_progress(shown, 0.5, 1.0 / 60.0)
		if i % 50 == 0:
			runner.assert_true(nxt >= shown, "Loading progress never runs backwards")
		shown = nxt
	runner.assert_true(shown > 0.45 and shown < 0.6, "Loading progress eases to the target (%.2f)" % shown)
	runner.assert_eq(LoadingScreen.step_shown_progress(0.99, 1.0, 1.0), 1.0, "Loading completes at 100%")
	var crop: Rect2 = LoadingScreen.cover_region(Vector2(1280, 960), Vector2(200, 100))
	runner.assert_approx(crop.size.x / crop.size.y, 2.0, 0.001, "Film-strip frames centre-crop without stretching")
	var route: PackedVector2Array = IntermissionScreen.route_polyline(0.3)
	runner.assert_true(route.size() > 10 and route[0].x < route[route.size() - 1].x, "Intermission route runs left to right")
	runner.assert_eq(loading._strip_textures.size(), LoadingScreen.STRIP_FRAMES, "Loading film strip fills all twelve frames")
	var inter := IntermissionScreen.new()
	host.add_child(inter)
	inter.start({"from_name": "Central Ranger Camp", "to_name": "Heron Marsh", "distance_km": 2.4, "minutes": 18, "start_hour": 6.5})
	await runner.process_frame
	runner.assert_true(inter._footer.text.begins_with("EN ROUTE TO HERON MARSH"), "Intermission footer names the real destination")
	runner.assert_true(not inter._footer.text.contains("NEXT RESERVE"), "Intermission never claims a reserve change")
	runner.assert_true(inter._trip_label.text.contains("CENTRAL RANGER CAMP"), "Intermission trip line shows the route")
	inter.queue_free()
	var covered: Array[bool] = [false]
	SceneDirector.play_intermission({"to_name": "Test"}, func() -> void: covered[0] = true)
	runner.assert_true(covered[0], "Headless intermission swaps the world immediately")
	var settings := FrontendSettingsPanel.new()
	var saves := FrontendSavesPanel.new()
	host.add_child(settings)
	host.add_child(saves)
	await runner.process_frame
	runner.assert_true(settings._rows.size() == GameSettings.OPTIONS.size(), "Settings page renders every option")
	runner.assert_eq(settings._cat_buttons.size(), GameSettings.CATEGORIES.size(), "Settings page has one tab per category")
	settings.show_category("graphics")
	runner.assert_eq(settings.current_category(), "graphics", "Settings page switches category")
	for cat: Array in GameSettings.CATEGORIES:
		var cat_id: String = str(cat[0])
		runner.assert_true(not GameSettings.options_in(cat_id).is_empty(), "Settings category %s is not empty" % cat_id)
	runner.root.remove_child(host)
	host.free()
	await runner.process_frame


## Stage 9 front-end: live journal values, section pages and the overlays.
func _test_frontend_journal(runner: SceneTree, host: Control, menu: MainMenuScreen) -> void:
	var now: int = int(Time.get_unix_time_from_datetime_string("2026-12-05T12:00:00"))
	runner.assert_eq(FrontendJournalData.time_ago("2026-12-05T11:59:30", now), "just now", "time_ago: seconds read as just now")
	runner.assert_eq(FrontendJournalData.time_ago("2026-12-05T11:15:00", now), "45 min ago", "time_ago: minutes")
	runner.assert_eq(FrontendJournalData.time_ago("2026-12-05T09:00:00", now), "3h ago", "time_ago: hours")
	runner.assert_eq(FrontendJournalData.time_ago("2026-12-04T09:00:00", now), "yesterday", "time_ago: yesterday")
	runner.assert_eq(FrontendJournalData.time_ago("2026-12-01T12:00:00", now), "4 days ago", "time_ago: days")
	var exif: String = FrontendJournalData.polaroid_exif({"focal_mm": 400.0, "aperture_f": 5.6, "shutter_label": "1/1000", "iso": 800})
	runner.assert_eq(exif, "400mm  ·  f/5.6  ·  1/1000s  ·  ISO 800", "Polaroid EXIF line reads like a contact sheet")
	runner.assert_eq(FrontendJournalData.field_guide_note({}), "0 / %d species logged" % SpeciesCatalog.ALL_SPECIES_IDS.size(), "Field guide note counts from the catalogue")
	var payload: Dictionary = {"progression": {"credits": 500, "reputation": 60, "field_guide": {"entries": {"red_fox": {"discovered": true, "best_stars": 3, "photo_count": 2}}}, "completed_assignments": {}}}
	runner.assert_eq(FrontendJournalData.field_guide_logged(payload), 1, "Field guide counts discovered species")
	runner.assert_eq(FrontendJournalData.species_rows(payload).size(), SpeciesCatalog.ALL_SPECIES_IDS.size(), "Field guide page lists every species")
	runner.assert_eq(FrontendJournalData.gear_rows(payload).size(), UpgradeCatalog.ORDERED_ITEM_IDS.size(), "Equipment page lists every catalogue item")
	runner.assert_true(FrontendJournalData.owned_gear_count(payload) >= UpgradeCatalog.STARTER_UNLOCKED_IDS.size(), "Starter kit always counts as owned")
	runner.assert_eq(FrontendJournalData.assignment_rows(payload).size(), AssignmentCatalog.ORDERED_IDS.size(), "Photography page lists every assignment")
	var noop := func() -> void: pass
	var no_records: Array[Dictionary] = []
	for page: Control in [FrontendPages.photography(payload, noop), FrontendPages.field_guide(payload, noop), FrontendPages.photo_album(no_records, noop), FrontendPages.equipment(payload, noop)]:
		runner.assert_true(page.has_meta(&"focus_target"), "Section page %s exposes a focus target" % page.get_class())
		page.free()
	runner.assert_true(ControlsGuideCard.binding_count() >= 40, "Controls card lists the whole input map (%d)" % ControlsGuideCard.binding_count())
	var card := ControlsGuideCard.new()
	host.add_child(card)
	await runner.process_frame
	card.show_tab(2)
	runner.assert_eq(card.current_tab(), 2, "Controls card switches tabs")
	card.queue_free()
	menu._on_entry(&"controls")
	runner.assert_true(menu.is_overlay_open(), "Menu opens the Controls card as an overlay")
	menu.close_overlay()
	menu._on_entry(&"settings")
	runner.assert_true(menu.is_overlay_open(), "Menu opens Settings as a full-screen overlay")
	menu.close_overlay()
	runner.assert_true(not menu.is_overlay_open(), "Overlay closes back to the menu")
	await runner.process_frame


# --- 5. Stage 8 main ------------------------------------------------------------------

func _test_stage8_main(runner: SceneTree) -> void:
	var packed: PackedScene = load("res://core/bootstrap/stage8_content_main.tscn") as PackedScene
	runner.assert_true(packed != null, "stage8_content_main.tscn loads cleanly")
	SceneDirector._launch_request = {"mode": &"new", "slot_id": &""}
	GameClock.day_index = 4
	var main_node: Stage8ContentMain = packed.instantiate() as Stage8ContentMain
	runner.root.add_child(main_node)
	main_node.save_manager.configure(TEST_SAVE_DIR)
	await runner.physics_frame
	await runner.physics_frame
	runner.assert_eq(GameClock.day_index, 1, "New-expedition launch request resets the expedition day")
	runner.assert_true(main_node.content_director != null and main_node.content_director.progression == main_node.progression_manager, "ContentDirector is wired to progression")
	runner.assert_true(main_node.secret_dressing.get_child_count() > 0, "Secret sites are dressed in the world")
	runner.assert_true(main_node.pause_menu != null, "Pause menu is installed")
	await _check_pause(runner, main_node)
	await _check_driving(runner, main_node)
	_check_fast_travel(runner, main_node)
	_check_fieldcraft_reaches_wildlife(runner, main_node)
	_check_content_and_save(runner, main_node)
	main_node.shutdown_cleanly()
	runner.root.remove_child(main_node)
	main_node.free()
	await runner.process_frame


func _check_pause(runner: SceneTree, main_node: Stage8ContentMain) -> void:
	main_node.pause_menu.open_menu()
	runner.assert_true(runner.paused and main_node.pause_menu.is_open, "Pause menu pauses the field")
	var st: Dictionary = main_node.get_field_status()
	runner.assert_true(not str(st["location"]).is_empty() and int(st["day"]) >= 1, "Pause status shows place and day")
	main_node.pause_menu.close_menu()
	runner.assert_true(not runner.paused, "Resume unpauses the field")
	main_node.field_guide_panel.is_guide_open = true
	runner.assert_true(main_node.is_panel_owning_escape(), "An open field guide keeps Esc for itself")
	main_node.field_guide_panel.is_guide_open = false
	await runner.process_frame
	# Real Esc input: the pause layer (added last) must consume it before the player sees it.
	_push_escape(runner)
	runner.assert_true(main_node.pause_menu.is_open and runner.paused, "Esc key routed through the viewport opens the pause menu")
	_push_escape(runner)
	runner.assert_true(not main_node.pause_menu.is_open and not runner.paused, "A second Esc resumes the field")
	await runner.process_frame


func _push_escape(runner: SceneTree) -> void:
	var ev: InputEventAction = InputEventAction.new()
	ev.action = &"ui_cancel"
	ev.pressed = true
	runner.root.push_input(ev)


func _check_driving(runner: SceneTree, main_node: Stage8ContentMain) -> void:
	var cruiser: SafariCruiserVehicle = main_node.safari_cruiser
	runner.assert_true(cruiser.wheel_prop != null, "Cruiser exposes the take-the-wheel door")
	Signals.interaction_performed.emit(&"cruiser_door", SafariCruiserVehicle.KIND_TAKE_WHEEL, cruiser.global_position)
	runner.assert_true(cruiser.is_driving and main_node.player.is_seated, "[E] at the driver door seats the player and starts driving")
	var start: Vector3 = cruiser.global_position
	for i: int in range(90):
		var yaw_delta: float = cruiser.drive_step({"throttle": 1.0}, 1.0 / 60.0)
		main_node.player.camera_rig.apply_look_delta(yaw_delta, 0.0)
		main_node._seat_player()
	var moved: float = Vector2(cruiser.global_position.x - start.x, cruiser.global_position.z - start.z).length()
	runner.assert_true(moved > 2.0 or not cruiser.last_block_reason.is_empty(), "Throttle drives the jeep (%.1f m, block '%s')" % [moved, cruiser.last_block_reason])
	runner.assert_true(main_node.player.global_position.distance_to(cruiser.get_seat_world_position()) < 2.0, "Driver stays in the seat")
	if absf(cruiser.speed_mps) > SafariCruiserVehicle.EXIT_MAX_SPEED_MPS:
		runner.assert_true(not main_node.try_leave_wheel(), "Can't step out at speed")
	for i: int in range(120):
		cruiser.drive_step({"handbrake": true}, 1.0 / 60.0)
	runner.assert_true(main_node.try_leave_wheel(), "Stepping out once stopped")
	var toasts: Array[String] = []
	var on_toast: Callable = func(msg: String) -> void: toasts.append(msg)
	Signals.hud_toast_requested.connect(on_toast)
	main_node.surface_block_reason("Water too deep to ford here")
	main_node.surface_block_reason("Water too deep to ford here")
	main_node.surface_block_reason("")
	main_node.surface_block_reason("Water too deep to ford here")
	Signals.hud_toast_requested.disconnect(on_toast)
	runner.assert_eq(toasts.size(), 2, "A block reason toasts once per new obstacle, not every frame")
	runner.assert_true(not cruiser.is_driving and not main_node.player.is_seated, "Exit ends driving")
	runner.assert_true(main_node.player.global_position.distance_to(cruiser.get_exit_world_position()) < 0.5, "Player steps out beside the driver door")
	await runner.physics_frame


func _check_fast_travel(runner: SceneTree, main_node: Stage8ContentMain) -> void:
	var cruiser: SafariCruiserVehicle = main_node.safari_cruiser
	var ford_def: Dictionary = PoiCatalog.get_definition(&"river_ford")
	Signals.poi_discovered.emit(&"river_ford", str(ford_def["display_name"]), &"poi", Vector3(1045.0, 0.0, 120.0))
	var info: Dictionary = main_node.build_route_info(&"river_ford")
	runner.assert_true(float(info["distance_km"]) > 0.1 and float(info["minutes"]) > 1.0, "Route card shows distance and drive time")
	runner.assert_true(main_node.fast_travel_with_intermission(&"river_ford"), "Route board starts the en-route intermission")
	runner.assert_eq(cruiser.current_stop_id, &"river_ford", "Fast travel still lands at the destination")


func _check_fieldcraft_reaches_wildlife(runner: SceneTree, main_node: Stage8ContentMain) -> void:
	var pm: ProgressionManager = main_node.progression_manager
	pm.reputation = maxi(pm.reputation, 900)
	pm.credits += 2000
	for item_id: StringName in [&"fieldcraft_ghillie_suit", &"fieldcraft_scent_cover", &"fieldcraft_thermal_monocular"]:
		runner.assert_true(pm.unlock_item(item_id), "Can buy %s" % String(item_id))
	runner.assert_approx(WildlifePerception.observer_sight_mult, 0.8, 0.001, "Ghillie suit lowers wildlife sight range in live perception")
	runner.assert_approx(WildlifePerception.observer_scent_mult, 0.55, 0.001, "Scent cover lowers wildlife scent range in live perception")
	runner.assert_approx(main_node.wildlife_manager.binocular_id_range_m, 290.0, 0.01, "Thermal monocular extends binocular ID range")
	pm.reset_progression_state()
	runner.assert_approx(WildlifePerception.observer_sight_mult, 1.0, 0.001, "New expedition clears fieldcraft modifiers")


func _check_content_and_save(runner: SceneTree, main_node: Stage8ContentMain) -> void:
	var cd: ContentDirector = main_node.content_director
	var credits_before: int = main_node.progression_manager.credits
	var sid: StringName = SecretCatalog.ORDERED_IDS[0]
	cd.discover_secret(sid)
	cd.discover_secret(sid)
	var reward: int = int(SecretCatalog.get_definition(sid)["reward_credits"])
	runner.assert_eq(main_node.progression_manager.credits, credits_before + reward, "Secret pays its reward exactly once")
	var free_pos: Vector3 = main_node.safari_cruiser.global_position + Vector3(12.0, 0.0, 6.0)
	main_node.safari_cruiser.place_free(free_pos, 0.8)
	runner.assert_true(main_node.save_game_to_slot(&"stage8_slot"), "Saves Stage 8 state")
	var payload: Dictionary = main_node.build_full_save_payload()
	runner.assert_true((payload["content"] as Dictionary)["discovered_secrets"].has(String(sid)), "Content section stores secrets")
	main_node.safari_cruiser.park_at(&"ranger_camp")
	cd.discovered_secrets.clear()
	runner.assert_true(main_node.load_game_from_slot(&"stage8_slot"), "Reloads Stage 8 state")
	runner.assert_true(cd.discovered_secrets.has(sid), "Discovered secrets persist")
	var p: Vector3 = main_node.safari_cruiser.global_position
	runner.assert_true(Vector2(p.x - free_pos.x, p.z - free_pos.z).length() < 0.5, "Free-parked cruiser position persists")
	runner.assert_approx(main_node.safari_cruiser.yaw_rad, 0.8, 0.01, "Free-parked cruiser heading persists")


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
