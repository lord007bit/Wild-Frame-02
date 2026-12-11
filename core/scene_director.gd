extends Node
## Front-end ↔ game flow (`SceneDirector` autoload, Stage 8). Owns:
## - the launch request (`new` / `continue` / `load <slot>`) consumed by the game scene
## - the threaded scene load behind the `LoadingScreen`, held until the world reports
##   `Signals.game_world_ready` (25 s safety timeout)
## - return-to-menu, the en-route `IntermissionScreen`, and save-slot summaries.

const FRONTEND_SCENE: String = "res://core/bootstrap/frontend_main.tscn"
const GAME_SCENE: String = "res://core/bootstrap/stage8_content_main.tscn"
const SAVE_DIR: String = "user://saves"
const GALLERY_INDEX: String = "user://gallery/gallery_index.json"
const SLOT_IDS: Array[StringName] = [&"autosave", &"quicksave", &"slot_01", &"slot_02", &"slot_03"]
const SLOT_LABELS: Dictionary = {
	&"autosave": "Autosave",
	&"quicksave": "Quicksave",
	&"slot_01": "Field Journal I",
	&"slot_02": "Field Journal II",
	&"slot_03": "Field Journal III",
}
## Fired as the loading screen goes up for a game (the front-end fades its music).
signal loading_started(mode: StringName)

const WORLD_READY_TIMEOUT_SEC: float = 25.0
const OVERLAY_LAYER: int = 90

var is_loading: bool = false
var is_intermission_active: bool = false
## When true the front-end opens straight on the main menu (returning from a game).
var skip_intro: bool = false

var _launch_request: Dictionary = {}
var _layer: CanvasLayer
var _loading: LoadingScreen
var _load_path: String = ""
var _load_progress: Array = []
var _awaiting_world: bool = false
var _world_ready_timeout: float = 0.0
var _world_reported_ready: bool = false
var _save_manager: SaveManager = SaveManager.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_save_manager.configure(SAVE_DIR)
	_layer = CanvasLayer.new()
	_layer.name = "SceneDirectorOverlay"
	_layer.layer = OVERLAY_LAYER
	add_child(_layer)
	Signals.game_world_ready.connect(_on_game_world_ready)


# --- Flow ---------------------------------------------------------------------------

## Begin a game: `mode` is &"new", &"continue" or &"load" (with `slot_id`).
func start_game(mode: StringName, slot_id: StringName = &"") -> void:
	if is_loading:
		return
	# A failing GPU driver would crash inside the load; restart on the safe renderer.
	if GraphicsSafety.intercept_map_load():
		return
	var slot: StringName = slot_id
	if mode == &"continue":
		slot = latest_save_slot()
		if slot == &"":
			mode = &"new"
	_launch_request = {"mode": mode, "slot_id": slot}
	loading_started.emit(mode)
	_begin_loading(GAME_SCENE)


## The game scene calls this once, after it is built.
func consume_launch_request() -> Dictionary:
	var req: Dictionary = _launch_request
	_launch_request = {}
	return req


func return_to_menu() -> void:
	if is_loading:
		return
	get_tree().paused = false
	skip_intro = true
	_launch_request = {}
	get_tree().change_scene_to_file(FRONTEND_SCENE)


func quit_game() -> void:
	get_tree().quit(0)


func _begin_loading(path: String) -> void:
	is_loading = true
	_load_path = path
	_loading = LoadingScreen.new()
	_loading.name = "LoadingScreen"
	_loading.gallery_records = read_gallery_records()
	_layer.add_child(_loading)
	_loading.fade_in(0.5)
	GraphicsSafety.mark_map_load_started(path)
	var err: Error = ResourceLoader.load_threaded_request(path, "PackedScene", false)
	if err != OK:
		# Never strand the player behind the loading screen: fall back to a blocking load.
		push_error("SceneDirector: threaded load request failed for %s (%d); loading synchronously." % [path, err])
		GraphicsSafety.trace("threaded load request failed (%d); loading synchronously" % err)
		_load_path = ""
		_swap_to_loaded_scene(load(path) as PackedScene)


func _process(delta: float) -> void:
	if _awaiting_world:
		_world_ready_timeout -= delta
		if _world_ready_timeout <= 0.0:
			if not _world_reported_ready:
				GraphicsSafety.trace("world-ready timeout after %.0f s; lifting the loading screen" % WORLD_READY_TIMEOUT_SEC)
			_finish_loading()
		return
	if not is_loading or _load_path.is_empty():
		return
	var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(_load_path, _load_progress)
	match status:
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if not _load_progress.is_empty():
				GraphicsSafety.trace_load_progress(float(_load_progress[0]))
				if _loading != null:
					_loading.set_progress(float(_load_progress[0]) * 0.86)
		ResourceLoader.THREAD_LOAD_LOADED:
			var packed: PackedScene = ResourceLoader.load_threaded_get(_load_path) as PackedScene
			GraphicsSafety.trace("game scene resources loaded (%s)" % ("ok" if packed != null else "null scene"))
			_load_path = ""
			if _loading != null:
				_loading.set_progress(0.9)
			_swap_to_loaded_scene(packed)
		_:
			push_error("SceneDirector: threaded load failed (%d); loading synchronously." % status)
			GraphicsSafety.trace("threaded load failed (status %d); loading synchronously" % status)
			var path: String = _load_path
			_load_path = ""
			_swap_to_loaded_scene(load(path) as PackedScene)


func _swap_to_loaded_scene(packed: PackedScene) -> void:
	await get_tree().process_frame
	if packed == null:
		# Unloadable scene: lift the loading screen so the menu underneath is usable again.
		push_error("SceneDirector: game scene could not be loaded; staying on the front-end.")
		GraphicsSafety.mark_map_load_finished("game scene could not be loaded")
		_launch_request = {}
		_finish_loading()
		return
	_awaiting_world = true
	_world_reported_ready = false
	_world_ready_timeout = WORLD_READY_TIMEOUT_SEC
	GraphicsSafety.trace("building the reserve")
	get_tree().change_scene_to_packed(packed)


func _on_game_world_ready(_scene_name: StringName) -> void:
	if _awaiting_world:
		_world_reported_ready = true
		GraphicsSafety.mark_map_load_finished("world ready", GraphicsSafety.SENTINEL_SETTLE_SEC)
		if _loading != null:
			_loading.set_progress(1.0)
		_world_ready_timeout = 0.35


## The game scene calls this when it cannot be built: lift the loading screen and go
## back to the menu instead of leaving the player on a half-built scene.
func abort_game_load(reason: String) -> void:
	push_error("SceneDirector: game load aborted: %s" % reason)
	GraphicsSafety.mark_map_load_finished("aborted: %s" % reason)
	_launch_request = {}
	_finish_loading()
	return_to_menu.call_deferred()


func _finish_loading() -> void:
	_awaiting_world = false
	is_loading = false
	if _loading != null:
		var ls: LoadingScreen = _loading
		_loading = null
		var tw: Tween = ls.fade_out(0.8)
		tw.finished.connect(ls.queue_free)


# --- Intermission -------------------------------------------------------------------

## Shows the en-route card; `on_covered` runs once the screen is fully opaque (swap the
## world underneath there). Headless: runs `on_covered` immediately.
func play_intermission(info: Dictionary, on_covered: Callable) -> void:
	if is_intermission_active:
		return
	if AppConfig.headless_mode:
		if on_covered.is_valid():
			on_covered.call()
		return
	is_intermission_active = true
	var screen := IntermissionScreen.new()
	screen.name = "IntermissionScreen"
	_layer.add_child(screen)
	screen.covered.connect(func() -> void:
		if on_covered.is_valid():
			on_covered.call()
	)
	screen.finished.connect(func() -> void:
		is_intermission_active = false
		screen.queue_free()
	)
	screen.start(info)


# --- Saves & gallery summaries ------------------------------------------------------

func list_save_slots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for sid: StringName in SLOT_IDS:
		if not _save_manager.has_save(sid):
			continue
		var res: Dictionary = _save_manager.peek_payload(sid)
		if not bool(res.get("ok", false)):
			continue
		var card: Dictionary = describe_payload(res["payload"] as Dictionary)
		card["slot_id"] = sid
		card["label"] = str(SLOT_LABELS.get(sid, String(sid)))
		out.append(card)
	return out


func latest_save_slot() -> StringName:
	var best: StringName = &""
	var best_iso: String = ""
	for card: Dictionary in list_save_slots():
		var iso: String = str(card.get("saved_at_iso", ""))
		if best == &"" or iso > best_iso:
			best = card["slot_id"] as StringName
			best_iso = iso
	return best


## The newest save's full payload (migrated), or {} when there are no journals yet.
## Menus read live progress from it (field guide, assignments, owned gear).
func latest_payload() -> Dictionary:
	var sid: StringName = latest_save_slot()
	if sid == &"":
		return {}
	var res: Dictionary = _save_manager.peek_payload(sid)
	if not bool(res.get("ok", false)):
		return {}
	return SaveSchemaMigrator.migrate_to_latest(res["payload"] as Dictionary)


func delete_save_slot(slot_id: StringName) -> void:
	_save_manager.delete_slot(slot_id)


static func describe_payload(payload: Dictionary) -> Dictionary:
	var migrated: Dictionary = SaveSchemaMigrator.migrate_to_latest(payload)
	var wc: Dictionary = migrated.get("world_clock", {}) as Dictionary
	var pd: Dictionary = migrated.get("player", {}) as Dictionary
	var prog: Dictionary = migrated.get("progression", {}) as Dictionary
	var content: Dictionary = migrated.get("content", {}) as Dictionary
	var pos_a: Array = pd.get("position", [0.0, 0.0, 0.0]) as Array
	var xz := Vector2(float(pos_a[0]), float(pos_a[2])) if pos_a.size() == 3 else Vector2.ZERO
	var hour: float = float(wc.get("hour_24", 6.5))
	var rep: int = int(prog.get("reputation", 0))
	return {
		"hour_24": hour,
		"clock": "%02d:%02d" % [int(hour) % 24, int(fposmod(hour, 1.0) * 60.0)],
		"phase": String(GameClock.compute_phase_for_hour(hour)),
		"weather": str(wc.get("weather_id", "clear")).replace("_", " "),
		"day": int(content.get("expedition_day", 1)),
		"location": PoiCatalog.nearest_display_name(xz),
		"frames": (migrated.get("gallery_records", []) as Array).size(),
		"credits": int(prog.get("credits", 0)),
		"reputation": rep,
		"rank": UpgradeCatalog.compute_rank_title(rep),
		"saved_at_iso": str(migrated.get("saved_at_iso", "")),
	}


## Gallery index records (metadata dicts), newest first.
static func read_gallery_records() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not FileAccess.file_exists(GALLERY_INDEX):
		return out
	var f: FileAccess = FileAccess.open(GALLERY_INDEX, FileAccess.READ)
	if f == null:
		return out
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		for item_v: Variant in (parsed as Dictionary).get("photos", []) as Array:
			if item_v is Dictionary:
				out.push_front(item_v as Dictionary)
	return out


static func latest_photo_record() -> Dictionary:
	var recs: Array[Dictionary] = read_gallery_records()
	return recs[0] if not recs.is_empty() else {}
