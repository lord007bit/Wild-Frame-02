extends RefCounted
## 0.10.1 release-hardening suite (Windows "Enter Map" crash fix). Covers:
## 1. `RenderFailureLogger`: recognises the Vulkan resource failures from the reported
##    log, ignores warnings and unrelated errors, drains thread-safely.
## 2. `GraphicsSafety`: restart arguments, renderer override file round-trip, no
##    switching or sentinel files in headless runs, flushed trace log.
## 3. `GameSettings` renderer option (Graphics tab, kept by Restore defaults).
## 4. Foliage meshes always carry tangents (impostor cards and the generic guard).

const USER_LOG_LINES: Array[String] = [
	"Can't create buffer of size: 2624 (VkResult error -10).",
	"Condition \"!buffer.driver_id\" is true. Returning: RID()",
	"Couldn't create Vulkan image in memory for use with extra GPU memory tracking (VkResult error -10).",
]


func run(runner: SceneTree) -> void:
	_test_failure_logger(runner)
	_test_restart_args(runner)
	_test_headless_safety(runner)
	_test_override_round_trip(runner)
	_test_renderer_setting(runner)
	_test_foliage_tangents(runner)


func _test_failure_logger(runner: SceneTree) -> void:
	for line: String in USER_LOG_LINES:
		runner.assert_true(RenderFailureLogger.is_rd_failure_text(line), "Logger flags: %s" % line.left(40))
	runner.assert_true(not RenderFailureLogger.is_rd_failure_text("Parameter \"mesh\" is null."), "Logger ignores unrelated errors")
	var logger: RenderFailureLogger = RenderFailureLogger.new()
	var no_traces: Array[ScriptBacktrace] = []
	logger._log_error("buffer_create", "rendering_device_driver_vulkan.cpp", 2019, "err", USER_LOG_LINES[0], false, Logger.ERROR_TYPE_ERROR, no_traces)
	logger._log_error("buffer_create", "x.cpp", 1, "err", USER_LOG_LINES[0], false, Logger.ERROR_TYPE_WARNING, no_traces)
	logger._log_error("other", "y.cpp", 2, "cond", "Something else failed.", false, Logger.ERROR_TYPE_ERROR, no_traces)
	runner.assert_eq(logger.failure_total(), 1, "Only the RD failure counts (warnings and other errors do not)")
	runner.assert_eq(logger.error_total(), 2, "Errors are counted, warnings are not")
	var drained: PackedStringArray = logger.take_pending()
	runner.assert_eq(drained.size(), 1, "One pending failure line")
	runner.assert_true(drained[0].contains("VkResult error -10") and drained[0].contains("2019"), "Pending line keeps message and source line")
	runner.assert_eq(logger.take_pending().size(), 0, "take_pending clears the queue")
	for i: int in range(RenderFailureLogger.MAX_PENDING + 20):
		logger._log_error("f", "z.cpp", i, "c", USER_LOG_LINES[1], false, Logger.ERROR_TYPE_ERROR, no_traces)
	runner.assert_eq(logger.take_pending().size(), RenderFailureLogger.MAX_PENDING, "A failure flood is capped in memory")
	runner.assert_eq(logger.failure_total(), RenderFailureLogger.MAX_PENDING + 21, "...but every failure is still counted")


func _test_restart_args(runner: SceneTree) -> void:
	var args: PackedStringArray = GraphicsSafety.build_restart_args(
		PackedStringArray(["--path", "game", "--rendering-method", "forward_plus", "--rendering-driver=vulkan", "--fullscreen"]),
		PackedStringArray(["--smoke-boot"]))
	runner.assert_eq(args, PackedStringArray(["--path", "game", "--fullscreen", "--rendering-method", "gl_compatibility", "--", "--smoke-boot"]), "Restart drops the old renderer/driver and adds the safe renderer")
	var plain: PackedStringArray = GraphicsSafety.build_restart_args(PackedStringArray(), PackedStringArray())
	runner.assert_eq(plain, PackedStringArray(["--rendering-method", "gl_compatibility"]), "Restart from a double-click launch")
	runner.assert_eq(GraphicsSafety.renderer_method(GraphicsSafety.RENDERER_SAFE), "gl_compatibility", "Safe renderer = Compatibility")
	runner.assert_eq(GraphicsSafety.renderer_method(GraphicsSafety.RENDERER_STANDARD), "forward_plus", "Standard renderer = Forward+")


func _test_headless_safety(runner: SceneTree) -> void:
	runner.assert_eq(GraphicsSafety.current_method, "headless", "Headless runs report the headless renderer")
	runner.assert_true(not GraphicsSafety.is_fallback_enabled(), "Headless runs never switch renderer or restart")
	var saved: int = GraphicsSafety.rd_failure_count
	GraphicsSafety.rd_failure_count = GraphicsSafety.FAILURE_THRESHOLD + 5
	runner.assert_true(not GraphicsSafety.intercept_map_load(), "Headless map loads are never intercepted")
	GraphicsSafety.rd_failure_count = saved
	runner.assert_true(not GraphicsSafety.is_restart_pending, "No restart was scheduled")
	GraphicsSafety.mark_map_load_started("res://core/bootstrap/stage8_content_main.tscn")
	runner.assert_true(not FileAccess.file_exists(GraphicsSafety.SENTINEL_PATH), "Headless map loads leave no crash sentinel")
	GraphicsSafety.mark_map_load_finished("test")
	runner.assert_true(FileAccess.file_exists(GraphicsSafety.TRACE_PATH), "Trace log exists in user://logs")
	GraphicsSafety.trace("release-hardening suite marker")
	var text: String = FileAccess.get_file_as_string(GraphicsSafety.TRACE_PATH)
	runner.assert_true(text.contains("release-hardening suite marker"), "Trace lines are flushed to disk immediately")
	runner.assert_true(text.contains("map load requested") and text.contains("map load finished"), "Map-load milestones are traced")


func _test_override_round_trip(runner: SceneTree) -> void:
	var before: int = GraphicsSafety.preferred_renderer
	GraphicsSafety.set_preferred_renderer(GraphicsSafety.RENDERER_SAFE)
	var cfg: ConfigFile = ConfigFile.new()
	runner.assert_eq(cfg.load(GraphicsSafety.OVERRIDE_PATH), OK, "Safe choice writes user://graphics_override.cfg")
	runner.assert_eq(str(cfg.get_value("rendering", "renderer/rendering_method", "")), "gl_compatibility", "Override selects the Compatibility renderer")
	runner.assert_eq(bool(cfg.get_value("rendering", "anti_aliasing/quality/use_taa", true)), false, "Override disables TAA")
	runner.assert_eq(str(ProjectSettings.get_setting("application/config/project_settings_override", "")), GraphicsSafety.OVERRIDE_PATH, "project.godot reads the override file at start-up")
	GraphicsSafety.set_preferred_renderer(GraphicsSafety.RENDERER_STANDARD)
	runner.assert_true(not FileAccess.file_exists(GraphicsSafety.OVERRIDE_PATH), "Standard choice removes the override")
	GraphicsSafety.set_preferred_renderer(before)
	runner.assert_eq(GraphicsSafety.consume_notice(), "", "No switch notice outside the safe renderer")


func _test_renderer_setting(runner: SceneTree) -> void:
	var opt: Dictionary = GameSettings.find_option("renderer")
	runner.assert_eq(str(opt.get("category", "")), "graphics", "Renderer option sits on the Graphics tab")
	runner.assert_eq((opt.get("choices", []) as Array).size(), 2, "Renderer: Standard and Safe")
	runner.assert_eq(int(GameSettings.get_value("renderer")), GraphicsSafety.preferred_renderer, "Renderer setting mirrors GraphicsSafety")
	var saved: Variant = GameSettings.values.get("renderer", 0)
	GameSettings.values["renderer"] = GraphicsSafety.RENDERER_SAFE
	GameSettings.reset_to_defaults(false)
	runner.assert_eq(int(GameSettings.values["renderer"]), GraphicsSafety.RENDERER_SAFE, "Restore defaults keeps the renderer choice")
	GameSettings.values["renderer"] = saved
	runner.assert_true(FrontendSettingsPanel.HINTS.has("renderer"), "Renderer option has a settings hint")


func _test_foliage_tangents(runner: SceneTree) -> void:
	var shader: Shader = load(ReserveVegetationDistributor.FOLIAGE_WIND_SHADER_PATH) as Shader
	var card: ArrayMesh = ReserveVegetationDistributor._build_crossed_impostor_mesh(Vector2(2.0, 3.0), Color.WHITE, shader, 0.2, 3.0)
	runner.assert_true((card.surface_get_format(0) & Mesh.ARRAY_FORMAT_TANGENT) != 0, "Wind impostor card has tangents")
	runner.assert_true((card.surface_get_format(0) & Mesh.ARRAY_FORMAT_TEX_UV) != 0, "Wind impostor card has UVs")
	runner.assert_true(card.surface_get_material(0) is ShaderMaterial, "Wind impostor card uses the wind shader")
	# Forward+ skips the missing-tangent check (one warning per instance) only when the
	# shader writes its own tangent basis.
	runner.assert_true(shader.code.contains("TANGENT = normalize(") and shader.code.contains("BINORMAL = cross("), "Foliage shader writes its own tangent basis")

	# Raw arrays with normals and no ARRAY_TANGENT (Godot may still flag the surface as
	# tangent-capable; either way the guard must return a mesh with tangents).
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK])
	var bare: ArrayMesh = ArrayMesh.new()
	bare.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	bare.surface_set_material(0, mat)
	var fixed: ArrayMesh = ReserveVegetationDistributor.ensure_mesh_tangents(bare)
	runner.assert_true((fixed.surface_get_format(0) & Mesh.ARRAY_FORMAT_TANGENT) != 0, "ensure_mesh_tangents adds tangents")
	runner.assert_eq(fixed.surface_get_array_len(0), 3, "ensure_mesh_tangents keeps the vertices")
	runner.assert_eq(fixed.surface_get_material(0), mat, "ensure_mesh_tangents keeps the material")
	runner.assert_eq(ReserveVegetationDistributor.ensure_mesh_tangents(card), card, "Meshes with tangents pass through untouched")
