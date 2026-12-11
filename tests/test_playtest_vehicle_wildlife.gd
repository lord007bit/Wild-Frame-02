extends RefCounted
## Playtest sprint, phase 4 (docs/PLAYTEST_AUDIT_REPORT.md #17, #18, #28, X8, X9, X15):
## cruiser orientation and driver view, suspension smoothing, bone-driven wheels,
## safe exits, driving camera views, engine audio, per-species gait tuning, slope
## alignment, obstacle feelers and the smooth water-edge turn.


func run(runner: SceneTree) -> void:
	_test_cruiser_layout(runner)
	await _test_cruiser_driving_and_exit(runner)
	_test_vehicle_audio(runner)
	_test_locomotion_tuning(runner)
	await _test_creature_motion(runner)


func _test_cruiser_layout(runner: SceneTree) -> void:
	var seat: Vector3 = SafariCruiserVehicle.SEAT_LOCAL_POS
	runner.assert_true(seat.y > 1.2 and seat.y < 1.6, "Driver sits on the seat cushion, not inside the floor (#17)")
	runner.assert_true(seat.x < 0.0 and seat.z > -0.6 and seat.z < 0.3, "Driver seat is front-left, behind the windscreen")
	runner.assert_true(SafariCruiserVehicle.DECK_LOCAL_POS.z > 0.5, "Spotting deck is at the rear (X8)")
	runner.assert_true(SafariCruiserVehicle.WHEEL_LOCAL_XZ[0].y < 0.0 and absf(SafariCruiserVehicle.WHEEL_LOCAL_XZ[0].x) > 0.95, "Front wheels match the GLB track and wheelbase")
	runner.assert_true(InputMap.has_action(&"vehicle_camera"), "C is mapped to the driving camera (#18)")


func _test_cruiser_driving_and_exit(runner: SceneTree) -> void:
	var cruiser := SafariCruiserVehicle.new()
	# Dry ground well above the lake level (ReserveLayout.WATER_LEVEL_Y is 14 m).
	cruiser.height_sampler = func(_x: float, _z: float) -> float: return 20.6
	runner.root.add_child(cruiser)
	runner.assert_approx(cruiser.model_root.rotation.y, PI, 0.001, "The +Z-authored GLB is turned to face -Z (#17)")
	cruiser.global_position = Vector3(200.0, 0.0, 200.0)
	cruiser._fit_to_terrain(cruiser.global_position, 1.0 / 60.0)
	runner.assert_true(cruiser.global_position.y < 20.59 and cruiser.global_position.y >= 20.47, "Suspension eases onto a step instead of snapping (%.2f)" % cruiser.global_position.y)
	for i: int in range(90):
		cruiser._fit_to_terrain(cruiser.global_position, 1.0 / 60.0)
	runner.assert_approx(cruiser.global_position.y, 20.6, 0.01, "Suspension settles on the ground")

	cruiser.begin_driving()
	var spin0: float = cruiser.visual_rig.wheel_spin_rad
	for i: int in range(30):
		cruiser.drive_step({"throttle": 1.0, "steer": 0.6}, 1.0 / 60.0)
	if cruiser.visual_rig.skeleton != null:
		runner.assert_true(absf(cruiser.visual_rig.wheel_spin_rad - spin0) > 0.1, "Wheels roll with ground speed (#18)")
	for i: int in range(120):
		cruiser.drive_step({"handbrake": true}, 1.0 / 60.0)

	var rig: VehicleCameraRig = cruiser.camera_rig
	runner.assert_eq(rig.cycle_view(), VehicleCameraRig.VIEW_CHASE, "C switches to the chase camera")
	runner.assert_true(rig.camera.current, "Chase camera is live")
	rig.tick(0.1)
	runner.assert_true(rig.camera.global_position.distance_to(cruiser.global_position) > 4.0, "Chase camera sits behind the cruiser")
	runner.assert_eq(rig.cycle_view(), VehicleCameraRig.VIEW_TRACKSIDE, "C again switches to the trackside camera")
	runner.assert_eq(rig.cycle_view(), VehicleCameraRig.VIEW_CABIN, "C cycles back to the cabin view")
	runner.assert_true(not rig.camera.current, "Cabin view hands the camera back")

	var primary: Vector3 = cruiser.global_transform * SafariCruiserVehicle.EXIT_LOCAL_POS
	runner.assert_true(cruiser.get_exit_world_position().distance_to(primary) < 0.3, "Driver steps out by the driver door when it is clear")
	var wall := StaticBody3D.new()
	wall.collision_layer = AppConfig.LAYER_ENVIRONMENT_STATIC
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.2, 3.0, 1.2)
	cs.shape = box
	wall.add_child(cs)
	runner.root.add_child(wall)
	wall.global_position = primary + Vector3(0.0, 1.5, 0.0)
	await runner.physics_frame
	await runner.physics_frame
	runner.assert_true(not cruiser.is_exit_clear(Vector3(primary.x, 20.7, primary.z)), "A rock at the driver door blocks that exit (X9)")
	var exit_pos: Vector3 = cruiser.get_exit_world_position()
	runner.assert_true(exit_pos.distance_to(primary) > 1.0 and cruiser.is_exit_clear(exit_pos), "The driver steps out on a clear side instead (X9)")
	cruiser.end_driving()
	wall.queue_free()
	cruiser.queue_free()


func _test_vehicle_audio(runner: SceneTree) -> void:
	var audio := VehicleAudioController.new()
	runner.root.add_child(audio)
	runner.assert_true(audio.has_streams(), "Engine and tyre loops are present (#18)")
	Signals.vehicle_drive_state_changed.emit(true, 15.0)
	for i: int in range(60):
		audio.tick(0.05)
	runner.assert_true(audio.engine_pitch > 1.8 and audio.engine_db > VehicleAudioController.ENGINE_IDLE_DB, "Engine revs up with speed")
	runner.assert_true(audio.tyre_db > -20.0, "Tyre rumble rises with speed")
	Signals.vehicle_drive_state_changed.emit(false, 0.0)
	for i: int in range(80):
		audio.tick(0.05)
	runner.assert_true(audio.engine_db < -40.0, "Engine fades out after stepping out")
	audio.queue_free()


func _test_locomotion_tuning(runner: SceneTree) -> void:
	var moose: Vector3 = LocomotionTuning.sync_speeds(SpeciesCatalog.create_species_resource(SpeciesCatalog.ALL_SPECIES_IDS[0]))
	var any_differs: bool = false
	for sp_id: StringName in SpeciesCatalog.ALL_SPECIES_IDS:
		var s: Vector3 = LocomotionTuning.sync_speeds(SpeciesCatalog.create_species_resource(sp_id))
		runner.assert_true(s.x < s.y and s.y < s.z, "%s gait speeds rise walk < trot < run" % String(sp_id))
		if not s.is_equal_approx(moose):
			any_differs = true
	runner.assert_true(any_differs, "Clip sync speeds are per species, not one shared set (#28)")

	var sync := Vector3(1.6, 4.0, 9.0)
	var walk_trot: float = sqrt(sync.x * sync.y)
	runner.assert_eq(LocomotionTuning.select_gait(&"walk", walk_trot * 1.05, sync), &"walk", "Just past the walk/trot boundary stays walking (hysteresis)")
	runner.assert_eq(LocomotionTuning.select_gait(&"trot", walk_trot * 0.95, sync), &"trot", "Just under it stays trotting (hysteresis)")
	runner.assert_eq(LocomotionTuning.select_gait(&"walk", walk_trot * 1.2, sync), &"trot", "Clearly faster switches to trot")
	runner.assert_eq(LocomotionTuning.select_gait(&"idle", 12.0, sync), &"run", "A sprint from standing goes straight to run")
	runner.assert_approx(LocomotionTuning.playback_rate(&"walk", sync.x, sync), 1.0, 0.001, "At the sync speed the clip plays at 1x")

	var sp: SpeciesResource = SpeciesCatalog.create_species_resource(SpeciesCatalog.SPECIES_ROE_DEER)
	var rig: Dictionary = CreatureRigBuilder.build_visual_rig(sp)
	var root_node: Node3D = rig["root"] as Node3D
	runner.root.add_child(root_node)
	var ap: AnimationPlayer = rig.get("anim_player") as AnimationPlayer
	if ap != null:
		var s: Vector3 = rig["sync_speeds"] as Vector3
		CreatureRigBuilder.animate_rig(rig, 0.1, s.x, &"roam", false)
		runner.assert_approx(ap.get_playing_speed(), 1.0, 0.02, "Walk plays once at the walk sync speed (no double speed scale)")
	root_node.queue_free()


func _test_creature_motion(runner: SceneTree) -> void:
	var sp: SpeciesResource = SpeciesCatalog.create_species_resource(SpeciesCatalog.SPECIES_ROE_DEER)
	var c := Creature.new()
	c.species = sp
	c.auto_tick_in_physics = false
	c.setup_creature(sp, Vector3(-300.0, 0.0, -300.0), 77)
	runner.root.add_child(c)

	c.heading_xz = Vector2(0.0, -1.0)
	c.height_sampler = func(_x: float, z: float) -> float: return 0.3 * z
	runner.assert_approx(c.compute_ground_tilt().x, -atan(0.3), 0.02, "Facing downhill pitches the body nose-down (#28)")
	c.height_sampler = func(x: float, _z: float) -> float: return 0.3 * x
	runner.assert_approx(c.compute_ground_tilt().y, atan(0.3), 0.02, "A slope to the right rolls the body")

	# Water edge: stop and swing round, no instant 180° flip (X15).
	var shore_z: float = c.global_position.z - 0.01
	c.height_sampler = func(_x: float, z: float) -> float: return ReserveLayout.WATER_LEVEL_Y - 2.0 if z < shore_z else ReserveLayout.WATER_LEVEL_Y + 1.0
	c.velocity_xz = Vector2(0.0, -2.0)
	c._apply_kinematic_motion(1.0 / 60.0)
	runner.assert_true(c.heading_xz.dot(Vector2(0.0, -1.0)) > 0.9, "Reaching deep water does not flip the heading in one frame")
	for i: int in range(60):
		c._steer_toward_direction(Vector2(0.0, -1.0), sp.walk_speed_mps, 1.0 / 60.0)
		c._apply_kinematic_motion(1.0 / 60.0)
	runner.assert_true(c.heading_xz.dot(Vector2(0.0, -1.0)) < -0.5, "It turns away from the water over about a second")

	# Feelers: steer round a wall ahead.
	c._avoid_timer = 0.0
	c.height_sampler = func(_x: float, _z: float) -> float: return 1.0
	c.global_position = Vector3(-300.0, 1.0, -320.0)
	c.heading_xz = Vector2(0.0, -1.0)
	c.velocity_xz = Vector2.ZERO
	var wall := StaticBody3D.new()
	wall.collision_layer = AppConfig.LAYER_ENVIRONMENT_STATIC
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6.0, 3.0, 0.5)
	cs.shape = box
	wall.add_child(cs)
	runner.root.add_child(wall)
	wall.global_position = Vector3(-300.0, 2.0, -322.0)
	await runner.physics_frame
	await runner.physics_frame
	for i: int in range(30):
		c._steer_toward_direction(Vector2(0.0, -1.0), sp.walk_speed_mps, 1.0 / 60.0)
	runner.assert_true(absf(c.heading_xz.x) > 0.3, "A wall ahead makes the animal steer round it (#28)")
	wall.queue_free()
	c.queue_free()
