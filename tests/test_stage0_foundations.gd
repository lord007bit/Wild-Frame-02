extends RefCounted
## Stage 0 Foundations verification suite:
## 1. Engine version 4.7.2 pin
## 2. Core autoloads (Signals, AppConfig, DeterministicRng, GameClock)
## 3. Audio bus hierarchy & limiter
## 4. Named 3D physics collision layers & input map
## 5. Empty lit bootstrap scene instantiation + UI theme
## 6. Live GDExtension & GDScript addon verification (Terrain3D, LimboAI, Phantom Camera)

var _observed_phase: StringName = &""
var _observed_noise_loudness: float = -1.0


func run(runner: SceneTree) -> void:
	_test_engine_version(runner)
	_test_autoloads_and_signals(runner)
	_test_deterministic_rng(runner)
	_test_game_clock(runner)
	_test_audio_buses(runner)
	_test_physics_layers_and_inputs(runner)
	_test_bootstrap_scene_and_theme(runner)
	_test_addons_compatibility(runner)


func _test_engine_version(runner: SceneTree) -> void:
	var ver: Dictionary = Engine.get_version_info()
	runner.call("assert_eq", int(ver.get("major", 0)), 4, "Godot major version is 4")
	runner.call("assert_eq", int(ver.get("minor", 0)), 7, "Godot minor version is 7")
	runner.call("assert_eq", int(ver.get("patch", 0)), 2, "Godot patch version is 2 (4.7.2-stable)")


func _test_autoloads_and_signals(runner: SceneTree) -> void:
	var root_vp: Window = runner.root
	var signals_node: Node = root_vp.get_node_or_null("Signals")
	var config_node: Node = root_vp.get_node_or_null("AppConfig")
	var rng_node: Node = root_vp.get_node_or_null("DeterministicRng")
	var clock_node: Node = root_vp.get_node_or_null("GameClock")

	runner.call("assert_true", signals_node != null, "Signals autoload is mounted")
	runner.call("assert_true", config_node != null, "AppConfig autoload is mounted")
	runner.call("assert_true", rng_node != null, "DeterministicRng autoload is mounted")
	runner.call("assert_true", clock_node != null, "GameClock autoload is mounted")

	var cb: Callable = Callable(self, "_on_noise_emitted")
	Signals.noise_emitted.connect(cb)
	Signals.noise_emitted.emit(Vector3(1.0, 0.0, -2.0), 0.75, &"test_step")
	Signals.noise_emitted.disconnect(cb)
	runner.call("assert_approx", _observed_noise_loudness, 0.75, 0.0001, "Signals.noise_emitted delivers typed payload")


func _test_deterministic_rng(runner: SceneTree) -> void:
	DeterministicRng.set_master_seed(123456)
	var first_a: float = DeterministicRng.randf_range_stream(&"world", 0.0, 100.0)
	var first_b: int = DeterministicRng.randi_range_stream(&"wildlife", 1, 1000)

	DeterministicRng.set_master_seed(123456)
	var second_a: float = DeterministicRng.randf_range_stream(&"world", 0.0, 100.0)
	var second_b: int = DeterministicRng.randi_range_stream(&"wildlife", 1, 1000)

	runner.call("assert_approx", first_a, second_a, 0.00001, "DeterministicRng world stream is reproducible")
	runner.call("assert_eq", first_b, second_b, "DeterministicRng wildlife stream is reproducible")


func _test_game_clock(runner: SceneTree) -> void:
	var cb: Callable = Callable(self, "_on_day_phase_changed")
	Signals.day_phase_changed.connect(cb)
	GameClock.set_time_hours(6.0)
	GameClock.set_time_hours(12.0)
	Signals.day_phase_changed.disconnect(cb)
	runner.call("assert_eq", _observed_phase, &"day", "GameClock emits day_phase_changed when crossing dawn -> day")
	runner.call("assert_eq", GameClock.compute_phase_for_hour(19.5), &"dusk", "19:30 maps to dusk phase")
	runner.call("assert_eq", GameClock.compute_phase_for_hour(23.0), &"night", "23:00 maps to night phase")


func _test_audio_buses(runner: SceneTree) -> void:
	var expected_buses: Array[String] = ["Master", "Music", "Ambient", "SFX", "Wildlife", "Equipment", "Voice"]
	for bus_name: String in expected_buses:
		var idx: int = AudioServer.get_bus_index(bus_name)
		runner.call("assert_true", idx >= 0, "Audio bus '%s' exists" % bus_name)

	var wildlife_idx: int = AudioServer.get_bus_index("Wildlife")
	var equip_idx: int = AudioServer.get_bus_index("Equipment")
	runner.call("assert_eq", String(AudioServer.get_bus_send(wildlife_idx)), "SFX", "Wildlife bus routes to SFX")
	runner.call("assert_eq", String(AudioServer.get_bus_send(equip_idx)), "SFX", "Equipment bus routes to SFX")
	runner.call("assert_true", AudioServer.get_bus_effect_count(0) >= 1, "Master bus has safety limiter effect")


func _test_physics_layers_and_inputs(runner: SceneTree) -> void:
	runner.call("assert_eq", str(ProjectSettings.get_setting("layer_names/3d_physics/layer_1")), "terrain", "Layer 1 is terrain")
	runner.call("assert_eq", str(ProjectSettings.get_setting("layer_names/3d_physics/layer_3")), "player", "Layer 3 is player")
	runner.call("assert_eq", str(ProjectSettings.get_setting("layer_names/3d_physics/layer_4")), "wildlife", "Layer 4 is wildlife")
	runner.call("assert_eq", str(ProjectSettings.get_setting("layer_names/3d_physics/layer_7")), "photo_subject", "Layer 7 is photo_subject")

	var required_actions: Array[StringName] = [
		&"move_forward", &"move_backward", &"move_left", &"move_right",
		&"sprint", &"crouch", &"careful_step", &"interact",
		&"raise_camera", &"shutter", &"hold_breath", &"binoculars",
	]
	for act: StringName in required_actions:
		runner.call("assert_true", InputMap.has_action(act), "InputMap defines action '%s'" % String(act))


func _test_bootstrap_scene_and_theme(runner: SceneTree) -> void:
	var theme_res: Theme = load("res://ui/theme/wf_theme.tres") as Theme
	runner.call("assert_true", theme_res != null, "wf_theme.tres loads cleanly")

	var packed: PackedScene = load("res://core/bootstrap/main.tscn") as PackedScene
	runner.call("assert_true", packed != null, "main.tscn PackedScene loads cleanly")
	if packed != null:
		var inst: Node = packed.instantiate()
		runner.root.add_child(inst)
		runner.call("assert_true", inst.has_method("is_lit_and_valid") and bool(inst.call("is_lit_and_valid")), "MainBootstrap lit scene is valid (WorldEnvironment + SunLight + Ground + Camera3D)")
		var host: Node = inst.get_node_or_null("BootstrapCamera/PhantomCameraHost")
		runner.call("assert_true", host != null, "BootstrapCamera mounts PhantomCameraHost")
		inst.free()


func _test_addons_compatibility(runner: SceneTree) -> void:
	# 1. Terrain3D v1.1.0-stable GDExtension
	runner.call("assert_true", ClassDB.class_exists(&"Terrain3D"), "Terrain3D GDExtension class registered in Godot 4.7.2")
	runner.call("assert_true", ClassDB.class_exists(&"Terrain3DMaterial"), "Terrain3DMaterial class registered")
	if ClassDB.class_exists(&"Terrain3D"):
		var t3d: Object = ClassDB.instantiate(&"Terrain3D")
		runner.call("assert_true", t3d != null and t3d is Node3D, "Terrain3D instantiates as Node3D")
		if t3d is Node:
			(t3d as Node).free()

	# 2. LimboAI v1.8.1 GDExtension
	runner.call("assert_true", ClassDB.class_exists(&"BehaviorTree"), "LimboAI BehaviorTree class registered in Godot 4.7.2")
	runner.call("assert_true", ClassDB.class_exists(&"BTSequence"), "LimboAI BTSequence class registered")
	runner.call("assert_true", ClassDB.class_exists(&"LimboHSM"), "LimboAI LimboHSM class registered")
	runner.call("assert_true", ClassDB.class_exists(&"Blackboard"), "LimboAI Blackboard class registered")
	if ClassDB.class_exists(&"Blackboard") and ClassDB.class_exists(&"LimboHSM"):
		var bb: Object = ClassDB.instantiate(&"Blackboard")
		bb.call("set_var", &"alert_level", 0.5)
		runner.call("assert_approx", float(bb.call("get_var", &"alert_level", 0.0)), 0.5, 0.0001, "LimboAI Blackboard set_var/get_var round-trips")
		var hsm: Object = ClassDB.instantiate(&"LimboHSM")
		runner.call("assert_true", hsm != null and hsm is Node, "LimboHSM instantiates cleanly")
		if hsm is Node:
			(hsm as Node).free()

	# 3. Phantom Camera v0.12.1.1 GDScript Addon
	var pcam_script: Script = load("res://addons/phantom_camera/scripts/phantom_camera/phantom_camera_3d.gd") as Script
	runner.call("assert_true", pcam_script != null, "PhantomCamera3D script loads cleanly in Godot 4.7.2")
	if pcam_script != null:
		var pcam: Node = pcam_script.new() as Node
		runner.call("assert_true", pcam != null and pcam is Node3D, "PhantomCamera3D instantiates as Node3D")
		if pcam != null:
			pcam.free()


func _on_noise_emitted(_pos: Vector3, loudness: float, _tag: StringName) -> void:
	_observed_noise_loudness = loudness


func _on_day_phase_changed(new_phase: StringName, _hour: float) -> void:
	_observed_phase = new_phase
