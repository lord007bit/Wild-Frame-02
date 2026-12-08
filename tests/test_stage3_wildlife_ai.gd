extends RefCounted
## Stage 3 — Wildlife AI Foundation test suite (`PLAN.md` §4, §8.3, §13, §20, §22, §23).
## Verifies `SpeciesResource` & `SpeciesCatalog`, multi-modal `WildlifePerception`
## (sight/FOV/3D LOS raycast/stance/weather/light + sound + upwind/downwind scent + trust),
## `LimboHSM` 5-state machine, `LimboAI` `BTPlayer` behavior coverage across all 4
## flagship species, anti-fixed-loop transition diversity, `BoidsSteering` + herd alarm,
## and `WildlifeSpawnManager` + `Stage3WildlifeMain` full-reserve integration.


func run(runner: SceneTree) -> void:
	_test_species_catalog_and_circadian_curves(runner)
	_test_boids_reynolds_forces(runner)
	await _test_multimodal_perception_and_los_raycast(runner)
	await _test_limbo_hsm_and_species_reactions(runner)
	await _test_behavior_coverage_and_anti_loop_proof(runner)
	await _test_herd_alarm_and_spawn_manager_streaming(runner)
	await _test_stage3_full_reserve_boot_and_binoculars(runner)
	_restore_global_clock_defaults()


func _test_species_catalog_and_circadian_curves(runner: SceneTree) -> void:
	runner.assert_eq(SpeciesCatalog.ALL_STAGE3_IDS.size(), 4, "Stage 3 defines 4 flagship testbed species")

	for sp_id: StringName in SpeciesCatalog.ALL_STAGE3_IDS:
		var sp: SpeciesResource = SpeciesCatalog.create_species_resource(sp_id)
		runner.assert_eq(sp.species_id, sp_id, "SpeciesResource matches catalog ID: %s" % String(sp_id))
		runner.assert_true(sp.curious_threshold < sp.suspicious_threshold, "%s curious < suspicious" % String(sp_id))
		runner.assert_true(sp.suspicious_threshold < sp.alert_threshold, "%s suspicious < alert" % String(sp_id))
		runner.assert_true(sp.alert_threshold < sp.flee_threshold, "%s alert < flee" % String(sp_id))
		runner.assert_true(sp.flee_speed_mps > sp.walk_speed_mps, "%s flee_speed > walk_speed" % String(sp_id))

	var deer: SpeciesResource = SpeciesCatalog.create_species_resource(&"roe_deer")
	var fox: SpeciesResource = SpeciesCatalog.create_species_resource(&"red_fox")
	var heron: SpeciesResource = SpeciesCatalog.create_species_resource(&"grey_heron")
	runner.assert_true(deer.activity_for_phase(&"dawn") > deer.activity_for_phase(&"night"), "Crepuscular Roe Deer peaks at dawn over midnight")
	runner.assert_true(fox.activity_for_phase(&"night") > fox.activity_for_phase(&"day"), "Nocturnal Red Fox more active at night than midday")
	runner.assert_true(heron.activity_for_phase(&"day") > heron.activity_for_phase(&"night"), "Diurnal Grey Heron rests at night")

	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var wet_heron_hits: int = 0
	var wet_waterbird_hits: int = 0
	for _i: int in range(30):
		var picked: StringName = SpeciesCatalog.pick_species_for_biome(&"wetland_lake", rng)
		if picked == &"grey_heron":
			wet_heron_hits += 1
		# Stage 7 adds Kingfisher, Otter, and Common Frog as native wetland fauna.
		if picked in [&"grey_heron", &"mallard", &"white_tailed_eagle", &"common_kingfisher", &"eurasian_otter", &"common_frog"]:
			wet_waterbird_hits += 1
	runner.assert_true(wet_heron_hits >= 8 and wet_waterbird_hits == 30, "Wetland lake biome spawns Grey Heron and native wetland fauna")


func _test_boids_reynolds_forces(runner: SceneTree) -> void:
	var sep_vec: Vector2 = BoidsSteering.compute_boids_vector_xz(
		Vector3(0.0, 0.0, 0.0),
		Vector2(0.0, 1.0),
		PackedVector3Array([Vector3(1.2, 0.0, 0.0)]),
		PackedVector2Array([Vector2(0.0, 1.0)])
	)
	runner.assert_true(sep_vec.x < -0.25, "Boids separation pushes agent away from crowded neighbor (+X -> -X)")

	var coh_vec: Vector2 = BoidsSteering.compute_boids_vector_xz(
		Vector3(0.0, 0.0, 0.0),
		Vector2(0.0, 0.0),
		PackedVector3Array([Vector3(16.0, 0.0, 0.0), Vector3(18.0, 0.0, 2.0)]),
		PackedVector2Array([Vector2(0.0, 2.0), Vector2(0.0, 2.0)])
	)
	runner.assert_true(coh_vec.x > 0.20 and coh_vec.y > 0.20, "Boids cohesion + alignment pull toward distant moving herd")


func _test_multimodal_perception_and_los_raycast(runner: SceneTree) -> void:
	var arena := Node3D.new()
	runner.root.add_child(arena)
	await runner.physics_frame

	var deer_sp: SpeciesResource = SpeciesCatalog.create_species_resource(&"roe_deer")
	var perc := WildlifePerception.new()
	var space: PhysicsDirectSpaceState3D = arena.get_world_3d().direct_space_state
	var heading := Vector2(0.0, -1.0) # Facing -Z

	# 1. Sprint vs Crouch in front (-Z, 26m)
	var s_sprint: float = perc.compute_sight_stimulus(
		Vector3.ZERO, heading, Vector3(0.0, 0.0, -26.0), &"sprint", 6.2,
		deer_sp, space, &"day", &"clear", 0.0
	)
	var s_crouch: float = perc.compute_sight_stimulus(
		Vector3.ZERO, heading, Vector3(0.0, 0.0, -26.0), &"crouch", 0.0,
		deer_sp, space, &"day", &"clear", 0.0
	)
	var s_blind: float = perc.compute_sight_stimulus(
		Vector3.ZERO, heading, Vector3(0.0, 0.0, 26.0), &"sprint", 6.2,
		deer_sp, space, &"day", &"clear", 0.0
	)
	runner.assert_true(s_sprint > s_crouch * 3.0, "Sprinting upright generates >3x visual stimulus vs still crouch")
	runner.assert_eq(s_blind, 0.0, "Observer directly behind blind spot produces 0 visual stimulus")

	# 2. 3D Physics Raycast LOS Occlusion
	var wall := StaticBody3D.new()
	wall.collision_layer = AppConfig.LAYER_ENVIRONMENT_STATIC
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8.0, 6.0, 1.5)
	col.shape = box
	wall.add_child(col)
	wall.position = Vector3(0.0, 1.5, -12.0)
	arena.add_child(wall)
	await runner.physics_frame
	await runner.physics_frame

	var s_occluded: float = perc.compute_sight_stimulus(
		Vector3.ZERO, heading, Vector3(0.0, 0.0, -26.0), &"sprint", 6.2,
		deer_sp, arena.get_world_3d().direct_space_state, &"day", &"clear", 0.0
	)
	runner.assert_eq(s_occluded, 0.0, "Opaque cover rock on LAYER_ENVIRONMENT_STATIC blocks visual LOS raycast")

	# 3. Night/Fog sight reduction + Upwind vs Downwind scent plume + Trust memory
	var s_night_fog: float = perc.compute_sight_stimulus(
		Vector3.ZERO, heading, Vector3(0.0, 0.0, -26.0), &"walk", 3.0,
		deer_sp, null, &"night", &"fog", 1.0
	)
	var s_day_clear: float = perc.compute_sight_stimulus(
		Vector3.ZERO, heading, Vector3(0.0, 0.0, -26.0), &"walk", 3.0,
		deer_sp, null, &"day", &"clear", 0.0
	)
	runner.assert_true(s_night_fog < s_day_clear * 0.45, "Night + fog attenuates visual range & acuity")

	# Observer at (0, 0, -30); wind blowing +Z (from observer toward deer at origin) = UPWIND!
	var scent_upwind: float = perc.compute_wind_scent_stimulus(
		Vector3.ZERO, Vector3(0.0, 0.0, -30.0), deer_sp, Vector2(0.0, 1.0), 4.0
	)
	var scent_downwind: float = perc.compute_wind_scent_stimulus(
		Vector3.ZERO, Vector3(0.0, 0.0, -30.0), deer_sp, Vector2(0.0, -1.0), 4.0
	)
	runner.assert_true(scent_upwind > 0.45, "Upwind observer carries strong scent plume to Roe Deer")
	runner.assert_eq(scent_downwind, 0.0, "Downwind approach produces 0 olfactory detection")

	# Acoustic rain masking + Trust memory shift
	var n_clear: float = perc.register_noise_event(Vector3.ZERO, Vector3(20.0, 0.0, 0.0), 0.85, deer_sp, &"clear", 0.0)
	var n_storm: float = perc.register_noise_event(Vector3.ZERO, Vector3(20.0, 0.0, 0.0), 0.85, deer_sp, &"rain", 1.0)
	runner.assert_true(n_storm < n_clear, "Heavy rain masks acoustic footstep propagation")

	perc.alertness = 0.05
	for _t: int in range(30):
		perc.evaluate_step(0.5, Vector3.ZERO, heading, Vector3(25.0, 0.0, 0.0), true, &"crouch", 0.0, deer_sp, null, &"day", &"clear", 0.0, Vector2(1.0, 0.0), 2.0)
	runner.assert_true(perc.trust_score > 0.25, "Calm crouched presence builds positive wildlife trust memory")
	perc.notify_spooked()
	runner.assert_true(perc.trust_score < 0.0, "Spooking wildlife drops trust memory into wary negative territory")

	arena.free()
	await runner.process_frame


func _test_limbo_hsm_and_species_reactions(runner: SceneTree) -> void:
	var arena := Node3D.new()
	runner.root.add_child(arena)
	GameClock.set_time_hours(9.0)
	GameClock.set_weather(&"clear", 0.0)
	GameClock.set_wind(Vector2(1.0, 0.0), 2.0)

	# 1. Roe Deer full 5-state LimboHSM progression + recovery
	var deer := _spawn_test_creature(arena, &"roe_deer", Vector3.ZERO, 101)
	runner.assert_eq(deer.collision_layer, AppConfig.LAYER_WILDLIFE | AppConfig.LAYER_PHOTO_SUBJECT, "Creature sets LAYER_WILDLIFE | LAYER_PHOTO_SUBJECT")
	runner.assert_eq(deer.alert_hsm.current_alert_id, &"calm", "Creature starts in Calm LimboHSM state")

	var emitted_states: Array[StringName] = []
	var cb := func(_id: int, _sp: StringName, st: StringName, _pos: Vector3) -> void:
		emitted_states.append(st)
	Signals.wildlife_alerted.connect(cb)

	deer.perception.alertness = 0.26
	deer.step_ai(0.1)
	runner.assert_eq(deer.alert_hsm.current_alert_id, &"curious", "LimboHSM transitions Calm -> Curious")

	deer.perception.alertness = 0.50
	deer.step_ai(0.1)
	runner.assert_eq(deer.alert_hsm.current_alert_id, &"suspicious", "LimboHSM transitions Curious -> Suspicious")

	deer.perception.alertness = 0.72
	deer.step_ai(0.1)
	runner.assert_eq(deer.alert_hsm.current_alert_id, &"alert", "LimboHSM transitions Suspicious -> Alert")
	runner.assert_eq(deer.current_behavior_tag, &"vigilance", "BT executes vigilance scan in Alert state")

	deer.perception.last_stimulus_pos = Vector3(0.0, 0.0, -15.0)
	deer.perception.alertness = 0.92
	deer.step_ai(0.2)
	runner.assert_eq(deer.alert_hsm.current_alert_id, &"flee", "LimboHSM transitions Alert -> Flee")
	runner.assert_eq(deer.current_behavior_tag, &"flee", "BT preempts calm actions with flee task")
	runner.assert_true(emitted_states.has(&"flee"), "Signals.wildlife_alerted emitted flee transition")

	# Post-flee cooldown recovery when threat disappears
	deer.set_observer_state(Vector3.ZERO, false)
	for _i: int in range(95):
		deer.step_ai(0.25)
	runner.assert_eq(deer.alert_hsm.current_alert_id, &"calm", "LimboHSM recovers back to Calm after threat clears")
	Signals.wildlife_alerted.disconnect(cb)

	# 2. Curious Red Fox approaches mild stimulus; Hare zig-zags; Heron flies airborne
	var fox := _spawn_test_creature(arena, &"red_fox", Vector3(30.0, 0.0, 0.0), 202)
	var stim := Vector3(30.0, 0.0, -24.0)
	fox.perception.last_stimulus_pos = stim
	for _i: int in range(18):
		fox.perception.alertness = 0.34
		fox.step_ai(0.2)
	runner.assert_true(fox.global_position.distance_to(stim) < 22.8, "Curious Red Fox cautiously approaches mild stimulus")

	var hare := _spawn_test_creature(arena, &"european_hare", Vector3(-30.0, 0.0, 0.0), 303)
	hare.perception.last_stimulus_pos = Vector3(-30.0, 0.0, 10.0)
	var lateral_sign_flips: int = 0
	var prev_vx_sign: float = 0.0
	for _i: int in range(28):
		hare.perception.alertness = 0.95
		hare.step_ai(0.12)
		var sgn: float = signf(hare.velocity_xz.x)
		if prev_vx_sign != 0.0 and sgn != 0.0 and sgn != prev_vx_sign:
			lateral_sign_flips += 1
		if sgn != 0.0:
			prev_vx_sign = sgn
	runner.assert_true(lateral_sign_flips >= 2, "European Hare executes zig-zag jinking flee trajectory")

	var heron := _spawn_test_creature(arena, &"grey_heron", Vector3(60.0, 0.0, 0.0), 404)
	heron.perception.last_stimulus_pos = Vector3(60.0, 0.0, 8.0)
	heron.perception.alertness = 0.95
	heron.step_ai(0.2)
	runner.assert_true(heron.is_airborne_flight, "Grey Heron takes airborne flight when spooked into Flee")

	arena.free()
	await runner.process_frame


func _test_behavior_coverage_and_anti_loop_proof(runner: SceneTree) -> void:
	var arena := Node3D.new()
	runner.root.add_child(arena)

	var group_mates: Dictionary = {}
	for sp_id: StringName in SpeciesCatalog.ALL_STAGE3_IDS:
		var lead := _spawn_test_creature(arena, sp_id, Vector3(0.0, 0.0, 0.0), int(sp_id.hash()) & 0x7FFFF)
		var mate := _spawn_test_creature(arena, sp_id, Vector3(5.5, 0.0, 3.0), (int(sp_id.hash()) + 17) & 0x7FFFF)
		var pair: Array[Creature] = [lead, mate]
		group_mates[sp_id] = pair
		lead.neighbor_provider = func(_req: Creature, _r: float) -> Array[Creature]:
			return pair

		# Simulate across Dawn -> Day -> Dusk -> Night (~110s of accelerated AI time)
		var phases: Array[float] = [6.0, 12.0, 18.0, 23.0]
		for hr: float in phases:
			GameClock.set_time_hours(hr)
			for _step: int in range(110):
				lead.step_ai(0.25)
				mate.step_ai(0.25)

		var log_seq: Array[StringName] = lead.behavior_transition_log
		var unique_tags: Dictionary = {}
		for t: StringName in log_seq:
			unique_tags[t] = true

		runner.assert_true(
			unique_tags.size() >= 3,
			"%s exhibits >=3 distinct ecological calm behaviors without scripting (got %s)" % [String(sp_id), str(unique_tags.keys())]
		)
		runner.assert_true(
			not _has_fixed_ab_loop(log_seq),
			"%s behavior transition log is free of fixed repetitive A-B-A-B-A-B loops" % String(sp_id)
		)

	arena.free()
	await runner.process_frame


func _test_herd_alarm_and_spawn_manager_streaming(runner: SceneTree) -> void:
	var manager := WildlifeSpawnManager.new()
	manager.auto_populate_on_ready = false
	runner.root.add_child(manager)

	# 1. Herd alarm propagation across conspecific Roe Deer
	var herd: Array[Creature] = manager.spawn_species_group(&"roe_deer", Vector2(40.0, 40.0), 3, 777)
	runner.assert_eq(herd.size(), 3, "Spawned 3-member Roe Deer herd")
	herd[0].perception.last_stimulus_pos = Vector3(40.0, 0.0, 30.0)
	herd[0].alert_hsm.force_flee(herd[0].species, herd[0].get_instance_id(), herd[0].global_position)
	runner.assert_eq(herd[1].alert_hsm.current_alert_id, &"flee", "Herd alarm propagates flee state to nearby conspecific #1")
	runner.assert_eq(herd[2].alert_hsm.current_alert_id, &"flee", "Herd alarm propagates flee state to nearby conspecific #2")

	# 2. Acoustic bus propagation via Signals.noise_emitted
	manager.clear_all_creatures()
	var solo_fox: Array[Creature] = manager.spawn_species_group(&"red_fox", Vector2(-60.0, -60.0), 1, 888)
	var f_pos: Vector3 = solo_fox[0].global_position
	Signals.noise_emitted.emit(f_pos + Vector3(8.0, 0.0, 0.0), 0.95, &"test_sprint")
	solo_fox[0].step_ai(0.1)
	runner.assert_true(solo_fox[0].alert_hsm.current_alert_id != &"calm", "Signals.noise_emitted alerts nearby wildlife via WildlifeSpawnManager")

	# 3. Cell streaming populate & hysteresis despawn
	manager.clear_all_creatures()
	manager.update_streaming_focus(Vector3(0.0, 0.0, 0.0))
	var center_cells_count: int = manager.cell_populations.size()
	var initial_pop: int = manager.active_creatures.size()
	runner.assert_true(center_cells_count >= 16 and initial_pop >= 12, "Streaming focus populates surrounding ecological cells")

	# Warm up (first-tick allocations), then use the median frame so a noisy shared CI
	# runner's scheduler hiccups don't fail the 2.0 ms budget check.
	for _warm: int in range(10):
		manager._physics_process(1.0 / 60.0)
	var frame_ms: Array[float] = []
	for _frame: int in range(60):
		var t0_usec: int = Time.get_ticks_usec()
		manager._physics_process(1.0 / 60.0)
		frame_ms.append(float(Time.get_ticks_usec() - t0_usec) / 1000.0)
	frame_ms.sort()
	var median_frame_ms: float = frame_ms[frame_ms.size() / 2]
	print("  [Perf] WildlifeSpawnManager (%d active agents): %.3f ms / physics frame (median)" % [initial_pop, median_frame_ms])
	runner.assert_true(median_frame_ms < 2.0, "Distance-tiered wildlife AI stays well under 2.0 ms/frame budget (median %.3f ms)" % median_frame_ms)

	var old_center: Vector2i = manager.current_center_cell
	manager.update_streaming_focus(Vector3(1600.0, 0.0, 1600.0))
	runner.assert_true(not manager.cell_populations.has(old_center), "Moving across reserve despawns out-of-range wildlife cells")

	manager.free()
	await runner.process_frame


func _test_stage3_full_reserve_boot_and_binoculars(runner: SceneTree) -> void:
	var scene: PackedScene = load("res://core/bootstrap/stage3_wildlife_main.tscn") as PackedScene
	runner.assert_true(scene != null, "stage3_wildlife_main.tscn loads cleanly")
	var main_inst: Stage3WildlifeMain = scene.instantiate() as Stage3WildlifeMain
	runner.root.add_child(main_inst)
	await runner.physics_frame
	await runner.physics_frame

	runner.assert_true(main_inst.wildlife_manager != null, "Stage3WildlifeMain mounts WildlifeSpawnManager")
	runner.assert_true(main_inst.wildlife_manager.active_creatures.size() >= 10, "Stage3WildlifeMain populates live wildlife on 4x4 km Terrain3D")

	# Place a Roe Deer 35m directly along player's forward (-Z) sightline and raise binoculars
	var p_pos: Vector3 = main_inst.player.global_position
	var test_deer: Array[Creature] = main_inst.wildlife_manager.spawn_species_group(
		&"roe_deer", Vector2(p_pos.x, p_pos.z - 35.0), 1, 999
	)
	test_deer[0].global_position = Vector3(p_pos.x, main_inst.wildlife_manager.sample_ground_height(p_pos.x, p_pos.z - 35.0), p_pos.z - 35.0)

	var observed_species: Array[StringName] = []
	var obs_cb := func(sp_id: StringName, _beh: StringName, _dist: float) -> void:
		observed_species.append(sp_id)
	Signals.wildlife_observed.connect(obs_cb)

	Signals.player_heading_changed.emit(0.0, p_pos)
	Signals.equipment_changed.emit(&"binoculars", true)
	for _i: int in range(10):
		main_inst.wildlife_manager._physics_process(0.1)

	runner.assert_true(observed_species.has(&"roe_deer"), "Binocular sightline hold emits Signals.wildlife_observed for Roe Deer")
	runner.assert_true(main_inst.hud._optics_meta_label.text.contains("Roe Deer"), "PlayerHud updates quiet binocular telemetry with observed species")

	Signals.wildlife_observed.disconnect(obs_cb)
	if main_inst.foley != null:
		main_inst.foley._stop_and_release_voices()
	main_inst.wildlife_manager.clear_all_creatures()
	main_inst.free()
	await runner.create_timer(0.08).timeout


func _spawn_test_creature(parent: Node3D, species_id: StringName, pos: Vector3, seed_val: int) -> Creature:
	var sp: SpeciesResource = SpeciesCatalog.create_species_resource(species_id)
	var c := Creature.new()
	c.auto_tick_in_physics = false
	c.setup_creature(sp, pos, seed_val, Vector2(pos.x + 18.0, pos.z + 18.0))
	parent.add_child(c)
	return c


func _has_fixed_ab_loop(seq: Array[StringName]) -> bool:
	# Flags true if 6 consecutive transitions strictly alternate A-B-A-B-A-B
	if seq.size() < 6:
		return false
	for i: int in range(seq.size() - 5):
		var a: StringName = seq[i]
		var b: StringName = seq[i + 1]
		if a != b and seq[i + 2] == a and seq[i + 3] == b and seq[i + 4] == a and seq[i + 5] == b:
			return true
	return false


func _restore_global_clock_defaults() -> void:
	if GameClock != null:
		GameClock.set_time_hours(6.5)
		GameClock.set_weather(&"clear", 0.0)
		GameClock.set_wind(Vector2(0.707107, 0.707107), 3.2)
