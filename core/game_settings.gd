extends Node
## Persistent player settings (`GameSettings` autoload; Stage 8, expanded in Stage 9).
## Every option drives a real system: audio buses, display server, viewport scaling and
## anti-aliasing, frame limit, the day-night director (brightness, volumetric fog,
## colour grading), the reserve environment (AO, bloom, quality preset), player look,
## FOV, head bob, stamina, handheld sway, the shutter flash and front-end film grain.
## Stored in `user://settings.cfg`.

const SETTINGS_PATH: String = "user://settings.cfg"
const SAVE_DEBOUNCE_SEC: float = 0.5
const BASE_MOUSE_SENSITIVITY: float = 0.0022

## Category ids in display order, with their page titles.
const CATEGORIES: Array[Array] = [
	["audio", "Audio"],
	["display", "Display"],
	["graphics", "Graphics"],
	["controls", "Camera & controls"],
	["accessibility", "Accessibility"],
]

## Frame-limit choices map onto `Engine.max_fps` (0 = unlimited).
const FRAME_LIMITS: Array[int] = [0, 30, 60, 120, 144]

## Ordered option specs used by the settings page (front-end and pause menu).
const OPTIONS: Array[Dictionary] = [
	{"key": "master_volume", "category": "audio", "label": "Master volume", "type": "slider", "min": 0.0, "max": 1.0, "step": 0.05, "default": 0.9},
	{"key": "music_volume", "category": "audio", "label": "Music", "type": "slider", "min": 0.0, "max": 1.0, "step": 0.05, "default": 0.7},
	{"key": "ambient_volume", "category": "audio", "label": "Ambience", "type": "slider", "min": 0.0, "max": 1.0, "step": 0.05, "default": 0.85},
	{"key": "wildlife_volume", "category": "audio", "label": "Wildlife calls", "type": "slider", "min": 0.0, "max": 1.0, "step": 0.05, "default": 0.9},
	{"key": "sfx_volume", "category": "audio", "label": "Effects & field gear", "type": "slider", "min": 0.0, "max": 1.0, "step": 0.05, "default": 0.9},
	{"key": "mute_in_background", "category": "audio", "label": "Mute when in background", "type": "toggle", "default": false},
	{"key": "window_mode", "category": "display", "label": "Window mode", "type": "choice", "choices": ["Windowed", "Borderless", "Fullscreen"], "default": 0},
	{"key": "resolution_scale", "category": "display", "label": "Resolution scale", "type": "slider", "min": 0.5, "max": 1.0, "step": 0.05, "default": 1.0},
	{"key": "vsync", "category": "display", "label": "V-Sync", "type": "toggle", "default": true},
	{"key": "frame_limit", "category": "display", "label": "Frame limit", "type": "choice", "choices": ["Unlimited", "30", "60", "120", "144"], "default": 0},
	{"key": "brightness", "category": "display", "label": "Brightness", "type": "slider", "min": 0.6, "max": 1.4, "step": 0.05, "default": 1.0},
	{"key": "renderer", "category": "graphics", "label": "Renderer", "type": "choice", "choices": ["Standard (Vulkan)", "Safe (OpenGL)"], "default": 0},
	{"key": "quality", "category": "graphics", "label": "Render quality", "type": "choice", "choices": ["Low", "Medium", "High", "Ultra"], "default": 2},
	{"key": "anti_aliasing", "category": "graphics", "label": "Anti-aliasing", "type": "choice", "choices": ["Off", "FXAA", "TAA"], "default": 1},
	{"key": "ambient_occlusion", "category": "graphics", "label": "Ambient occlusion", "type": "toggle", "default": true},
	{"key": "bloom", "category": "graphics", "label": "Bloom", "type": "toggle", "default": true},
	{"key": "volumetric_fog", "category": "graphics", "label": "Volumetric mist", "type": "toggle", "default": true},
	{"key": "color_grading", "category": "graphics", "label": "Colour grading", "type": "toggle", "default": true},
	{"key": "look_sensitivity", "category": "controls", "label": "Look sensitivity", "type": "slider", "min": 0.25, "max": 3.0, "step": 0.05, "default": 1.0},
	{"key": "viewfinder_sensitivity", "category": "controls", "label": "Viewfinder sensitivity", "type": "slider", "min": 0.25, "max": 1.5, "step": 0.05, "default": 0.8},
	{"key": "invert_y", "category": "controls", "label": "Invert look Y", "type": "toggle", "default": false},
	{"key": "field_of_view", "category": "controls", "label": "Field of view", "type": "slider", "min": 55.0, "max": 95.0, "step": 1.0, "default": 68.0},
	{"key": "head_bob", "category": "controls", "label": "Head bob", "type": "toggle", "default": true},
	{"key": "stamina", "category": "controls", "label": "Stamina & breath limits", "type": "toggle", "default": true},
	{"key": "reduced_motion", "category": "accessibility", "label": "Reduced motion", "type": "toggle", "default": false},
	{"key": "handheld_sway", "category": "accessibility", "label": "Handheld sway", "type": "slider", "min": 0.0, "max": 1.0, "step": 0.05, "default": 1.0},
	{"key": "shutter_flash", "category": "accessibility", "label": "Shutter blackout flash", "type": "toggle", "default": true},
	{"key": "film_grain", "category": "accessibility", "label": "Film grain on menus", "type": "toggle", "default": true},
]

var values: Dictionary = {}
var _applied_window_mode: int = -1
var _applied_vsync: int = -1
var _background_muted: bool = false
## Slider drags change values every frame; the file is written once they settle.
var _save_timer: Timer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_save_timer = Timer.new()
	_save_timer.one_shot = true
	_save_timer.wait_time = SAVE_DEBOUNCE_SEC
	_save_timer.timeout.connect(save_to_disk)
	add_child(_save_timer)
	reset_to_defaults(false)
	load_from_disk()
	apply_all()


func _exit_tree() -> void:
	flush_pending_save()


## Writes now if a debounced save is still waiting (Settings closed, quitting).
func flush_pending_save() -> void:
	if is_save_pending():
		_save_timer.stop()
		save_to_disk()


func is_save_pending() -> bool:
	return _save_timer != null and not _save_timer.is_stopped()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			_background_muted = bool(get_value("mute_in_background"))
			_apply_master_bus()
		NOTIFICATION_APPLICATION_FOCUS_IN:
			_background_muted = false
			_apply_master_bus()


## Master volume, or silence while the window is unfocused and "mute in background" is on.
func _apply_master_bus() -> void:
	_set_bus_linear(&"Master", master_bus_linear(float(get_value("master_volume")), _background_muted))


static func master_bus_linear(master: float, background_muted: bool) -> float:
	return 0.0 if background_muted else master


static func options_in(category: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for opt: Dictionary in OPTIONS:
		if str(opt["category"]) == category:
			out.append(opt)
	return out


static func find_option(key: String) -> Dictionary:
	for opt: Dictionary in OPTIONS:
		if str(opt["key"]) == key:
			return opt
	return {}


## Clamp / coerce a raw value for `key` to its option spec (pure).
static func clamp_value(key: String, raw: Variant) -> Variant:
	var opt: Dictionary = find_option(key)
	if opt.is_empty():
		return raw
	match str(opt["type"]):
		"slider":
			var v: float = clampf(float(raw), float(opt["min"]), float(opt["max"]))
			return snappedf(v, float(opt["step"]))
		"toggle":
			return bool(raw)
		_:
			return clampi(int(raw), 0, (opt["choices"] as Array).size() - 1)


## Options that "Restore defaults" keeps: the renderer is a hardware decision (the safe
## renderer may be the only one that runs), not a preference to reset.
const KEEP_ON_RESET: Array[String] = ["renderer"]


func reset_to_defaults(apply_now: bool = true) -> void:
	var kept: Dictionary = {}
	for key: String in KEEP_ON_RESET:
		if values.has(key):
			kept[key] = values[key]
	values.clear()
	for opt: Dictionary in OPTIONS:
		values[str(opt["key"])] = opt["default"]
	values.merge(kept, true)
	if apply_now:
		apply_all()
		save_to_disk()


func get_value(key: String) -> Variant:
	return values.get(key, find_option(key).get("default", null))


func set_value(key: String, raw: Variant) -> void:
	if find_option(key).is_empty():
		return
	values[key] = clamp_value(key, raw)
	apply_all()
	if _save_timer != null and _save_timer.is_inside_tree():
		_save_timer.start(SAVE_DEBOUNCE_SEC)
	else:
		save_to_disk()


func load_from_disk() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		for opt: Dictionary in OPTIONS:
			var key: String = str(opt["key"])
			if cfg.has_section_key("settings", key):
				values[key] = clamp_value(key, cfg.get_value("settings", key))
	# The renderer lives in GraphicsSafety's override file (read before the engine starts).
	values["renderer"] = GraphicsSafety.preferred_renderer


func save_to_disk() -> void:
	var cfg := ConfigFile.new()
	for key_v: Variant in values.keys():
		cfg.set_value("settings", str(key_v), values[key_v])
	cfg.save(SETTINGS_PATH)


func apply_all() -> void:
	_apply_master_bus()
	_set_bus_linear(&"Music", float(get_value("music_volume")))
	_set_bus_linear(&"Ambient", float(get_value("ambient_volume")))
	_set_bus_linear(&"Wildlife", float(get_value("wildlife_volume")))
	var sfx: float = float(get_value("sfx_volume"))
	for bus: StringName in [&"SFX", &"Equipment"]:
		_set_bus_linear(bus, sfx)
	AppConfig.mouse_sensitivity = BASE_MOUSE_SENSITIVITY * float(get_value("look_sensitivity"))
	AppConfig.viewfinder_sensitivity = float(get_value("viewfinder_sensitivity"))
	AppConfig.invert_look_y = bool(get_value("invert_y"))
	AppConfig.set_base_fov_deg(float(get_value("field_of_view")))
	AppConfig.head_bob_enabled = bool(get_value("head_bob"))
	AppConfig.stamina_enabled = bool(get_value("stamina"))
	AppConfig.reduced_motion = bool(get_value("reduced_motion"))
	AppConfig.handheld_sway_scale = float(get_value("handheld_sway"))
	AppConfig.shutter_flash_enabled = bool(get_value("shutter_flash"))
	AppConfig.film_grain_enabled = bool(get_value("film_grain"))
	AppConfig.brightness = float(get_value("brightness"))
	AppConfig.ambient_occlusion_enabled = bool(get_value("ambient_occlusion"))
	AppConfig.bloom_enabled = bool(get_value("bloom"))
	AppConfig.volumetric_fog_enabled = bool(get_value("volumetric_fog"))
	AppConfig.color_grading_enabled = bool(get_value("color_grading"))
	AppConfig.set_quality_preset(int(get_value("quality")) as AppConfig.QualityPreset)
	GraphicsSafety.set_preferred_renderer(int(get_value("renderer")))
	Engine.max_fps = frame_limit_fps(int(get_value("frame_limit")))
	_apply_viewport()
	if not AppConfig.headless_mode:
		_apply_display()
	Signals.settings_changed.emit(values.duplicate())


static func frame_limit_fps(choice_idx: int) -> int:
	return FRAME_LIMITS[clampi(choice_idx, 0, FRAME_LIMITS.size() - 1)]


## Resolution scale and screen-space anti-aliasing on the root viewport.
func _apply_viewport() -> void:
	if not is_inside_tree():
		return
	var vp: Viewport = get_tree().root
	vp.scaling_3d_scale = float(get_value("resolution_scale"))
	var aa: int = int(get_value("anti_aliasing"))
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if aa == 1 else Viewport.SCREEN_SPACE_AA_DISABLED
	# The Compatibility (safe) renderer has no TAA.
	vp.use_taa = aa == 2 and not AppConfig.headless_mode and not GraphicsSafety.is_safe_renderer()


## Window mode / V-Sync only touch the display server when they actually change.
func _apply_display() -> void:
	var wm: int = int(get_value("window_mode"))
	if wm != _applied_window_mode:
		_applied_window_mode = wm
		var modes: Array[DisplayServer.WindowMode] = [
			DisplayServer.WINDOW_MODE_WINDOWED, DisplayServer.WINDOW_MODE_FULLSCREEN,
			DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
		DisplayServer.window_set_mode(modes[clampi(wm, 0, modes.size() - 1)])
	var vs: int = 1 if bool(get_value("vsync")) else 0
	if vs != _applied_vsync:
		_applied_vsync = vs
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vs == 1 else DisplayServer.VSYNC_DISABLED)


static func _set_bus_linear(bus_name: StringName, linear: float) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	AudioServer.set_bus_mute(idx, linear <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.001)))
