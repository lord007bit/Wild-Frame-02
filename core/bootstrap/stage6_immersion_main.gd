class_name Stage6ImmersionMain
extends Node3D
## Stage 6 playable sanctuary + full atmospheric/weather/audio immersion bootstrapper
## (`res://core/bootstrap/`, PLAN.md §6, §7, §10, §13 Stage 6, §23). Assembles:
## - `ReserveWorld` with `DayNightWeatherDirector` (8 HDRIs, 4 3D LUTs, 6 weather states,
##   Gerstner + raindrop-ripple water, wind-driven foliage, rain/mist `GPUParticles3D`)
## - `TrackingClueSpawner` & `WildlifeSpawnManager` (all 10 rigged `.glb` hero species)
## - `PlayerController`, `CameraSystem`, `ProgressionManager`, `SaveManager`
## - `PlayerFoleyController`, `UiAudioController`, `AmbientSoundscapeController`,
##   and `WildlifeAudioController` (36 curated `.wav` cues + 5 3D bird landmarks)
## - `PlayerHud`, `CameraViewfinderHud`, `GpsMapPanel`, `PhotoGalleryPanel`, `FieldGuidePanel`.

var reserve_world: ReserveWorld
var tracking_spawner: TrackingClueSpawner
var wildlife_manager: WildlifeSpawnManager
var player: PlayerController
var camera_system: CameraSystem
var progression_manager: ProgressionManager
var save_manager: SaveManager = SaveManager.new()
var foley: PlayerFoleyController
var ui_audio: UiAudioController
var ambient_soundscape: AmbientSoundscapeController
var wildlife_audio: WildlifeAudioController
var wildlife_call_audio: WildlifeCallAudioController
var music: MusicController
var hud_layer: CanvasLayer
var hud: PlayerHud
var viewfinder_hud: CameraViewfinderHud
var gps_map: GpsMapPanel
var gallery_panel: PhotoGalleryPanel
var field_guide_panel: FieldGuidePanel
var perf_monitor: PerfMonitor


func _ready() -> void:
	save_manager.configure("user://saves")

	perf_monitor = PerfMonitor.new()
	perf_monitor.name = "PerfMonitor"
	add_child(perf_monitor)

	var world_scene: PackedScene = load("res://world/reserve_world.tscn") as PackedScene
	if world_scene == null:
		SceneDirector.abort_game_load("res://world/reserve_world.tscn could not be loaded")
		return
	reserve_world = world_scene.instantiate() as ReserveWorld
	add_child(reserve_world)

	tracking_spawner = TrackingClueSpawner.new()
	tracking_spawner.name = "TrackingClueSpawner"
	tracking_spawner.height_sampler = Callable(reserve_world, "sample_ground_height")
	add_child(tracking_spawner)

	wildlife_manager = WildlifeSpawnManager.new()
	wildlife_manager.name = "WildlifeSpawnManager"
	add_child(wildlife_manager)

	var spawn_xz := Vector2(0.0, 14.0)
	var spawn_y: float = reserve_world.sample_ground_height(spawn_xz.x, spawn_xz.y) + 0.12

	var player_scene: PackedScene = load("res://player/player.tscn") as PackedScene
	if player_scene == null:
		SceneDirector.abort_game_load("res://player/player.tscn could not be loaded")
		return
	GraphicsSafety.trace("game: player, camera, wildlife, audio and HUD")
	player = player_scene.instantiate() as PlayerController
	player.position = Vector3(spawn_xz.x, spawn_y, spawn_xz.y)
	add_child(player)

	if reserve_world.terrain != null:
		reserve_world.terrain.set("clipmap_target", player)
		reserve_world.terrain.set("collision_target", player)

	camera_system = CameraSystem.new()
	camera_system.name = "CameraSystem"
	camera_system.source_camera = player.camera_rig.camera
	add_child(camera_system)

	progression_manager = ProgressionManager.new()
	progression_manager.name = "ProgressionManager"
	add_child(progression_manager)
	Signals.gear_unlocked.connect(_on_gear_unlocked)
	camera_system.set_unlocked_lenses(progression_manager.get_unlocked_lens_ids())

	_build_audio_controllers()
	_build_ui_layer()

	var yaw_deg: float = fposmod(-rad_to_deg(player.camera_rig.yaw_rad), 360.0) if player.camera_rig != null else 0.0
	Signals.player_heading_changed.emit(yaw_deg, player.global_position)
	if ambient_soundscape != null:
		ambient_soundscape.evaluate_mix_targets(true)

	_build_stage_extensions()

	if OS.get_cmdline_user_args().has("--smoke-boot"):
		await _render_smoke_frames()
		print(_smoke_boot_message() % Engine.get_version_info().get("string", "unknown"))
		shutdown_cleanly()
		get_tree().quit(0)


## `-- --smoke-boot --smoke-frames=N` keeps the assembled reserve on screen for N
## rendered frames before the clean-boot line (rendered CI smoke runs). Default 0.
func _render_smoke_frames() -> void:
	var frames: int = 0
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--smoke-frames="):
			frames = clampi(arg.trim_prefix("--smoke-frames=").to_int(), 0, 2000)
	if frames <= 0:
		return
	GraphicsSafety.trace("smoke: rendering %d frames of the reserve" % frames)
	for _i: int in range(frames):
		await get_tree().process_frame
	GraphicsSafety.trace("smoke: %d frames rendered, %d rendering-device failures" % [frames, GraphicsSafety.rd_failure_count])


## Hook for later-stage bootstrappers (e.g. `Stage7VisualMain`) to add systems after
## the Stage 6 sanctuary is fully assembled but before the smoke-boot exit.
func _build_stage_extensions() -> void:
	pass


func _smoke_boot_message() -> String:
	return "[Stage6ImmersionMain] 4x4 km reserve + 10 rigged species + day-night/weather/LUTs + 3D audio booted cleanly under Godot %s."


func _exit_tree() -> void:
	if Signals.gear_unlocked.is_connected(_on_gear_unlocked):
		Signals.gear_unlocked.disconnect(_on_gear_unlocked)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"quicksave"):
		if save_game_to_slot(&"quicksave"):
			Signals.hud_toast_requested.emit("Field progress saved [F5]")
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"quickload"):
		if load_game_from_slot(&"quicksave"):
			Signals.hud_toast_requested.emit("Field progress loaded [F9]")
		get_viewport().set_input_as_handled()
	elif event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if kev.pressed and not kev.echo:
			if kev.physical_keycode == KEY_F6:
				advance_field_rest_hours(3.0)
				get_viewport().set_input_as_handled()
			elif kev.physical_keycode == KEY_F7 and reserve_world != null and reserve_world.atmosphere_director != null:
				var next_w: StringName = reserve_world.atmosphere_director.cycle_next_weather()
				Signals.hud_toast_requested.emit("Weather shifted to %s [F7]" % String(next_w).capitalize())
				get_viewport().set_input_as_handled()


func advance_field_rest_hours(hours: float = 3.0) -> void:
	if GameClock == null:
		return
	GameClock.advance_hours(hours)
	if reserve_world != null and reserve_world.atmosphere_director != null:
		reserve_world.atmosphere_director.evaluate_immediate(0.0)
	if ambient_soundscape != null:
		ambient_soundscape.evaluate_mix_targets(true)
	Signals.hud_toast_requested.emit("Advanced field clock to %s (%s)" % [GameClock.format_clock_hhmm(), String(GameClock.get_phase()).capitalize()])


func build_full_save_payload() -> Dictionary:
	var payload: Dictionary = SaveSchemaMigrator.create_default_v1_payload()
	if GameClock != null:
		payload["world_clock"] = {
			"hour_24": GameClock.hour_24,
			"weather_id": String(GameClock.weather_id),
			"weather_intensity": GameClock.weather_intensity,
			"wind_dir_xz": [GameClock.wind_direction_xz.x, GameClock.wind_direction_xz.y],
			"wind_speed_mps": GameClock.wind_speed_mps,
		}
	if player != null:
		payload["player"] = {
			"position": [player.global_position.x, player.global_position.y, player.global_position.z],
			"yaw_rad": player.camera_rig.yaw_rad if player.camera_rig != null else 0.0,
			"pitch_rad": player.camera_rig.pitch_rad if player.camera_rig != null else 0.0,
			"is_crouched": player.is_crouched,
			"stamina": player.stamina_breath.current_stamina if player.stamina_breath != null else 100.0,
		}
	if camera_system != null:
		payload["camera"] = camera_system.to_settings_save_dict()
		var gal_list: Array[Dictionary] = []
		for rec: PhotoRecord in camera_system.gallery_store.records:
			gal_list.append(rec.to_metadata_dict())
		payload["gallery_records"] = gal_list
	if gps_map != null:
		payload["map_discovery"] = gps_map.to_save_dict()
	if progression_manager != null:
		payload["progression"] = progression_manager.to_save_dict()
	return payload


func apply_full_save_payload(payload: Dictionary) -> void:
	var migrated: Dictionary = SaveSchemaMigrator.migrate_to_latest(payload)

	var wc: Dictionary = migrated.get("world_clock", {}) as Dictionary
	if GameClock != null:
		GameClock.set_time_hours(float(wc.get("hour_24", 6.5)))
		var w_id := StringName(str(wc.get("weather_id", "clear")))
		var w_int: float = float(wc.get("weather_intensity", 0.0))
		if reserve_world != null and reserve_world.atmosphere_director != null:
			reserve_world.atmosphere_director.transition_weather(w_id, w_int, true)
		else:
			GameClock.set_weather(w_id, w_int)
		var wd: Array = wc.get("wind_dir_xz", [0.7071, 0.7071]) as Array
		if wd.size() == 2:
			GameClock.set_wind(Vector2(float(wd[0]), float(wd[1])), float(wc.get("wind_speed_mps", 2.8)))

	var pd: Dictionary = migrated.get("player", {}) as Dictionary
	if player != null:
		var pos_a: Array = pd.get("position", [0.0, 14.5, 14.0]) as Array
		if pos_a.size() == 3:
			player.global_position = Vector3(float(pos_a[0]), float(pos_a[1]), float(pos_a[2]))
		if player.camera_rig != null:
			player.camera_rig.yaw_rad = float(pd.get("yaw_rad", 0.0))
			player.camera_rig.pitch_rad = float(pd.get("pitch_rad", 0.0))
			player.camera_rig.rotation.y = player.camera_rig.yaw_rad
			if player.camera_rig.camera != null:
				player.camera_rig.camera.rotation.x = player.camera_rig.pitch_rad
		player.is_crouched = bool(pd.get("is_crouched", false))
		if player.stamina_breath != null:
			player.stamina_breath.current_stamina = float(pd.get("stamina", 100.0))

	if progression_manager != null:
		progression_manager.apply_save_dict(migrated.get("progression", {}) as Dictionary)

	if camera_system != null:
		if progression_manager != null:
			camera_system.set_unlocked_lenses(progression_manager.get_unlocked_lens_ids())
		camera_system.apply_settings_save_dict(migrated.get("camera", {}) as Dictionary)

	if gps_map != null:
		gps_map.apply_save_dict(migrated.get("map_discovery", {}) as Dictionary)

	if ambient_soundscape != null:
		ambient_soundscape.evaluate_mix_targets(true)

	if field_guide_panel != null and field_guide_panel.is_guide_open:
		field_guide_panel.refresh_all_tabs()


func save_game_to_slot(slot_id: StringName = &"slot_01") -> bool:
	return save_manager.save_payload_atomic(build_full_save_payload(), slot_id)


func load_game_from_slot(slot_id: StringName = &"slot_01") -> bool:
	var res: Dictionary = save_manager.load_payload(slot_id)
	if not bool(res.get("ok", false)):
		return false
	apply_full_save_payload(res["payload"] as Dictionary)
	return true


func shutdown_cleanly() -> void:
	if foley != null and foley.has_method(&"_stop_and_release_voices"):
		foley.call(&"_stop_and_release_voices")
	if ui_audio != null and ui_audio.has_method(&"_stop_and_release_voices"):
		ui_audio.call(&"_stop_and_release_voices")
	if music != null:
		music.stop_and_release()
	if wildlife_manager != null:
		wildlife_manager.clear_all_creatures()


func _build_audio_controllers() -> void:
	foley = PlayerFoleyController.new()
	foley.name = "PlayerFoleyController"
	add_child(foley)

	ui_audio = UiAudioController.new()
	ui_audio.name = "UiAudioController"
	add_child(ui_audio)

	ambient_soundscape = AmbientSoundscapeController.new()
	ambient_soundscape.name = "AmbientSoundscapeController"
	add_child(ambient_soundscape)

	wildlife_audio = WildlifeAudioController.new()
	wildlife_audio.name = "WildlifeAudioController"
	add_child(wildlife_audio)

	wildlife_call_audio = WildlifeCallAudioController.new()
	wildlife_call_audio.name = "WildlifeCallAudioController"
	add_child(wildlife_call_audio)

	music = MusicController.new(MusicController.MODE_GAME)
	music.name = "MusicController"
	add_child(music)


func _build_ui_layer() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.name = "HudLayer"
	add_child(hud_layer)

	var hud_scene: PackedScene = load("res://ui/hud/player_hud.tscn") as PackedScene
	hud = hud_scene.instantiate() as PlayerHud
	hud.suppress_camera_stub_overlay = true
	hud_layer.add_child(hud)

	var vf_scene: PackedScene = load("res://ui/camera/camera_viewfinder_hud.tscn") as PackedScene
	viewfinder_hud = vf_scene.instantiate() as CameraViewfinderHud
	hud_layer.add_child(viewfinder_hud)

	var map_scene: PackedScene = load("res://ui/map/gps_map_panel.tscn") as PackedScene
	gps_map = map_scene.instantiate() as GpsMapPanel
	hud_layer.add_child(gps_map)

	var gal_scene: PackedScene = load("res://ui/gallery/photo_gallery_panel.tscn") as PackedScene
	gallery_panel = gal_scene.instantiate() as PhotoGalleryPanel
	gallery_panel.favorite_toggle_callback = Callable(camera_system.gallery_store, "toggle_favorite")
	gallery_panel.delete_photo_callback = Callable(camera_system.gallery_store, "delete_photo")
	gallery_panel.pin_to_guide_callback = Callable(progression_manager, "pin_photo_to_species")
	gallery_panel.load_initial_records(camera_system.gallery_store.records)
	hud_layer.add_child(gallery_panel)

	var fg_scene: PackedScene = load("res://ui/field_guide/field_guide_panel.tscn") as PackedScene
	field_guide_panel = fg_scene.instantiate() as FieldGuidePanel
	field_guide_panel.snapshot_provider = Callable(progression_manager, "to_save_dict")
	field_guide_panel.unlock_item_callback = Callable(progression_manager, "unlock_item")
	field_guide_panel.equip_item_callback = Callable(progression_manager, "equip_item")
	hud_layer.add_child(field_guide_panel)


func _on_gear_unlocked(_item_id: StringName, category: StringName) -> void:
	if category == &"lens" and camera_system != null and progression_manager != null:
		camera_system.set_unlocked_lenses(progression_manager.get_unlocked_lens_ids())
