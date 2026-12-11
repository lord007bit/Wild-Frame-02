class_name RenderFailureLogger
extends Logger
## Engine log hook installed by `GraphicsSafety` (0.10.1). Godot calls `_log_error` from
## whichever thread raised the error (main, resource loader or render thread), so this
## only records matching lines under a mutex; `GraphicsSafety` drains them on the main
## thread. It never prints (printing from inside a logger would recurse).

## Text that means the GPU driver refused to create a rendering-device resource
## (buffers, images, pipelines). On the reported AMD Radeon Vega 3 / Vulkan 1.2.133
## machine every one of these came back `VkResult -10` before the null-pointer crash.
const RD_FAILURE_MARKERS: Array[String] = [
	"VkResult error",
	"Can't create buffer of size",
	"Couldn't create Vulkan image",
	"\"!buffer.driver_id\" is true",
	"\"!texture.driver_id\" is true",
	"VK_ERROR_",
]
## Keep at most this many unread lines (the user's log had hundreds per second).
const MAX_PENDING: int = 64

var _mutex: Mutex = Mutex.new()
var _pending: PackedStringArray = PackedStringArray()
var _failure_total: int = 0
var _error_total: int = 0


func _log_error(
	function: String,
	file: String,
	line: int,
	code: String,
	rationale: String,
	_editor_notify: bool,
	error_type: int,
	_script_backtraces: Array[ScriptBacktrace]
) -> void:
	if error_type == Logger.ERROR_TYPE_WARNING:
		return
	var text: String = rationale if not rationale.is_empty() else code
	var is_rd_failure: bool = is_rd_failure_text(code + " " + rationale)
	_mutex.lock()
	_error_total += 1
	if is_rd_failure:
		_failure_total += 1
		if _pending.size() < MAX_PENDING:
			_pending.append("%s (%s:%d %s)" % [text, file.get_file(), line, function])
	_mutex.unlock()


func _log_message(_message: String, _error: bool) -> void:
	pass


## True when an engine error line reports a rendering-device resource failure (pure).
static func is_rd_failure_text(text: String) -> bool:
	for marker: String in RD_FAILURE_MARKERS:
		if text.contains(marker):
			return true
	return false


## Returns and clears the recorded failure lines (main thread).
func take_pending() -> PackedStringArray:
	_mutex.lock()
	var out: PackedStringArray = _pending
	_pending = PackedStringArray()
	_mutex.unlock()
	return out


func failure_total() -> int:
	_mutex.lock()
	var n: int = _failure_total
	_mutex.unlock()
	return n


func error_total() -> int:
	_mutex.lock()
	var n: int = _error_total
	_mutex.unlock()
	return n
