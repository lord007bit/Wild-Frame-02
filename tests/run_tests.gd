extends SceneTree
## Headless unit & integration test runner for WILD FRAME.
## Supports both synchronous suites and async multi-physics-frame suites.
## Usage: godot --headless --path . --script res://tests/run_tests.gd

var total_assertions: int = 0
var failed_assertions: int = 0
var failure_messages: Array[String] = []


func _initialize() -> void:
	call_deferred("_execute_all")


func _execute_all() -> void:
	print("=== WILD FRAME Headless Test Runner ===")
	var ver: Dictionary = Engine.get_version_info()
	print("Engine: Godot %s (%s)" % [ver.get("string", "unknown"), DisplayServer.get_name()])

	var suites: Array[String] = _discover_suites("res://tests")
	if suites.is_empty():
		_record_failure("No test suites found under res://tests/.")
	else:
		for suite_path: String in suites:
			await _run_suite(suite_path)

	if failed_assertions > 0:
		printerr("\n[FAILED] %d / %d assertion(s) failed:" % [failed_assertions, total_assertions])
		for msg: String in failure_messages:
			printerr("  - %s" % msg)
		quit(1)
		return

	print("\n[PASSED] All %d assertion(s) across %d suite(s) succeeded." % [total_assertions, suites.size()])
	quit(0)


func _discover_suites(dir_path: String) -> Array[String]:
	var found: Array[String] = []
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return found
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.begins_with("test_") and fname.ends_with(".gd"):
			found.append(dir_path.path_join(fname))
		fname = dir.get_next()
	dir.list_dir_end()
	found.sort()
	return found


func _run_suite(suite_path: String) -> void:
	print("-- Running %s" % suite_path)
	var script_res: Script = load(suite_path) as Script
	if script_res == null:
		_record_failure("Failed to load suite script: %s" % suite_path)
		return
	var instance: RefCounted = script_res.new() as RefCounted
	if instance == null or not instance.has_method("run"):
		_record_failure("Suite %s must extend RefCounted and define func run(runner) -> void." % suite_path)
		return
	await instance.call("run", self)


func assert_true(condition: bool, label: String) -> void:
	total_assertions += 1
	if not condition:
		_record_failure(label)


func assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	total_assertions += 1
	if actual != expected:
		_record_failure("%s (expected=%s, actual=%s)" % [label, str(expected), str(actual)])


func assert_approx(actual: float, expected: float, tolerance: float, label: String) -> void:
	total_assertions += 1
	if absf(actual - expected) > tolerance:
		_record_failure("%s (expected≈%.5f ± %.5f, actual=%.5f)" % [label, expected, tolerance, actual])


func _record_failure(msg: String) -> void:
	failed_assertions += 1
	failure_messages.append(msg)
