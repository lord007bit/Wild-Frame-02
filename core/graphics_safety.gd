extends Node
## Graphics safety net and load tracing (`GraphicsSafety` autoload, 0.10.1).
##
## Why it exists: on old or integrated GPU drivers (reported: AMD Radeon Vega 3, Vulkan
## 1.2.133) the Vulkan driver refuses to create GPU buffers and images (`VkResult -10`)
## from the first menu frame. The renderer then works with null render targets and
## crashes with an access violation while the reserve loads. This node:
## - watches engine errors through `RenderFailureLogger` and, when the driver fails,
##   writes `user://graphics_override.cfg` (read at start-up through
##   `application/config/project_settings_override`) to select the OpenGL
##   Compatibility renderer, then restarts the game on it
## - leaves a sentinel while the reserve loads; if a launch dies mid-load on Vulkan,
##   the next launch switches to the Compatibility renderer the same way
## - stores the player's renderer choice (Settings > Graphics > Renderer)
## - writes `user://logs/wildframe_trace.log`, flushed after every line, with the boot
##   info, map-load milestones and every rendering-device failure.
## Headless runs (tests, CI) and `-- --no-graphics-fallback` never switch or restart;
## they print a `RENDERING DEVICE FAILURE` line instead so CI can fail the build.

const OVERRIDE_PATH: String = "user://graphics_override.cfg"
const LOG_DIR: String = "user://logs"
const SENTINEL_PATH: String = "user://logs/map_load_inflight.cfg"
const TRACE_PATH: String = "user://logs/wildframe_trace.log"
const TRACE_PREVIOUS_PATH: String = "user://logs/wildframe_trace.previous.log"
const METHOD_STANDARD: String = "forward_plus"
const METHOD_SAFE: String = "gl_compatibility"
const RENDERER_STANDARD: int = 0
const RENDERER_SAFE: int = 1
const NO_FALLBACK_ARG: String = "--no-graphics-fallback"
## Driver failures tolerated before switching (one transient failure is not a broken driver).
const FAILURE_THRESHOLD: int = 3
## Seconds the reserve must render after "world ready" before a load counts as survived.
const SENTINEL_SETTLE_SEC: float = 6.0

## Renderer the game is drawing with right now (`forward_plus`, `gl_compatibility`, ...).
var current_method: String = ""
## Renderer chosen for the next launch (RENDERER_STANDARD / RENDERER_SAFE).
var preferred_renderer: int = RENDERER_STANDARD
## Why the game last switched to the safe renderer on its own ("" = player's choice).
var auto_switch_reason: String = ""
var rd_failure_count: int = 0
var is_restart_pending: bool = false

var _logger: RenderFailureLogger
var _trace: FileAccess
var _notice_pending: bool = false
var _reported_failure: bool = false
var _last_progress_step: int = -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	current_method = detect_rendering_method()
	_open_trace()
	trace("boot WILD FRAME v%s, Godot %s, %s" % [
		str(ProjectSettings.get_setting("application/config/version", "")),
		str(Engine.get_version_info().get("string", "?")),
		describe_adapter()])
	_load_override()
	_logger = RenderFailureLogger.new()
	OS.add_logger(_logger)
	_check_previous_map_load()


func _exit_tree() -> void:
	if _logger != null:
		OS.remove_logger(_logger)
	if _trace != null:
		_trace.flush()


func _process(_delta: float) -> void:
	if _logger == null:
		return
	for line: String in _logger.take_pending():
		trace("RENDERING DEVICE FAILURE: %s" % line)
	rd_failure_count = _logger.failure_total()
	if rd_failure_count < FAILURE_THRESHOLD:
		return
	if not _reported_failure:
		_reported_failure = true
		print("[GraphicsSafety] RENDERING DEVICE FAILURE: the %s renderer could not create GPU resources (%d errors)." % [current_method, rd_failure_count])
	if is_fallback_enabled() and not is_restart_pending:
		switch_to_safe_renderer("The graphics driver could not create Vulkan resources (%d errors), so WILD FRAME restarted on the OpenGL renderer." % rd_failure_count)


# --- Renderer state -----------------------------------------------------------------

## Actual rendering method of this process (includes `--rendering-method` overrides).
static func detect_rendering_method() -> String:
	if DisplayServer.get_name() == "headless":
		return "headless"
	return RenderingServer.get_current_rendering_method()


static func describe_adapter() -> String:
	if DisplayServer.get_name() == "headless":
		return "headless display"
	return "%s / %s on %s %s (API %s)" % [
		RenderingServer.get_current_rendering_method(),
		RenderingServer.get_current_rendering_driver_name(),
		RenderingServer.get_video_adapter_vendor(),
		RenderingServer.get_video_adapter_name(),
		RenderingServer.get_video_adapter_api_version()]


func is_safe_renderer() -> bool:
	return current_method == METHOD_SAFE


## Automatic switching is only for real windows on a rendering-device renderer.
func is_fallback_enabled() -> bool:
	if current_method == "headless" or current_method == METHOD_SAFE:
		return false
	return not OS.get_cmdline_user_args().has(NO_FALLBACK_ARG)


## The settings page calls this; it takes effect the next time the game starts.
func set_preferred_renderer(renderer: int) -> void:
	var r: int = clampi(renderer, RENDERER_STANDARD, RENDERER_SAFE)
	if r == preferred_renderer:
		return
	preferred_renderer = r
	auto_switch_reason = ""
	_notice_pending = false
	_write_override()
	trace("renderer preference set to %s (applies after restart)" % renderer_method(r))


static func renderer_method(renderer: int) -> String:
	return METHOD_SAFE if renderer == RENDERER_SAFE else METHOD_STANDARD


## One-shot menu notice after an automatic switch ("" when there is nothing to say).
func consume_notice() -> String:
	if not _notice_pending or not is_safe_renderer():
		return ""
	_notice_pending = false
	_write_override()
	return auto_switch_reason + " You can change this in Settings > Graphics > Renderer."


## Writes the safe-renderer override and restarts on it (no-op when switching is off).
func switch_to_safe_renderer(reason: String) -> void:
	if not is_fallback_enabled() or is_restart_pending:
		return
	preferred_renderer = RENDERER_SAFE
	auto_switch_reason = reason
	_notice_pending = true
	_write_override()
	trace("switching to the %s renderer: %s" % [METHOD_SAFE, reason])
	restart_on_safe_renderer()


## Called before a map load: if the driver is already failing, restart instead of
## loading the reserve into a crash. Returns true when a restart was started.
func intercept_map_load() -> bool:
	if rd_failure_count >= FAILURE_THRESHOLD and is_fallback_enabled():
		switch_to_safe_renderer("The graphics driver could not create Vulkan resources (%d errors), so WILD FRAME restarted on the OpenGL renderer." % rd_failure_count)
		return true
	return false


## Starts the new instance before this one shuts down: tearing down a broken Vulkan
## device can itself crash, which would skip an engine-side restart-on-exit.
func restart_on_safe_renderer() -> void:
	is_restart_pending = true
	var args: PackedStringArray = build_restart_args(OS.get_cmdline_args(), OS.get_cmdline_user_args())
	trace("restarting: %s %s" % [OS.get_executable_path(), " ".join(args)])
	if _trace != null:
		_trace.close()
		_trace = null
	var pid: int = OS.create_process(OS.get_executable_path(), args)
	if pid <= 0:
		OS.set_restart_on_exit(true, args)
	get_tree().quit.call_deferred(0)


## Restart arguments: the original ones minus any renderer/driver choice, plus the safe
## renderer (also stored in the override file, this keeps the restart independent of it).
static func build_restart_args(engine_args: PackedStringArray, user_args: PackedStringArray) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var skip_next: bool = false
	for arg: String in engine_args:
		if skip_next:
			skip_next = false
			continue
		if arg == "--rendering-method" or arg == "--rendering-driver":
			skip_next = true
			continue
		if arg.begins_with("--rendering-method=") or arg.begins_with("--rendering-driver="):
			continue
		out.append(arg)
	out.append("--rendering-method")
	out.append(METHOD_SAFE)
	if not user_args.is_empty():
		out.append("--")
		out.append_array(user_args)
	return out


func _load_override() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(OVERRIDE_PATH) != OK:
		preferred_renderer = RENDERER_SAFE if is_safe_renderer() and _launched_with_safe_arg() else RENDERER_STANDARD
		trace("renderer override: none (running %s)" % current_method)
		return
	var method: String = str(cfg.get_value("rendering", "renderer/rendering_method", METHOD_STANDARD))
	preferred_renderer = RENDERER_SAFE if method == METHOD_SAFE else RENDERER_STANDARD
	auto_switch_reason = str(cfg.get_value("wildframe", "auto_reason", ""))
	_notice_pending = bool(cfg.get_value("wildframe", "notice_pending", false))
	trace("renderer override: %s (running %s)" % [method, current_method])


func _launched_with_safe_arg() -> bool:
	var args: PackedStringArray = OS.get_cmdline_args()
	var idx: int = args.find("--rendering-method")
	return idx >= 0 and idx + 1 < args.size() and args[idx + 1] == METHOD_SAFE


## Standard renderer = no override file; safe = Compatibility renderer, no TAA.
func _write_override() -> void:
	if preferred_renderer == RENDERER_STANDARD:
		if FileAccess.file_exists(OVERRIDE_PATH):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(OVERRIDE_PATH))
		return
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("rendering", "renderer/rendering_method", METHOD_SAFE)
	cfg.set_value("rendering", "anti_aliasing/quality/use_taa", false)
	cfg.set_value("wildframe", "auto_reason", auto_switch_reason)
	cfg.set_value("wildframe", "notice_pending", _notice_pending)
	var err: Error = cfg.save(OVERRIDE_PATH)
	if err != OK:
		trace("could not write %s (error %d)" % [OVERRIDE_PATH, err])


# --- Map-load sentinel and trace ----------------------------------------------------

func mark_map_load_started(scene_path: String) -> void:
	_last_progress_step = -1
	trace("map load requested: %s (renderer %s)" % [scene_path, current_method])
	if current_method == "headless":
		return
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("load", "renderer", current_method)
	cfg.set_value("load", "scene", scene_path)
	cfg.set_value("load", "started_unix", int(Time.get_unix_time_from_system()))
	cfg.save(SENTINEL_PATH)


## Clears the crash sentinel. `settle_sec` keeps it a little longer so a crash in the
## first rendered frames of the reserve still counts as a failed load.
func mark_map_load_finished(outcome: String, settle_sec: float = 0.0) -> void:
	trace("map load finished: %s (%d rendering-device failures so far)" % [outcome, rd_failure_count])
	if settle_sec > 0.0 and is_inside_tree():
		get_tree().create_timer(settle_sec, true).timeout.connect(_clear_sentinel)
	else:
		_clear_sentinel()


func _clear_sentinel() -> void:
	if FileAccess.file_exists(SENTINEL_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SENTINEL_PATH))
		trace("reserve running; crash sentinel cleared")


## Logs threaded-load progress in 10 % steps.
func trace_load_progress(fraction: float) -> void:
	var step: int = int(floor(clampf(fraction, 0.0, 1.0) * 10.0))
	if step != _last_progress_step:
		_last_progress_step = step
		trace("map load progress %d%%" % (step * 10))


func _check_previous_map_load() -> void:
	if not FileAccess.file_exists(SENTINEL_PATH):
		return
	var cfg: ConfigFile = ConfigFile.new()
	cfg.load(SENTINEL_PATH)
	var prev_method: String = str(cfg.get_value("load", "renderer", ""))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SENTINEL_PATH))
	trace("previous launch stopped while loading the reserve (renderer %s)" % prev_method)
	if prev_method != METHOD_SAFE and is_fallback_enabled():
		switch_to_safe_renderer("The last trip into the reserve stopped while loading on the Vulkan renderer, so WILD FRAME restarted on the OpenGL renderer.")


func trace(message: String) -> void:
	var line: String = "[%9.3f] %s" % [Time.get_ticks_msec() / 1000.0, message]
	print("[WF] ", message)
	if _trace != null:
		_trace.store_line(line)
		_trace.flush()


func _open_trace() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(LOG_DIR))
	if FileAccess.file_exists(TRACE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TRACE_PREVIOUS_PATH))
		DirAccess.rename_absolute(ProjectSettings.globalize_path(TRACE_PATH), ProjectSettings.globalize_path(TRACE_PREVIOUS_PATH))
	_trace = FileAccess.open(TRACE_PATH, FileAccess.WRITE)
