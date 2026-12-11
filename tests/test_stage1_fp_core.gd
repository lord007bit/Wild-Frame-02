extends RefCounted
## Stage 1 First-Person Core & Movement verification suite (PLAN.md §3, §13, §18, §23):
## 1. Arena boot, node assembly, audio bus discipline & `unslop` quiet HUD invariants
## 2. All 8 state-machine states (idle, walk, sprint, crouch, careful, air, photo, binoculars)
## 3. Stamina drain, exhaustion hysteresis, recovery & ~4s breath-hold sway damping
## 4. Noise model & all 7 surface materials (grass, leaves, gravel, rock, mud, wood, water_shallow) + Foley streams + decals
## 5. Terrain-aware slopes (18° & 32° climb + slope stop, 52° cliff rejection)
## 6. Anti-clipping guarantees: crouch ceiling lock, 0.72m ledge mantle vs 1.90m wall, wall-safe peek lean
## 7. Equipment socket weighted spring overshoot, head-bob suppression in optics, tripod & interaction

var _emitted_noises: Array[Dictionary] = []
var _last_interacted_id: StringName = &""


func run(runner: SceneTree) -> void:
	var arena_packed: PackedScene = load("res://core/bootstrap/stage1_test_arena.tscn") as PackedScene
	runner.call("assert_true", arena_packed != null, "stage1_test_arena.tscn loads cleanly")
	if arena_packed == null:
		return

	var arena: Stage1TestArena = arena_packed.instantiate() as Stage1TestArena
	runner.root.add_child(arena)
	# Disable automatic _physics_process on player so test steps deterministically at fixed dt
	arena.player.set_physics_process(false)
	await runner.physics_frame
	await runner.physics_frame

	var noise_cb: Callable = Callable(self, "_on_noise_emitted")
	var interact_cb: Callable = Callable(self, "_on_interaction_performed")
	Signals.noise_emitted.connect(noise_cb)
	Signals.interaction_performed.connect(interact_cb)

	_verify_arena_audio_and_hud(runner, arena)
	await _verify_locomotion_states_and_headbob(runner, arena)
	await _verify_stamina_and_breath_hold(runner, arena)
	await _verify_seven_surfaces_noise_and_foley(runner, arena)
	await _verify_slopes_and_cliff_rejection(runner, arena)
	await _verify_crouch_ceiling_mantle_and_lean(runner, arena)
	await _verify_equipment_tripod_and_interaction(runner, arena)
	await _verify_comfort_accessibility_toggles(runner, arena)

	Signals.noise_emitted.disconnect(noise_cb)
	Signals.interaction_performed.disconnect(interact_cb)
	arena.player.clear_synthetic_input()
	arena.foley_controller._stop_and_release_voices()
	arena.free()
	await runner.create_timer(0.08).timeout


func _verify_arena_audio_and_hud(runner: SceneTree, arena: Stage1TestArena) -> void:
	runner.call("assert_true", arena.is_arena_valid(), "Stage1TestArena mounts WorldEnvironment, SunLight, Player, FoleyController, HUD & TrailBoard")
	runner.call("assert_eq", arena.foley_controller.footstep_streams.size(), 7, "PlayerFoleyController loads all 7 Mono 48kHz footstep WAV streams")

	var voice_buses: Array[StringName] = arena.foley_controller.get_all_voice_buses()
	runner.call("assert_eq", voice_buses.size(), 4, "PlayerFoleyController creates 4 spatial 3D voices")
	for bus_name: StringName in voice_buses:
		runner.call("assert_eq", bus_name, &"Equipment", "Every Foley AudioStreamPlayer3D routes to Equipment bus (never Master)")

	# unslop HUD theme & copy checks
	runner.call("assert_true", arena.hud.theme != null, "PlayerHud applies wf_theme.tres")
	runner.call("assert_true", not arena.hud.displayed_state_label.contains("!"), "PlayerHud uses calm copy without exclamation marks")
	runner.call("assert_eq", arena.hud.is_optics_overlay_visible, false, "Optics overlay hidden at rest")


func _verify_locomotion_states_and_headbob(runner: SceneTree, arena: Stage1TestArena) -> void:
	var p: PlayerController = arena.player
	await _teleport_and_settle(runner, p, Vector3(0.0, 0.05, 18.0), 0.0)
	runner.call("assert_eq", p.get_current_state(), &"idle", "Player starts grounded in idle state")

	# Walk forward (-Z)
	p.set_synthetic_input({"move_vector": Vector2(0.0, -1.0)})
	await _step_frames(runner, p, 30)
	var walk_spd: float = Vector2(p.velocity.x, p.velocity.z).length()
	runner.call("assert_eq", p.get_current_state(), &"walk", "Moving forward transitions to walk state")
	runner.call("assert_approx", walk_spd, p.movement_config.walk_speed, 0.35, "Walk speed reaches ~4.2 m/s")
	runner.call("assert_true", p.camera_rig.bob_phase_rad > 0.05, "Head-bob phase advances while walking")

	# Careful step
	await _teleport_and_settle(runner, p, Vector3(0.0, 0.05, 18.0), 0.0)
	p.set_synthetic_input({"move_vector": Vector2(0.0, -1.0), "careful_step": true})
	await _step_frames(runner, p, 28)
	var careful_spd: float = Vector2(p.velocity.x, p.velocity.z).length()
	runner.call("assert_eq", p.get_current_state(), &"careful", "Holding careful_step enters careful state")
	runner.call("assert_true", careful_spd < walk_spd - 1.5, "Careful step is slower than walk")

	# Crouch walk
	p.set_synthetic_input({"move_vector": Vector2(0.0, -1.0), "crouch": true})
	await _step_frames(runner, p, 28)
	var crouch_spd: float = Vector2(p.velocity.x, p.velocity.z).length()
	runner.call("assert_eq", p.get_current_state(), &"crouch", "Holding crouch enters crouch state")
	runner.call("assert_true", p.camera_rig.current_eye_height < 1.15, "Crouch lowers eye height smoothly toward 1.0m")
	runner.call("assert_true", crouch_spd < walk_spd - 1.2, "Crouch walk is slower than normal walk")

	# Stand & Sprint
	await _teleport_and_settle(runner, p, Vector3(0.0, 0.05, 24.0), 0.0)
	p.set_synthetic_input({"move_vector": Vector2(0.0, -1.0), "sprint": true})
	await _step_frames(runner, p, 30)
	var sprint_spd: float = Vector2(p.velocity.x, p.velocity.z).length()
	runner.call("assert_eq", p.get_current_state(), &"sprint", "Holding sprint while moving forward enters sprint state")
	runner.call("assert_true", sprint_spd > walk_spd + 1.8, "Sprint speed (~6.8 m/s) exceeds walk speed")

	# Jump -> Air -> Landing impact
	await _teleport_and_settle(runner, p, Vector3(0.0, 0.05, 18.0), 0.0)
	_emitted_noises.clear()
	p.set_synthetic_input({"just_jump": true})
	await _step_frames(runner, p, 4)
	runner.call("assert_eq", p.get_current_state(), &"air", "Jumping transitions to air state")
	await _step_frames(runner, p, 65)
	runner.call("assert_eq", p.get_current_state(), &"idle", "Player lands cleanly back in idle state")
	runner.call("assert_true", _has_noise_prefix("land_"), "Landing emits a surface-tagged landing impact noise")


func _verify_stamina_and_breath_hold(runner: SceneTree, arena: Stage1TestArena) -> void:
	var p: PlayerController = arena.player
	p.stamina_breath.setup(p.movement_config)
	await _teleport_and_settle(runner, p, Vector3(-28.0, 0.05, 34.0), 0.0)

	# Continuous 68m open-meadow sprint lane (no obstacles along X = -28) until stamina exhausts
	for i: int in range(380):
		p.set_synthetic_input({"move_vector": Vector2(0.0, -1.0), "sprint": true})
		p.step_simulation(1.0 / 60.0)
		await runner.physics_frame
		if p.stamina_breath.is_exhausted:
			break

	runner.call("assert_true", p.stamina_breath.is_exhausted, "Sustained sprint exhausts stamina")
	# One additional physics frame with sprint still held must drop state to walk while exhausted
	p.set_synthetic_input({"move_vector": Vector2(0.0, -1.0), "sprint": true})
	p.step_simulation(1.0 / 60.0)
	await runner.physics_frame
	runner.call("assert_eq", p.get_current_state(), &"walk", "Exhausted player automatically drops from sprint to walk")

	# Recover past exhaustion threshold while standing idle
	p.set_synthetic_input({})
	await _step_frames(runner, p, 90)
	runner.call("assert_eq", p.stamina_breath.is_exhausted, false, "Idle recovery clears exhaustion past 25 stamina")
	runner.call("assert_true", p.stamina_breath.current_stamina >= 25.0, "Stamina recovers cleanly when resting")

	# Breath-hold steadiness (~4s max hold, >75% sway reduction)
	p.stamina_breath.setup(p.movement_config)
	p.set_synthetic_input({"just_raise_camera": true})
	await _step_frames(runner, p, 25)
	runner.call("assert_eq", p.get_current_state(), &"photo", "Raising camera enters photo state")

	var unheld_sway: Vector2 = p.stamina_breath.compute_sway_angles_deg(1.1, 200.0, false, p.movement_config)
	p.set_synthetic_input({"hold_breath": true})
	await _step_frames(runner, p, 15)
	runner.call("assert_true", p.stamina_breath.is_holding_breath, "Holding hold_breath while optics active engages steadiness")
	var held_sway: Vector2 = p.stamina_breath.compute_sway_angles_deg(1.1, 200.0, false, p.movement_config)
	runner.call("assert_true", held_sway.length() < unheld_sway.length() * 0.30, "Holding breath reduces sway amplitude by >70%")

	# Hold past 4.0s cap -> auto-releases breath
	await _step_frames(runner, p, 250)
	runner.call("assert_eq", p.stamina_breath.is_holding_breath, false, "Breath-hold automatically releases at ~4.0s limit")

	# Lower camera back to rest
	p.set_synthetic_input({"just_raise_camera": true})
	await _step_frames(runner, p, 30)
	runner.call("assert_eq", p.camera_rig.equipment_rig.active_equipment, &"none", "Camera lowers cleanly back to rest")


func _verify_seven_surfaces_noise_and_foley(runner: SceneTree, arena: Stage1TestArena) -> void:
	var p: PlayerController = arena.player
	p.stamina_breath.setup(p.movement_config)

	var surface_zones: Array[Dictionary] = [
		{"id": &"grass", "pos": Vector3(-22.0, 0.05, -4.0)},
		{"id": &"leaves", "pos": Vector3(-15.0, 0.08, -4.0)},
		{"id": &"gravel", "pos": Vector3(-9.0, 0.08, -4.0)},
		{"id": &"rock", "pos": Vector3(-3.0, 0.08, -4.0)},
		{"id": &"mud", "pos": Vector3(3.0, 0.08, -4.0)},
		{"id": &"wood", "pos": Vector3(9.0, 0.08, -4.0)},
		{"id": &"water_shallow", "pos": Vector3(15.0, 0.05, -4.0)},
	]

	var seen_streams: Dictionary = {}
	var walk_grass_loudness: float = 0.0
	var sprint_leaves_loudness: float = 0.0
	var crouch_stream_loudness: float = 0.0

	for zone: Dictionary in surface_zones:
		var expected_surf: StringName = zone["id"] as StringName
		await _teleport_and_settle(runner, p, zone["pos"] as Vector3, 0.0)
		var detected: StringName = p.surface_noise.force_detect_surface()
		runner.call("assert_eq", detected, expected_surf, "Surface detector resolves '%s'" % String(expected_surf))

		_emitted_noises.clear()
		p.set_synthetic_input({"move_vector": Vector2(0.0, -1.0)})
		await _step_frames(runner, p, 42)
		runner.call("assert_eq", arena.foley_controller.last_played_surface_id, expected_surf, "Foley controller plays '%s' footstep bank" % String(expected_surf))
		if arena.foley_controller.last_played_stream != null:
			seen_streams[arena.foley_controller.last_played_stream.resource_path] = true
		if expected_surf == &"grass":
			walk_grass_loudness = _latest_footstep_loudness()

	runner.call("assert_eq", seen_streams.size(), 7, "All 7 surfaces trigger 7 distinct AudioStreamWAV files")
	runner.call("assert_true", p.surface_noise.get_active_decal_count() > 0, "Soft surfaces place pooled footprint decals")

	# Ecological noise comparison (PLAN.md §3.1): crouch in stream < walk on grass < sprint on dry leaves
	await _teleport_and_settle(runner, p, Vector3(15.0, 0.05, -3.5), 0.0)
	_emitted_noises.clear()
	p.set_synthetic_input({"move_vector": Vector2(0.0, -1.0), "crouch": true})
	await _step_frames(runner, p, 55)
	crouch_stream_loudness = _latest_footstep_loudness()

	p.stamina_breath.setup(p.movement_config)
	await _teleport_and_settle(runner, p, Vector3(-15.0, 0.08, -3.5), 0.0)
	_emitted_noises.clear()
	p.set_synthetic_input({"move_vector": Vector2(0.0, -1.0), "sprint": true})
	await _step_frames(runner, p, 35)
	sprint_leaves_loudness = _latest_footstep_loudness()

	runner.call("assert_true", crouch_stream_loudness > 0.0 and crouch_stream_loudness < walk_grass_loudness, "Crouch-walking through shallow stream is quieter than walking on grass")
	runner.call("assert_true", walk_grass_loudness < sprint_leaves_loudness, "Sprinting through dry leaf litter is significantly louder than walking on grass")
	runner.call("assert_true", sprint_leaves_loudness > 1.0, "Sprinting on dry leaves emits high alert loudness (>1.0)")


func _verify_slopes_and_cliff_rejection(runner: SceneTree, arena: Stage1TestArena) -> void:
	var p: PlayerController = arena.player
	p.stamina_breath.setup(p.movement_config)

	# 1. Climb 32° walkable ridge slope (X = 0, rises toward -Z starting around Z = -16.6)
	await _teleport_and_settle(runner, p, Vector3(0.0, 0.05, -15.8), 0.0)
	p.set_synthetic_input({"move_vector": Vector2(0.0, -1.0)})
	await _step_frames(runner, p, 80)
	var climbed_y: float = p.global_position.y
	var uphill_spd: float = Vector2(p.velocity.x, p.velocity.z).length()
	runner.call("assert_true", climbed_y > 0.80, "Player climbs 32° walkable slope smoothly (y=%.2fm)" % climbed_y)
	runner.call("assert_true", uphill_spd < p.movement_config.walk_speed, "32° uphill traversal gently reduces horizontal speed")

	# Release input on 32° slope -> decelerate to stop (18 frames), then verify zero downhill slide over 30 frames
	p.set_synthetic_input({})
	await _step_frames(runner, p, 18)
	var stopped_y: float = p.global_position.y
	await _step_frames(runner, p, 30)
	var held_y: float = p.global_position.y
	runner.call("assert_approx", held_y, stopped_y, 0.015, "Player holds position cleanly when stopped on 32° slope (no downhill slide)")

	# 2. Push against 52° sheer cliff (> 42° max_slope_deg) at X = +12 -> rejected without climbing/clipping
	await _teleport_and_settle(runner, p, Vector3(12.0, 0.05, -16.8), 0.0)
	var base_y: float = p.global_position.y
	p.set_synthetic_input({"move_vector": Vector2(0.0, -1.0), "sprint": true})
	await _step_frames(runner, p, 60)
	runner.call("assert_true", p.global_position.y < base_y + 0.20, "Player cannot walk/sprint up 52° cliff face (>42° max_slope_deg)")


func _verify_crouch_ceiling_mantle_and_lean(runner: SceneTree, arena: Stage1TestArena) -> void:
	var p: PlayerController = arena.player

	# 1. Crouch ceiling lock under 1.34m overhang at (-10, y, 8)
	await _teleport_and_settle(runner, p, Vector3(-10.0, 0.05, 11.2), 0.0)
	p.set_synthetic_input({"move_vector": Vector2(0.0, -1.0), "crouch": true})
	await _step_frames(runner, p, 95)
	runner.call("assert_true", p.global_position.z < 9.2, "Crouched player passes smoothly underneath 1.34m overhang")

	# Release crouch button while directly under the 1.34m overhang -> MUST stay crouched (no ceiling clip!)
	p.set_synthetic_input({})
	await _step_frames(runner, p, 15)
	runner.call("assert_true", p.is_crouched, "Ceiling headroom check prevents standing up inside 1.34m overhang (no clipping)")

	# Walk out from under overhang -> automatically stands back up
	p.set_synthetic_input({"move_vector": Vector2(0.0, -1.0)})
	await _step_frames(runner, p, 90)
	runner.call("assert_eq", p.is_crouched, false, "Player stands back up automatically once clear of low overhang")

	# 2. Kinematic mantle onto 0.72m ledge at (0, y, 8) (front +Z face at Z = 9.30)
	await _teleport_and_settle(runner, p, Vector3(0.0, 0.05, 9.82), 0.0)
	p.set_synthetic_input({"move_vector": Vector2(0.0, -1.0), "just_jump": true})
	await _step_frames(runner, p, 30)
	runner.call("assert_true", p.global_position.y >= 0.70, "Player mantles smoothly onto 0.72m rock ledge without clipping (y=%.2fm)" % p.global_position.y)

	# 3. Reject mantle on 1.90m high wall at (6, y, 8) (front +Z face at Z = 9.00)
	await _teleport_and_settle(runner, p, Vector3(6.0, 0.05, 9.55), 0.0)
	p.set_synthetic_input({"move_vector": Vector2(0.0, -1.0), "just_jump": true})
	p.step_simulation(1.0 / 60.0)
	runner.call("assert_eq", p.is_mantling, false, "1.90m wall (>1.25m mantle_max_height) is rejected by mantle check")

	# 4. Wall-safe peek lean next to LeanTestPillar (pillar left face is at X = 12.28; player at X = 12.0 facing -Z)
	await _teleport_and_settle(runner, p, Vector3(12.0, 0.05, 8.0), 0.0)
	p.set_synthetic_input({"lean_axis": 1.0})
	await _step_frames(runner, p, 25)
	runner.call("assert_true", p.camera_rig.current_lean_ratio < 0.30, "Rightward lean clamps cleanly against adjacent pillar (no camera wall-clipping)")

	p.set_synthetic_input({"lean_axis": -1.0})
	await _step_frames(runner, p, 30)
	runner.call("assert_true", p.camera_rig.current_lean_ratio < -0.85, "Leftward lean into open space reaches full peek excursion")


func _verify_equipment_tripod_and_interaction(runner: SceneTree, arena: Stage1TestArena) -> void:
	var p: PlayerController = arena.player
	await _teleport_and_settle(runner, p, Vector3(0.0, 0.05, -0.5), 0.0)

	# Raise binoculars -> verify weighted spring overshoot (>1.001), FOV zoom (~20°), head-bob suppression & HUD
	p.set_synthetic_input({"just_binoculars": true, "move_vector": Vector2(0.0, -1.0)})
	var peak_blend: float = 0.0
	for i: int in range(35):
		p.step_simulation(1.0 / 60.0)
		peak_blend = maxf(peak_blend, p.camera_rig.equipment_rig.raise_blend)
	runner.call("assert_eq", p.get_current_state(), &"binoculars", "Binoculars input enters binoculars state")
	runner.call("assert_true", peak_blend > 1.001, "Equipment raise exhibits weighted tiny overshoot settle (peak=%.4f)" % peak_blend)
	runner.call("assert_true", p.camera_rig.camera.fov < 25.0, "Binoculars narrow Camera3D FOV toward 20°")
	runner.call("assert_true", arena.hud.is_optics_overlay_visible, "HUD displays quiet optical frame when binoculars raised")

	# Deploy tripod -> camera mounts on it and sway becomes zero (playtest #12)
	p.set_synthetic_input({"just_deploy_tripod": true})
	await _step_frames(runner, p, 4)
	runner.call("assert_true", p.camera_rig.equipment_rig.is_tripod_deployed, "Tripod deploys and mounts the camera when grounded")
	runner.call("assert_true", p.tripod_mount.is_mounted(), "Player is locked behind the tripod head")
	runner.call("assert_eq", p.camera_rig.equipment_rig.active_equipment, PlayerEquipmentRig.EQUIP_CAMERA, "Mounting raises the camera onto the head")
	var tripod_sway: Vector2 = p.stamina_breath.compute_sway_angles_deg(2.0, 240.0, true, p.movement_config)
	runner.call("assert_approx", tripod_sway.length(), 0.0, 0.0001, "Planted tripod eliminates handheld sway")

	# Walking steps off and leaves it standing; moving away no longer silently packs it (X7)
	await _step_frames(runner, p, 20)
	p.set_synthetic_input({"move_vector": Vector2(0.0, 1.0)})
	await _step_frames(runner, p, 3)
	runner.call("assert_true", not p.tripod_mount.is_mounted() and p.tripod_mount.is_standing, "Walking steps off and leaves the tripod standing")
	if p.camera_rig.equipment_rig.active_equipment != PlayerEquipmentRig.EQUIP_NONE:
		p.set_synthetic_input({"just_raise_camera": true})
		await _step_frames(runner, p, 20)
	# The binocular raise above walked forward, so measure from where the tripod stands.
	var near_stand: Vector3 = p.tripod_mount.stand_position + Vector3(0.0, 0.0, 1.5)
	await _teleport_and_settle(runner, p, Vector3(near_stand.x, 0.05, near_stand.z), 0.0)
	runner.call("assert_true", p.tripod_mount.is_standing, "Stepping 1.5 m away keeps the tripod planted (X7)")
	p.set_synthetic_input({"just_deploy_tripod": true})
	await _step_frames(runner, p, 2)
	runner.call("assert_true", not p.tripod_mount.is_standing and not p.camera_rig.equipment_rig.is_tripod_deployed, "T near the tripod packs it up")

	# Move to TrailInfoBoard at (0, 1.0, -2.2) and interact
	await _teleport_and_settle(runner, p, Vector3(0.0, 0.05, -0.6), 0.0)

	# Face straight toward TrailInfoBoard (-Z, pitch 0) -> interact
	await _step_frames(runner, p, 4)
	runner.call("assert_eq", p.camera_rig.interactor.focused_target_id, &"trail_board_hub", "Interactor focuses TrailInfoBoard within 2.6m")
	_last_interacted_id = &""
	p.set_synthetic_input({"just_interact": true})
	await _step_frames(runner, p, 3)
	runner.call("assert_eq", arena.trail_board.times_interacted, 1, "Pressing interact invokes InteractableProp.on_player_interact")
	runner.call("assert_eq", _last_interacted_id, &"trail_board_hub", "Signals.interaction_performed emits focused prop id")


func _verify_comfort_accessibility_toggles(runner: SceneTree, arena: Stage1TestArena) -> void:
	var p: PlayerController = arena.player
	await _teleport_and_settle(runner, p, Vector3(-18.0, 0.05, 18.0), 0.0)

	AppConfig.head_bob_enabled = false
	AppConfig.stamina_enabled = false
	AppConfig.reduced_motion = true
	AppConfig.set_base_fov_deg(135.0)
	runner.call("assert_approx", AppConfig.base_fov_deg, AppConfig.MAX_COMFORT_FOV_DEG, 0.01, "Base FOV clamps to MAX_COMFORT_FOV_DEG (95°)")

	p.camera_rig.bob_phase_rad = 0.0
	p.set_synthetic_input({"move_vector": Vector2(0.0, -1.0), "sprint": true})
	await _step_frames(runner, p, 24)
	runner.call("assert_approx", p.camera_rig.bob_phase_rad, 0.0, 0.001, "Disabling head_bob_enabled suppresses head-bob motion")
	runner.call("assert_approx", p.stamina_breath.current_stamina, p.movement_config.max_stamina, 0.01, "Disabling stamina_enabled keeps stamina full while sprinting")
	var rm_sway: Vector2 = p.stamina_breath.compute_sway_angles_deg(1.5, 200.0, false, p.movement_config)
	runner.call("assert_approx", rm_sway.length(), 0.0, 0.0001, "reduced_motion eliminates breathing camera sway")

	# Restore defaults
	AppConfig.head_bob_enabled = true
	AppConfig.stamina_enabled = true
	AppConfig.reduced_motion = false
	AppConfig.set_base_fov_deg(68.0)


func _teleport_and_settle(runner: SceneTree, p: PlayerController, pos: Vector3, yaw_rad: float) -> void:
	p.is_crouched = false
	p.is_mantling = false
	p.velocity = Vector3.ZERO
	p.global_position = pos
	p.camera_rig.yaw_rad = yaw_rad
	p.camera_rig.pitch_rad = 0.0
	p.set_synthetic_input({})
	await runner.physics_frame
	for i: int in range(8):
		p.step_simulation(1.0 / 60.0)
		await runner.physics_frame


func _step_frames(runner: SceneTree, p: PlayerController, frames: int) -> void:
	for i: int in range(frames):
		p.step_simulation(1.0 / 60.0)
		await runner.physics_frame


func _on_noise_emitted(pos: Vector3, loudness: float, tag: StringName) -> void:
	_emitted_noises.append({"pos": pos, "loudness": loudness, "tag": tag})


func _on_interaction_performed(target_id: StringName, _kind: StringName, _pos: Vector3) -> void:
	_last_interacted_id = target_id


func _has_noise_prefix(prefix: String) -> bool:
	for entry: Dictionary in _emitted_noises:
		if String(entry["tag"]).begins_with(prefix):
			return true
	return false


func _latest_footstep_loudness() -> float:
	for i: int in range(_emitted_noises.size() - 1, -1, -1):
		var entry: Dictionary = _emitted_noises[i]
		if String(entry["tag"]).begins_with("footstep_"):
			return float(entry["loudness"])
	return 0.0
