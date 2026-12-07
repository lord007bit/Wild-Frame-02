extends RefCounted
## Stage 5 — Progression & Gameplay Loop test suite (`PLAN.md` §6, §7, §9, §11,
## §13 Stage 5, §20, §22, §23). Verifies 7-species catalog + 5 rigged `.glb`
## `AnimationPlayer` rigs, `FieldGuideState` & `ProgressionManager` discovery/pinning,
## `AssignmentCatalog` contracts, `UpgradeCatalog` economy & gear unlocks, portable
## blind concealment & wildlife call lure/spook, `TrackingClueProp`, `UiAudioController`,
## `FieldGuidePanel`, `SaveSchemaMigrator` (`v0 -> v1`), `SaveManager` atomic `.bak`
## corruption recovery, and full `Stage5ProgressionMain` save/load round-trip.

const TEST_SAVE_DIR: String = "user://test_saves_stage5"


func run(runner: SceneTree) -> void:
	_cleanup_test_save_dir()
	_test_seven_species_and_rigged_glb_animations(runner)
	_test_field_guide_assignments_and_gear_economy(runner)
	await _test_blind_concealment_calls_and_tracking_props(runner)
	_test_save_migration_and_atomic_corruption_recovery(runner)
	await _test_stage5_full_sanctuary_ui_and_save_roundtrip(runner)
	_cleanup_test_save_dir()
	_restore_clock_defaults()


func _test_seven_species_and_rigged_glb_animations(runner: SceneTree) -> void:
	runner.assert_eq(SpeciesCatalog.ALL_SPECIES_IDS.size(), 7, "Stage 5 catalog defines 7 reserve species")
	var rigged_ids: Array[StringName] = [
		&"roe_deer", &"red_deer", &"red_fox", &"eurasian_lynx", &"eurasian_moose",
	]
	for sp_id: StringName in SpeciesCatalog.ALL_SPECIES_IDS:
		var sp: SpeciesResource = SpeciesCatalog.create_species_resource(sp_id)
		runner.assert_true(not sp.scientific_name.is_empty(), "%s has scientific_name" % String(sp_id))
		runner.assert_true(not sp.field_notes.is_empty(), "%s has editorial field_notes" % String(sp_id))
		runner.assert_true(not sp.track_description.is_empty(), "%s has track_description" % String(sp_id))

		var rig: Dictionary = CreatureRigBuilder.build_visual_rig(sp)
		var root_node: Node3D = rig["root"] as Node3D
		var is_rigged: bool = rigged_ids.has(sp_id)
		runner.assert_eq(bool(rig["is_glb_rig"]), is_rigged, "%s GLB rig presence matches Stage 5 spec" % String(sp_id))
		if is_rigged:
			var ap: AnimationPlayer = rig["anim_player"] as AnimationPlayer
			runner.assert_true(ap != null, "%s exposes AnimationPlayer" % String(sp_id))
			runner.root.add_child(root_node)
			for tag: StringName in [&"idle", &"walk", &"graze", &"drink", &"vigilance", &"flee"]:
				var spd: float = 1.6 if tag == &"walk" else (7.0 if tag == &"flee" else 0.0)
				CreatureRigBuilder.animate_rig(rig, 0.1, spd, tag, false)
				runner.assert_true(not String(rig["active_clip"]).is_empty(), "%s resolves clip for %s" % [String(sp_id), String(tag)])
			runner.root.remove_child(root_node)
		root_node.free()


func _test_field_guide_assignments_and_gear_economy(runner: SceneTree) -> void:
	var pm := ProgressionManager.new()
	runner.root.add_child(pm)

	runner.assert_eq(pm.credits, ProgressionManager.STARTING_CREDITS, "Starts with 120 CR")
	runner.assert_eq(pm.field_guide.get_discovered_count(), 0, "0 species discovered initially")

	# 1. Discover Roe Deer via binoculars & Red Deer via track sign
	Signals.wildlife_observed.emit(&"roe_deer", &"graze", 28.0)
	Signals.tracking_clue_inspected.emit(&"clue_red", &"red_deer", &"antler_rub", 14.0, Vector2(0.0, -1.0))
	runner.assert_eq(pm.field_guide.get_discovered_count(), 2, "Binocular + track clue discover 2 species")

	# 2. Evaluate a high-scoring Moose marsh photograph -> discovers Moose + completes contract + auto-pins
	var moose_rec := _make_test_photo_record(
		&"wf_test_moose_01", &"eurasian_moose", "Eurasian Moose",
		&"drink", &"marsh_reedbeds", &"dawn", 82.0, 4, &"gold", 300.0, 0.002, 16.0, 0.0
	)
	Signals.photo_evaluated.emit(moose_rec)
	runner.assert_true(pm.field_guide.is_species_discovered(&"eurasian_moose"), "Photo evaluation discovers Eurasian Moose")
	runner.assert_eq(
		str((pm.field_guide.get_entry(&"eurasian_moose"))["pinned_photo_id"]),
		"wf_test_moose_01",
		"Best Moose photo auto-pinned to Field Guide"
	)
	runner.assert_true(pm.is_assignment_completed(&"asg_moose_marsh_wader"), "Northern Marsh Giant contract completed")
	runner.assert_true(pm.is_assignment_completed(&"asg_master_portfolio"), "Sanctuary Gold Plate contract completed")
	runner.assert_true(pm.credits > 700, "Photo + contract rewards grant substantial credits")
	runner.assert_true(pm.reputation >= 200, "Contract completions advance naturalist reputation")

	# 3. Manual gallery pin override locks chosen frame
	var manual_rec := _make_test_photo_record(
		&"wf_manual_moose_02", &"eurasian_moose", "Eurasian Moose",
		&"graze", &"marsh_reedbeds", &"day", 68.0, 3, &"silver", 200.0, 0.002, 14.0, 0.0
	)
	runner.assert_true(pm.pin_photo_to_species(&"eurasian_moose", manual_rec), "Manual pin succeeds")
	runner.assert_eq(str((pm.field_guide.get_entry(&"eurasian_moose"))["pinned_photo_id"]), "wf_manual_moose_02", "Manual pin overrides auto-pin")

	# 4. Unlock gear items (24-105mm, 600mm f/4, Portable Blind, Cervid Call)
	pm.credits += 1200
	runner.assert_true(pm.unlock_item(&"harrier_24_105"), "Unlocks 24-105mm f/2.8 lens")
	runner.assert_true(pm.unlock_item(&"harrier_600_f4"), "Unlocks 600mm f/4 super-telephoto prime")
	runner.assert_true(pm.unlock_item(&"tool_portable_blind"), "Unlocks pop-up camo blind")
	runner.assert_true(pm.unlock_item(&"tool_roe_call"), "Unlocks cervid reed call")
	runner.assert_eq(pm.get_unlocked_lens_ids().size(), 3, "All 3 lenses unlocked after purchases")
	runner.assert_true(pm.toggle_portable_blind(Vector3(10.0, 14.0, -10.0)), "Deploys unlocked portable blind")
	runner.assert_true(pm.trigger_equipped_wildlife_call(Vector3(10.0, 14.0, -10.0)), "Triggers equipped cervid call")

	pm.free()


func _test_blind_concealment_calls_and_tracking_props(runner: SceneTree) -> void:
	var arena := Node3D.new()
	runner.root.add_child(arena)
	await runner.physics_frame

	var deer_sp: SpeciesResource = SpeciesCatalog.create_species_resource(&"roe_deer")
	var perc := WildlifePerception.new()
	var space: PhysicsDirectSpaceState3D = arena.get_world_3d().direct_space_state

	var s_open: float = perc.compute_sight_stimulus(
		Vector3.ZERO, Vector2(0.0, -1.0), Vector3(0.0, 0.0, -24.0), &"idle", 0.0,
		deer_sp, space, &"day", &"clear", 0.0
	)
	var s_blind: float = perc.compute_sight_stimulus(
		Vector3.ZERO, Vector2(0.0, -1.0), Vector3(0.0, 0.0, -24.0), &"blind", 0.0,
		deer_sp, space, &"day", &"clear", 0.0
	)
	runner.assert_true(s_blind < s_open * 0.25, "Portable blind cuts visual detection stimulus by >75%")

	# Spawn WildlifeSpawnManager + Roe Deer and test blind trust + call lure + overuse spook
	var mgr := WildlifeSpawnManager.new()
	mgr.auto_populate_on_ready = false
	arena.add_child(mgr)
	var group: Array[Creature] = mgr.spawn_species_group(&"roe_deer", Vector2(0.0, -28.0), 1, 777)
	runner.assert_eq(group.size(), 1, "Spawned 1 Roe Deer for blind/call test")
	var deer: Creature = group[0]
	await runner.physics_frame

	Signals.player_heading_changed.emit(0.0, Vector3.ZERO)
	Signals.portable_blind_changed.emit(true, Vector3.ZERO)
	mgr._physics_process(1.0)
	runner.assert_true(deer.perception.trust_score > 0.04, "Concealed blind observer builds wildlife trust_score")

	# First cervid call coaxes unspooked Roe Deer; rapid spam (<5.5s) spooks it into flee
	Signals.wildlife_call_used.emit(&"cervid", Vector3.ZERO, 85.0)
	runner.assert_true(
		deer.perception.alertness >= deer_sp.curious_threshold and deer.perception.alertness < deer_sp.alert_threshold,
		"Gentle cervid call coaxes Roe Deer into curious state without spooking"
	)
	Signals.wildlife_call_used.emit(&"cervid", Vector3.ZERO, 85.0)
	runner.assert_true(deer.perception.alertness >= deer_sp.flee_threshold, "Rapidly spammed call spooks Roe Deer into flee")
	Signals.portable_blind_changed.emit(false, Vector3.ZERO)

	# Interactive 3D TrackingClueProp emits discovery signal cleanly
	var spawner := TrackingClueSpawner.new()
	arena.add_child(spawner)
	var clue: TrackingClueProp = spawner.create_clue_at(
		&"clue_test_lynx", &"eurasian_lynx", &"tracks", Vector3(4.0, 0.0, -4.0), 9.0, Vector2(0.0, -1.0)
	)
	var got_clue: Array[StringName] = []
	var cb := func(_cid: StringName, sp_id: StringName, _ck: StringName, _age: float, _hd: Vector2) -> void:
		got_clue.append(sp_id)
	Signals.tracking_clue_inspected.connect(cb)
	clue.on_player_interact(arena)
	Signals.tracking_clue_inspected.disconnect(cb)
	runner.assert_eq(got_clue.size(), 1, "TrackingClueProp.on_player_interact emits tracking_clue_inspected")
	runner.assert_eq(got_clue[0], &"eurasian_lynx", "TrackingClueProp reports eurasian_lynx")

	mgr.clear_all_creatures()
	arena.queue_free()
	await runner.process_frame
	await runner.process_frame


func _test_save_migration_and_atomic_corruption_recovery(runner: SceneTree) -> void:
	# 1. Schema migration v0 -> v1 (both flat and nested v0 shapes)
	var legacy_v0: Dictionary = {
		"schema_version": 0,
		"hour_24": 18.25,
		"credits": 450,
		"reputation": 90,
		"discovered_species": ["roe_deer", "red_fox"],
	}
	var migrated: Dictionary = SaveSchemaMigrator.migrate_to_latest(legacy_v0)
	runner.assert_eq(int(migrated["schema_version"]), 1, "SaveSchemaMigrator upgrades v0 -> schema_version 1")
	runner.assert_approx(float((migrated["world_clock"] as Dictionary)["hour_24"]), 18.25, 0.01, "Preserves v0 clock hour")
	runner.assert_eq(int((migrated["progression"] as Dictionary)["credits"]), 450, "Preserves v0 credits")
	var mig_entries: Dictionary = (((migrated["progression"] as Dictionary)["field_guide"] as Dictionary)["entries"] as Dictionary)
	runner.assert_true(mig_entries.has("roe_deer"), "Migrates v0 discovered_species into v1 field_guide")

	# 2. Atomic write + backup creation + corruption recovery
	var sm := SaveManager.new()
	sm.configure(TEST_SAVE_DIR)
	var p1: Dictionary = SaveSchemaMigrator.create_default_v1_payload()
	(p1["progression"] as Dictionary)["credits"] = 333
	runner.assert_true(sm.save_payload_atomic(p1, &"slot_test"), "First atomic save succeeds")

	var p2: Dictionary = p1.duplicate(true)
	(p2["progression"] as Dictionary)["credits"] = 777
	runner.assert_true(sm.save_payload_atomic(p2, &"slot_test"), "Second atomic save rotates p1 to .bak")
	runner.assert_true(FileAccess.file_exists(sm.get_backup_path(&"slot_test")), ".bak file exists on disk")

	var clean_load: Dictionary = sm.load_payload(&"slot_test")
	runner.assert_true(bool(clean_load["ok"]), "Clean primary save loads with valid SHA-256")
	runner.assert_eq(int(((clean_load["payload"] as Dictionary)["progression"] as Dictionary)["credits"]), 777, "Loads latest 777 CR")

	# Corrupt primary file and verify automatic fallback to .bak (333 CR)
	var abs_primary: String = ProjectSettings.globalize_path(sm.get_slot_path(&"slot_test"))
	var f_corrupt: FileAccess = FileAccess.open(abs_primary, FileAccess.WRITE)
	f_corrupt.store_string("{corrupted_truncated_json!!!")
	f_corrupt = null

	var rec_load: Dictionary = sm.load_payload(&"slot_test")
	runner.assert_true(bool(rec_load["ok"]), "Corrupted primary save recovers automatically from .bak")
	runner.assert_true(bool(rec_load["recovered_from_backup"]), "Flags recovered_from_backup = true")
	runner.assert_eq(int(((rec_load["payload"] as Dictionary)["progression"] as Dictionary)["credits"]), 333, "Restores intact .bak 333 CR")


func _test_stage5_full_sanctuary_ui_and_save_roundtrip(runner: SceneTree) -> void:
	var scene: PackedScene = load("res://core/bootstrap/stage5_progression_main.tscn") as PackedScene
	runner.assert_true(scene != null, "stage5_progression_main.tscn loads cleanly")
	var main: Stage5ProgressionMain = scene.instantiate() as Stage5ProgressionMain
	runner.root.add_child(main)
	main.save_manager.configure(TEST_SAVE_DIR)
	await runner.physics_frame
	await runner.process_frame

	runner.assert_eq(main.tracking_spawner.spawned_clues.size(), 7, "TrackingClueSpawner places 7 biome trail clues")
	runner.assert_eq(main.ui_audio.streams.size(), 6, "UiAudioController loads all 6 48 kHz UI SFX cues")

	# Configure rich session state, open Field Guide UI across all 3 tabs, and save
	GameClock.set_time_hours(17.75)
	GameClock.set_weather(&"mist", 0.55)
	main.player.global_position = Vector3(48.0, 16.0, -64.0)
	main.progression_manager.credits = 1200
	main.progression_manager.reputation = 145
	runner.assert_true(main.progression_manager.unlock_item(&"body_harrier_r5_mk2"), "Unlocks Harrier R5 Mk II Pro Body")
	var saved_cr: int = main.progression_manager.credits
	Signals.wildlife_observed.emit(&"red_fox", &"stalk_forage", 22.0)
	main.gps_map.reveal_at_world_position(Vector3(620.0, 14.0, -520.0), 140.0)

	main.field_guide_panel.set_guide_open(true)
	main.field_guide_panel.select_species(&"red_fox")
	main.field_guide_panel.switch_tab(&"assignments")
	main.field_guide_panel.switch_tab(&"gear")
	main.field_guide_panel.switch_tab(&"species")
	runner.assert_true(main.field_guide_panel.is_guide_open, "FieldGuidePanel opens cleanly")
	runner.assert_true(main.ui_audio.play_count >= 4, "UiAudioController triggers page & tab cues")
	main.field_guide_panel.set_guide_open(false)

	runner.assert_true(main.save_game_to_slot(&"roundtrip_01"), "Stage5ProgressionMain saves full state")

	# Mutate everything in memory, then reload and verify exact restoration
	GameClock.set_time_hours(9.0)
	main.player.global_position = Vector3(-200.0, 20.0, 200.0)
	main.progression_manager.reset_progression_state()
	main.camera_system.equip_body(&"body_harrier_m1")

	runner.assert_true(main.load_game_from_slot(&"roundtrip_01"), "Stage5ProgressionMain reloads saved slot")
	runner.assert_approx(GameClock.hour_24, 17.75, 0.01, "Restores GameClock hour 17.75")
	runner.assert_eq(GameClock.weather_id, &"mist", "Restores mist weather")
	runner.assert_approx(main.player.global_position.x, 48.0, 0.05, "Restores player X = 48.0")
	runner.assert_eq(main.progression_manager.credits, saved_cr, "Restores post-purchase credits")
	runner.assert_true(main.progression_manager.field_guide.is_species_discovered(&"red_fox"), "Restores Red Fox Field Guide discovery")
	runner.assert_eq(main.camera_system.active_body_id, &"body_harrier_r5_mk2", "Restores Harrier R5 Mk II Pro Body")
	runner.assert_true(main.gps_map.is_world_position_revealed(Vector3(620.0, 14.0, -520.0)), "Restores GPS fog-of-war revealed cell")

	main.shutdown_cleanly()
	main.queue_free()
	await runner.process_frame
	await runner.process_frame


func _make_test_photo_record(
	p_id: StringName,
	sp_id: StringName,
	common_nm: String,
	beh: StringName,
	biome: StringName,
	phase: StringName,
	score: float,
	stars: int,
	badge: StringName,
	focal: float,
	shutter: float,
	comp: float,
	dist_pen: float
) -> PhotoRecord:
	var rec := PhotoRecord.new()
	rec.photo_id = p_id
	rec.biome_id = biome
	rec.day_phase = phase
	rec.game_hour_24 = 6.5 if phase == &"dawn" else 13.0
	rec.total_score = score
	rec.star_rating = stars
	rec.badge_tier = badge
	rec.focal_mm = focal
	rec.shutter_s = shutter
	rec.shutter_label = "1/500 s"
	rec.composition_score = comp
	rec.disturbance_penalty = dist_pen
	var subj := PhotoSubjectInfo.new()
	subj.has_subject = true
	subj.is_occluded = false
	subj.species_id = sp_id
	subj.common_name = common_nm
	subj.behavior_tag = beh
	subj.distance_m = 30.0
	rec.subject = subj
	return rec


func _cleanup_test_save_dir() -> void:
	var abs_d: String = ProjectSettings.globalize_path(TEST_SAVE_DIR)
	var d: DirAccess = DirAccess.open(abs_d)
	if d == null:
		return
	d.list_dir_begin()
	var fn: String = d.get_next()
	while fn != "":
		if not d.current_is_dir():
			d.remove(fn)
		fn = d.get_next()
	d.list_dir_end()


func _restore_clock_defaults() -> void:
	if GameClock != null:
		GameClock.set_time_hours(6.5)
		GameClock.set_weather(&"clear", 0.0)
		GameClock.set_wind(Vector2(1.0, 1.0), 2.8)
