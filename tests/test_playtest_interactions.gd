extends RefCounted
## Playtest sprint, phase 1 (docs/PLAYTEST_AUDIT_REPORT.md #1-#10, X2-X6):
## structure colliders and stairs, doors, seats, pickups, telescope eyepiece, flashlight,
## interaction ray occlusion, and the pop-up blind placement + concealment flow.

var _picked: Array[StringName] = []
var _resolved: Array = []


func run(runner: SceneTree) -> void:
	_test_poi_structure_nodes(runner)
	_test_look_anchor_and_scope_fov(runner)
	await _test_tower_stairs_walkable(runner)
	await _test_seat_door_pickup(runner)
	await _test_interactor_blocked_by_walls(runner)
	await _test_portable_blind_flow(runner)


func _find(node: Node, node_name: String) -> Node:
	return node.find_child(node_name, true, false)


# --- Static build checks (no tree) -----------------------------------------------

func _test_poi_structure_nodes(runner: SceneTree) -> void:
	var cache: Dictionary = {}
	var tower: Node3D = PoiBuilder.build_poi_node(&"tower_nw", PoiCatalog.get_definition(&"tower_nw"), 0.0, cache)
	var lower: Node = _find(tower, "TowerStairsLower")
	runner.assert_true(lower != null and lower.has_meta(StructureColliderKit.STAIRS_META), "Tower lower flight has a stair ramp collider")
	runner.assert_true(_find(tower, "TowerDeck") != null, "Tower deck has a walkable collider")
	runner.assert_true(_find(tower, "TowerBasePad") == null, "Old 0.4 m tower base pad is gone (#2)")
	var scope: Node3D = _find(tower, "SpottingTelescope") as Node3D
	runner.assert_true(scope != null and absf(scope.position.y - 7.22) < 0.01, "Tower telescope stands on the lookout deck (X6)")
	tower.free()

	var camp: Node3D = PoiBuilder.build_poi_node(&"ranger_camp", PoiCatalog.get_definition(&"ranger_camp"), 0.0, cache)
	runner.assert_true(_find(camp, "CabinBodyCollider") == null, "Camp cabin is no longer a solid block (#7)")
	runner.assert_true(_find(camp, "CabinDoor") is DoorProp, "Camp cabin has a hinged door")
	runner.assert_true(_find(camp, "PorchChairA") is SeatProp, "Porch chairs are seats")
	runner.assert_true(_find(camp, "PhotographerBackpack") is PickupProp, "Backpack is a pickup (#4)")
	runner.assert_true(_find(camp, "CabinInteriorLamp") is OmniLight3D, "Cabin interior has a lamp")
	camp.free()

	var marsh: Node3D = PoiBuilder.build_poi_node(&"marsh_boardwalk", PoiCatalog.get_definition(&"marsh_boardwalk"), 0.0, cache)
	var vis: Node3D = marsh.get_node_or_null("LandmarkVisual") as Node3D
	runner.assert_true(vis == null or vis.position.is_equal_approx(Vector3.ZERO), "Boardwalk visual is no longer offset 11 m (#8)")
	runner.assert_true(_find(marsh, "BoardwalkDeck") != null, "Boardwalk deck collider matches the planks")
	marsh.free()

	var blind: Node3D = PoiBuilder.build_poi_node(&"lakeshore_blind", PoiCatalog.get_definition(&"lakeshore_blind"), 0.0, cache)
	var spur: Node = _find(blind, "ApproachBoardwalk")
	runner.assert_true(spur == null or _find(spur, "BoardwalkDeck") != null, "Lakeshore spur boardwalk has a collider (X4)")
	runner.assert_true(_find(blind, "PortBackWest") is SeatProp, "Lakeshore blind has viewing-port seats")
	blind.free()


func _test_look_anchor_and_scope_fov(runner: SceneTree) -> void:
	var rig := PlayerCameraRig.new()
	rig.set_look_anchor(0.0, deg_to_rad(30.0), deg_to_rad(20.0))
	rig.apply_look_delta(1.5, 1.0)
	runner.assert_true(absf(rig.yaw_rad) <= deg_to_rad(30.0) + 0.001, "Seat look is clamped around the anchor yaw")
	runner.assert_true(absf(rig.pitch_rad) <= deg_to_rad(20.0) + 0.001, "Seat look clamps pitch")
	rig.clear_look_anchor()
	rig.apply_look_delta(1.0, 0.0)
	runner.assert_true(rig.yaw_rad > deg_to_rad(31.0), "Look is free again after standing up")
	rig.free()
	var fov10: float = PlayerSeatController._fov_for_magnification(10.0)
	runner.assert_true(fov10 < AppConfig.base_fov_deg / 6.0, "10x telescope narrows the field of view")


# --- Tree tests ------------------------------------------------------------------

func _make_arena(runner: SceneTree) -> Node3D:
	var arena := Node3D.new()
	arena.name = "PlaytestArena"
	runner.root.add_child(arena)
	var ground := StaticBody3D.new()
	ground.collision_layer = AppConfig.LAYER_TERRAIN
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80.0, 1.0, 80.0)
	cs.shape = box
	cs.position = Vector3(0.0, -0.5, 0.0)
	ground.add_child(cs)
	arena.add_child(ground)
	return arena


func _make_player(arena: Node3D, pos: Vector3) -> PlayerController:
	var p := PlayerController.new()
	arena.add_child(p)
	p.set_physics_process(false)
	p.global_position = pos
	p.set_synthetic_input({})
	return p


func _step(runner: SceneTree, p: PlayerController, frames: int) -> void:
	for i: int in range(frames):
		p.step_simulation(1.0 / 60.0)
		await runner.physics_frame


func _test_tower_stairs_walkable(runner: SceneTree) -> void:
	var arena: Node3D = _make_arena(runner)
	var tower: Node3D = PoiBuilder.build_poi_node(&"tower_nw", PoiCatalog.get_definition(&"tower_nw"), 0.0, {})
	tower.position = Vector3.ZERO
	tower.rotation = Vector3.ZERO
	arena.add_child(tower)
	await runner.physics_frame
	var p: PlayerController = _make_player(arena, Vector3(2.23, 0.05, 3.6))
	p.camera_rig.yaw_rad = 0.0
	await _step(runner, p, 6)
	p.set_synthetic_input({"move_vector": Vector2(0.0, -1.0)})
	var max_y: float = 0.0
	for i: int in range(150):
		p.step_simulation(1.0 / 60.0)
		await runner.physics_frame
		max_y = maxf(max_y, p.global_position.y)
	runner.assert_true(max_y > 2.6, "Player walks up the tower's lower flight (max y=%.2f) (#2)" % max_y)
	arena.queue_free()
	await runner.process_frame


func _test_seat_door_pickup(runner: SceneTree) -> void:
	var arena: Node3D = _make_arena(runner)
	var p: PlayerController = _make_player(arena, Vector3(0.0, 0.05, 3.0))
	await _step(runner, p, 4)

	var seat := SeatProp.new()
	seat.seat_kind = &"bench"
	seat.eye_local = Vector3(0.0, 1.2, 0.0)
	seat.exit_local = Vector3(0.0, 0.05, 1.0)
	seat.yaw_limit_deg = 60.0
	var scs := CollisionShape3D.new()
	var sbox := BoxShape3D.new()
	sbox.size = Vector3(1.0, 0.45, 0.3)
	scs.shape = sbox
	seat.add_child(scs)
	seat.position = Vector3(0.0, 0.0, 1.5)
	arena.add_child(seat)
	await runner.physics_frame
	seat.on_player_interact(p)
	runner.assert_true(p.is_seated and p.seat_controller.active, "Interacting with a bench seats the player")
	runner.assert_true(seat.occupied and not seat.can_interact(), "Occupied seat stops offering a prompt")
	await _step(runner, p, 20)
	var eye: Vector3 = p.camera_rig.camera.global_position
	runner.assert_true(eye.distance_to(seat.get_eye_world_transform().origin) < 0.25, "Seated eye sits at the seat's eye point")
	p.set_synthetic_input({"just_interact": true})
	await _step(runner, p, 4)
	runner.assert_true(not p.is_seated, "E stands the player up")
	runner.assert_true(p.global_position.distance_to(seat.get_exit_world_position()) < 0.6, "Player stands at the seat exit")
	runner.assert_true(not seat.occupied, "Seat is free again")

	var door := DoorProp.new()
	door.leaf_size = Vector3(1.0, 2.0, 0.06)
	arena.add_child(door)
	door.on_player_interact(p)
	runner.assert_true(door.is_open and door.get_interaction_prompt() == "Close door", "Door opens and offers Close")
	for i: int in range(10):
		door._process(0.1)
	runner.assert_true(absf(door.rotation.y) > deg_to_rad(45.0), "Door leaf swings open")

	var pickup := PickupProp.new()
	pickup.item_id = &"photographer_backpack"
	arena.add_child(pickup)
	_picked.clear()
	var cb := func(item: StringName, _n: String, _pos: Vector3) -> void: _picked.append(item)
	Signals.item_picked_up.connect(cb)
	pickup.on_player_interact(p)
	Signals.item_picked_up.disconnect(cb)
	runner.assert_true(_picked.size() == 1 and _picked[0] == &"photographer_backpack", "Backpack pickup emits item_picked_up")
	arena.queue_free()
	await runner.process_frame


func _test_interactor_blocked_by_walls(runner: SceneTree) -> void:
	var arena: Node3D = _make_arena(runner)
	var p: PlayerController = _make_player(arena, Vector3(0.0, 0.05, 0.0))
	p.camera_rig.yaw_rad = 0.0
	var board := InteractableProp.new()
	board.interact_id = &"behind_wall"
	var bcs := CollisionShape3D.new()
	var bbox := BoxShape3D.new()
	bbox.size = Vector3(0.8, 1.6, 0.2)
	bcs.shape = bbox
	board.add_child(bcs)
	board.position = Vector3(0.0, 1.5, -2.2)
	arena.add_child(board)
	await _step(runner, p, 6)
	p.camera_rig.interactor.update_focus()
	runner.assert_eq(p.camera_rig.interactor.focused_target_id, &"behind_wall", "Interactor focuses an open prop")
	StructureColliderKit.add_box(arena, "Wall", Vector3(0.0, 1.5, -1.2), Vector3(3.0, 3.0, 0.2), &"wood")
	await runner.physics_frame
	p.camera_rig.interactor.update_focus()
	runner.assert_eq(p.camera_rig.interactor.focused_target_id, &"", "A wall hides props behind it (X2)")
	arena.queue_free()
	await runner.process_frame


func _test_portable_blind_flow(runner: SceneTree) -> void:
	var arena: Node3D = _make_arena(runner)
	var blind := PortableBlind.new()
	arena.add_child(blind)
	await runner.physics_frame
	var out: Array = []
	runner.assert_eq(blind.validate_placement(Vector3(0.0, 0.0, -2.0), 0.0, out), "", "Flat open ground accepts the blind")
	runner.assert_true(out.size() == 1 and absf((out[0] as Vector3).y) < 0.05, "Blind is grounded on the probed surface")

	var pm := ProgressionManager.new()
	arena.add_child(pm)
	pm.credits += 2000
	pm.reputation += 100
	pm.unlock_item(&"tool_portable_blind")
	Signals.player_heading_changed.emit(0.0, Vector3(0.0, 0.0, 0.0))
	runner.assert_true(pm.request_portable_blind_toggle(), "P requests a blind placement")
	runner.assert_true(pm.is_portable_blind_deployed, "World validated and the blind is pitched")
	runner.assert_true(pm.portable_blind_world_pos.distance_to(Vector3(0.0, 0.0, -ProgressionManager.BLIND_PITCH_DISTANCE_M)) < 0.1, "Blind is pitched ahead of the player, not on top of them")
	runner.assert_true(blind.visible and blind.is_deployed, "Blind model is shown")

	var mgr := WildlifeSpawnManager.new()
	mgr.auto_populate_on_ready = false
	arena.add_child(mgr)
	Signals.player_seat_changed.emit(true, PortableBlind.SEAT_KIND)
	runner.assert_true(mgr._seated_in_hide, "Sitting inside the blind conceals the player")
	Signals.player_seat_changed.emit(false, PortableBlind.SEAT_KIND)
	runner.assert_true(not mgr._seated_in_hide, "Leaving the blind ends concealment")

	runner.assert_true(pm.request_portable_blind_toggle(), "P near the blind packs it")
	runner.assert_true(not pm.is_portable_blind_deployed and not blind.visible, "Blind packed and hidden")
	arena.queue_free()
	await runner.process_frame
