extends Node
## Persistent player settings (`GameSettings` autoload, Stage 8 front-end). Every option
## drives a real system: bus volumes, look sensitivity, FOV, head bob, reduced motion,
## window mode, V-Sync and the render-quality preset. Stored in `user://settings.cfg`.

const SETTINGS_PATH: String = "user://settings.cfg"
const BASE_MOUSE_SENSITIVITY: float = 0.0022

## Ordered option specs used by the settings panels (front-end and pause menu).
const OPTIONS: Array[Dictionary] = [
	{"key": "master_volume", "label": "Master volume", "type": "slider", "min": 0.0, "max": 1.0, "step": 0.05, "default": 0.9},
	{"key": "music_volume", "label": "Music", "type": "slider", "min": 0.0, "max": 1.0, "step": 0.05, "default": 0.7},
	{"key": "ambient_volume", "label": "Ambience", "type": "slider", "min": 0.0, "max": 1.0, "step": 0.05, "default": 0.85},
	{"key": "sfx_volume", "label": "Effects & wildlife", "type": "slider", "min": 0.0, "max": 1.0, "step": 0.05, "default": 0.9},
	{"key": "look_sensitivity", "label": "Look sensitivity", "type": "slider", "min": 0.25, "max": 3.0, "step": 0.05, "default": 1.0},
	{"key": "field_of_view", "label": "Field of view", "type": "slider", "min": 55.0, "max": 95.0, "step": 1.0, "default": 68.0},
	{"key": "head_bob", "label": "Head bob", "type": "toggle", "default": true},
	{"key": "reduced_motion", "label": "Reduced motion", "type": "toggle", "default": false},
	{"key": "window_mode", "label": "Display", "type": "choice", "choices": ["Windowed", "Fullscreen"], "default": 0},
	{"key": "vsync", "label": "V-Sync", "type": "toggle", "default": true},
	{"key": "quality", "label": "Render quality", "type": "choice", "choices": ["Low", "Medium", "High", "Ultra"], "default": 2},
]

var values: Dictionary = {}
var _applied_window_mode: int = -1
var _applied_vsync: int = -1


func _ready() -> void:
	reset_to_defaults(false)
	load_from_disk()
	apply_all()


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


func reset_to_defaults(apply_now: bool = true) -> void:
	values.clear()
	for opt: Dictionary in OPTIONS:
		values[str(opt["key"])] = opt["default"]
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
	save_to_disk()


func load_from_disk() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	for opt: Dictionary in OPTIONS:
		var key: String = str(opt["key"])
		if cfg.has_section_key("settings", key):
			values[key] = clamp_value(key, cfg.get_value("settings", key))


func save_to_disk() -> void:
	var cfg := ConfigFile.new()
	for key_v: Variant in values.keys():
		cfg.set_value("settings", str(key_v), values[key_v])
	cfg.save(SETTINGS_PATH)


func apply_all() -> void:
	_set_bus_linear(&"Master", float(get_value("master_volume")))
	_set_bus_linear(&"Music", float(get_value("music_volume")))
	_set_bus_linear(&"Ambient", float(get_value("ambient_volume")))
	var sfx: float = float(get_value("sfx_volume"))
	for bus: StringName in [&"SFX", &"Wildlife", &"Equipment"]:
		_set_bus_linear(bus, sfx)
	AppConfig.mouse_sensitivity = BASE_MOUSE_SENSITIVITY * float(get_value("look_sensitivity"))
	AppConfig.set_base_fov_deg(float(get_value("field_of_view")))
	AppConfig.head_bob_enabled = bool(get_value("head_bob"))
	AppConfig.reduced_motion = bool(get_value("reduced_motion"))
	AppConfig.set_quality_preset(int(get_value("quality")) as AppConfig.QualityPreset)
	if not AppConfig.headless_mode:
		_apply_display()
	Signals.settings_changed.emit(values.duplicate())


## Window mode / V-Sync only touch the display server when they actually change.
func _apply_display() -> void:
	var wm: int = int(get_value("window_mode"))
	if wm != _applied_window_mode:
		_applied_window_mode = wm
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if wm == 1 else DisplayServer.WINDOW_MODE_WINDOWED)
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
