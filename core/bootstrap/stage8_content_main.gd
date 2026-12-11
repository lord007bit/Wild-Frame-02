class_name Stage8ContentMain
extends Stage7VisualMain
## Stage 8 Content Expansion bootstrapper (`res://core/bootstrap/`, PLAN.md §13 Stage 8).
## Inherits the Stage 7 reserve and adds:
## - `ContentDirector`: 6 rare encounters (phase/weather/place gated) and 7 secret sites
##   with hints, discovery bonuses and journal notes; persisted in the `content` save section
## - `SecretSiteDressing`: snags, logs, moss-covered boulders around each secret site
## - Drivable Safari Cruiser: take the wheel (E at the driver door), W/S throttle,
##   A/D steer, Space handbrake, E to step out; fast travel still runs from the route
##   board and now plays the en-route intermission
## - In-game pause menu (Esc), autosave, and the `SceneDirector` launch request
##   (new / continue / load) issued by the front-end.

const AUTOSAVE_INTERVAL_SEC: float = 300.0
const ENTER_EXIT_GUARD_SEC: float = 0.4
const SEATED_EYE_HEIGHT_M: float = 0.72

var content_director: ContentDirector
var secret_dressing: SecretSiteDressing
var pause_layer: CanvasLayer
var pause_menu: PauseMenu

var _autosave_accum: float = 0.0
var _drive_guard: float = 0.0
var _shown_block_reason: String = ""
var _seated_eye_offset_y: float = 1.6


func _build_stage_extensions() -> void:
	super._build_stage_extensions()
	content_director = ContentDirector.new()
	content_director.name = "ContentDirector"
	content_director.progression = progression_manager
	content_director.wildlife_manager = wildlife_manager
	add_child(content_director)

	secret_dressing = SecretSiteDressing.new()
	secret_dressing.name = "SecretSiteDressing"
	add_child(secret_dressing)
	secret_dressing.build_all(Callable(reserve_world, "sample_ground_height"))

	_build_pause_layer()
	_apply_launch_request(SceneDirector.consume_launch_request())
	_announce_world_ready.call_deferred()


func _smoke_boot_message() -> String:
	return "[Stage8ContentMain] 4x4 km reserve + 18 species + rare encounters/secrets + drivable cruiser + front-end flow booted cleanly under Godot %s."


func _exit_tree() -> void:
	shutdown_cleanly()
	super._exit_tree()


func _build_pause_layer() -> void:
	pause_layer = CanvasLayer.new()
	pause_layer.name = "PauseLayer"
	pause_layer.layer = 40
	pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(pause_layer)
	pause_menu = PauseMenu.new()
	pause_menu.name = "PauseMenu"
	pause_menu.status_provider = Callable(self, "get_field_status")
	pause_menu.save_callback = Callable(self, "save_game_to_slot")
	pause_menu.blocker_provider = Callable(self, "is_panel_owning_escape")
	pause_layer.add_child(pause_menu)


func _announce_world_ready() -> void:
	# Give the terrain/foliage one rendered frame before the loading screen lifts.
	await get_tree().process_frame
	await get_tree().process_frame
	Signals.game_world_ready.emit(&"stage8_content_main")


func _apply_launch_request(req: Dictionary) -> void:
	var mode: StringName = req.get("mode", &"") as StringName
	if mode == &"new":
		GameClock.reset_for_new_expedition()
		if reserve_world != null and reserve_world.atmosphere_director != null:
			reserve_world.atmosphere_director.transition_weather(&"clear", 0.0, true)
			reserve_world.atmosphere_director.evaluate_immediate(0.0)
		Signals.hud_toast_requested.emit("Day 1 · dawn at the ranger camp. Esc opens the journal menu")
	elif mode == &"continue" or mode == &"load":
		var slot: StringName = req.get("slot_id", &"") as StringName
		if slot != &"" and load_game_from_slot(slot):
			Signals.hud_toast_requested.emit("Journal opened · %s" % str(SceneDirector.SLOT_LABELS.get(slot, String(slot))))
		else:
			Signals.hud_toast_requested.emit("That journal could not be read; starting a fresh expedition")
			GameClock.reset_for_new_expedition()


# --- Status & input ownership -------------------------------------------------------

func get_field_status() -> Dictionary:
	var pos: Vector3 = player.global_position if player != null else Vector3.ZERO
	return {
		"location": PoiCatalog.nearest_display_name(Vector2(pos.x, pos.z)),
		"day": GameClock.day_index,
		"clock": GameClock.format_clock_hhmm(),
		"phase": String(GameClock.get_phase()),
		"weather": String(GameClock.weather_id),
		"frames": camera_system.gallery_store.records.size() if camera_system != null else 0,
		"rank": UpgradeCatalog.compute_rank_title(progression_manager.reputation) if progression_manager != null else "",
	}


func is_panel_owning_escape() -> bool:
	return (gps_map != null and gps_map.is_map_open) \
		or (field_guide_panel != null and field_guide_panel.is_guide_open) \
		or (gallery_panel != null and gallery_panel.visible)


func is_driving() -> bool:
	return safari_cruiser != null and safari_cruiser.is_driving


# --- Frame ---------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_drive_guard = maxf(_drive_guard - delta, 0.0)
	if is_driving():
		_tick_driving(delta)
	_autosave_accum += delta
	if _autosave_accum >= AUTOSAVE_INTERVAL_SEC:
		_autosave_accum = 0.0
		if save_game_to_slot(&"autosave"):
			Signals.hud_toast_requested.emit("Journal autosaved")


static func read_drive_input(fwd: bool, back: bool, left: bool, right: bool, brake: bool) -> Dictionary:
	return {
		"throttle": (1.0 if fwd else 0.0) - (1.0 if back else 0.0),
		"steer": (1.0 if right else 0.0) - (1.0 if left else 0.0),
		"handbrake": brake,
	}


func _tick_driving(delta: float) -> void:
	var input: Dictionary = {}
	if not is_panel_owning_escape():
		input = read_drive_input(Input.is_action_pressed(&"move_forward"), Input.is_action_pressed(&"move_backward"),
			Input.is_action_pressed(&"move_left"), Input.is_action_pressed(&"move_right"), Input.is_action_pressed(&"jump"))
	var yaw_delta: float = safari_cruiser.drive_step(input, delta)
	surface_block_reason(safari_cruiser.last_block_reason)
	if player != null and player.camera_rig != null:
		player.camera_rig.apply_look_delta(yaw_delta, 0.0)
	_seat_player()
	if not is_panel_owning_escape() and InputMap.has_action(&"vehicle_camera") and Input.is_action_just_pressed(&"vehicle_camera"):
		cycle_vehicle_camera()
	if _drive_guard <= 0.0 and Input.is_action_just_pressed(&"interact"):
		try_leave_wheel()


## `C` at the wheel: Cabin → Chase → Trackside → Cabin (playtest #18).
func cycle_vehicle_camera() -> StringName:
	if safari_cruiser == null or safari_cruiser.camera_rig == null:
		return &""
	var view: StringName = safari_cruiser.camera_rig.cycle_view()
	Signals.hud_toast_requested.emit("Camera: %s" % String(view).capitalize())
	return view


## Tell the driver once why the jeep stopped (fence, deep water, grade, obstacle).
func surface_block_reason(reason: String) -> void:
	if reason == _shown_block_reason:
		return
	_shown_block_reason = reason
	if not reason.is_empty():
		Signals.hud_toast_requested.emit(reason)


# --- Driving -------------------------------------------------------------------------

func take_the_wheel() -> bool:
	if safari_cruiser == null or player == null or is_driving() or SceneDirector.is_intermission_active:
		return false
	if player.camera_rig != null and player.camera_rig.camera != null:
		_seated_eye_offset_y = player.camera_rig.camera.global_position.y - player.global_position.y
	safari_cruiser.begin_driving()
	player.set_seated(true)
	_seat_player()
	if player.camera_rig != null:
		var face: float = safari_cruiser.yaw_rad - player.camera_rig.yaw_rad
		player.camera_rig.apply_look_delta(wrapf(face, -PI, PI), -player.camera_rig.pitch_rad)
	_drive_guard = ENTER_EXIT_GUARD_SEC
	Signals.hud_toast_requested.emit("W/S throttle · A/D steer · Space handbrake · C camera · E to step out")
	return true


func try_leave_wheel() -> bool:
	if not is_driving():
		return false
	if not safari_cruiser.can_exit():
		Signals.hud_toast_requested.emit("Slow down to step out of the cruiser")
		return false
	if not safari_cruiser.has_clear_exit():
		Signals.hud_toast_requested.emit("No room to step out here: move the cruiser")
		return false
	safari_cruiser.end_driving()
	player.set_seated(false)
	player.global_position = safari_cruiser.get_exit_world_position()
	player.velocity = Vector3.ZERO
	_drive_guard = ENTER_EXIT_GUARD_SEC
	var stop: StringName = safari_cruiser.current_stop_id
	if stop != &"":
		Signals.hud_toast_requested.emit("Parked at %s" % str(PoiCatalog.get_definition(stop).get("display_name", stop)))
	return true


func _seat_player() -> void:
	if player == null or safari_cruiser == null:
		return
	var seat: Vector3 = safari_cruiser.get_seat_world_position()
	player.global_position = seat + Vector3(0.0, SEATED_EYE_HEIGHT_M - _seated_eye_offset_y, 0.0)
	player.velocity = Vector3.ZERO


# --- Interactions & fast travel -----------------------------------------------------

func _on_interaction_performed(target_id: StringName, kind: StringName, world_pos: Vector3) -> void:
	if SceneDirector.is_intermission_active or is_driving():
		return
	if kind == SafariCruiserVehicle.KIND_TAKE_WHEEL:
		take_the_wheel()
	elif kind == SafariCruiserVehicle.KIND_DRIVE:
		fast_travel_with_intermission()
	else:
		super._on_interaction_performed(target_id, kind, world_pos)


## Route-board fast travel: the en-route intermission covers the jump, then the Stage 7
## travel runs underneath (clock advance, wildlife flush, deck placement).
func fast_travel_with_intermission(poi_id: StringName = &"") -> bool:
	if safari_cruiser == null:
		return false
	var dest: StringName = poi_id if poi_id != &"" else safari_cruiser.pick_next_destination(_discovered_poi_ids())
	if dest == &"" or not PoiCatalog.has_poi(dest):
		Signals.hud_toast_requested.emit("Discover another landmark to unlock a Safari Cruiser route")
		return false
	SceneDirector.play_intermission(build_route_info(dest), func() -> void: drive_safari_cruiser(dest))
	return true


func build_route_info(dest: StringName) -> Dictionary:
	var from_xz := Vector2(safari_cruiser.global_position.x, safari_cruiser.global_position.z)
	var def: Dictionary = PoiCatalog.get_definition(dest)
	var to_xz: Vector2 = def.get("xz", from_xz) as Vector2
	var dist_m: float = from_xz.distance_to(to_xz) * SafariCruiserVehicle.TRACK_WINDING_FACTOR
	var hours: float = dist_m / SafariCruiserVehicle.DRIVE_SPEED_MPS / 3600.0
	return {
		"from_name": PoiCatalog.nearest_display_name(from_xz),
		"to_name": str(def.get("display_name", dest)),
		"distance_km": dist_m / 1000.0,
		"minutes": hours * 60.0,
		"start_hour": GameClock.hour_24,
		"phase": String(GameClock.compute_phase_for_hour(GameClock.hour_24 + hours)),
	}


# --- Save -----------------------------------------------------------------------------

func build_full_save_payload() -> Dictionary:
	var payload: Dictionary = super.build_full_save_payload()
	if safari_cruiser != null:
		var p: Vector3 = safari_cruiser.global_position
		payload["vehicle"] = {
			"stop_id": String(safari_cruiser.current_stop_id),
			"driving": safari_cruiser.is_driving,
			"position": [p.x, p.y, p.z],
			"yaw_rad": safari_cruiser.yaw_rad,
		}
	if content_director != null:
		payload["content"] = content_director.to_save_dict()
	return payload


func apply_full_save_payload(payload: Dictionary) -> void:
	if is_driving():
		safari_cruiser.end_driving()
		player.set_seated(false)
	super.apply_full_save_payload(payload)
	var migrated: Dictionary = SaveSchemaMigrator.migrate_to_latest(payload)
	var vd: Dictionary = migrated.get("vehicle", {}) as Dictionary
	var pos_a: Array = vd.get("position", []) as Array
	var was_driving: bool = bool(vd.get("driving", false))
	# Restore exactly where the jeep was left (Stage 7 saves have no position and keep
	# the stop-based parking applied by the parent).
	if safari_cruiser != null and pos_a.size() == 3:
		safari_cruiser.place_free(Vector3(float(pos_a[0]), float(pos_a[1]), float(pos_a[2])), float(vd.get("yaw_rad", 0.0)))
	if content_director != null:
		content_director.apply_save_dict(migrated.get("content", {}) as Dictionary)
	if was_driving and pos_a.size() == 3:
		take_the_wheel()
