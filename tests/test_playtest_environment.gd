extends RefCounted
## Playtest sprint, phase 2 (docs/PLAYTEST_AUDIT_REPORT.md #19-#27, X12, X16): horizon
## ridge, render profile budgets, continuous day-night palette / grading, eased weather,
## readable nights, textured vegetation LODs and the ambient stem cross-fade players.


func run(runner: SceneTree) -> void:
	_test_horizon_ridge(runner)
	_test_render_profile(runner)
	_test_director_continuity_and_night(runner)
	_test_vegetation_lods(runner)
	_test_ambient_crossfade_players(runner)


func _test_horizon_ridge(runner: SceneTree) -> void:
	var host := Node3D.new()
	var ring: Node3D = HorizonRidgeBuilder.build(host, 472026)
	runner.assert_eq(ring.get_child_count(), 3, "Horizon has apron, near ridge and far range (#19)")
	runner.assert_true(ring.get_node_or_null("HorizonRidge_0") == null, "Old prism wedges are gone (#19)")
	var noise := HorizonRidgeBuilder._make_noise(9, 0.0019)
	var h0: float = HorizonRidgeBuilder.crest_height(noise, 0.0, 150.0, 380.0)
	var h1: float = HorizonRidgeBuilder.crest_height(noise, TAU, 150.0, 380.0)
	runner.assert_approx(h0, h1, 0.01, "Ridge silhouette is seamless around the ring")
	var far_mi: MeshInstance3D = ring.get_node("HorizonRidgeFar") as MeshInstance3D
	var aabb: AABB = far_mi.mesh.get_aabb()
	var max_r: float = maxf(absf(aabb.position.x), absf(aabb.end.x))
	runner.assert_true(max_r < 4500.0, "Far range sits inside the player camera far plane (%.0f m)" % max_r)
	var near_mi: MeshInstance3D = ring.get_node("HorizonRidgeNear") as MeshInstance3D
	runner.assert_true(near_mi.material_override is ShaderMaterial, "Ridge uses the fog-blended horizon shader")
	host.free()


func _test_render_profile(runner: SceneTree) -> void:
	var env := Environment.new()
	RenderProfile.apply_base(env)
	runner.assert_eq(env.tonemap_mode, Environment.TONE_MAPPER_AGX, "AgX tonemapping (#22)")
	runner.assert_true(env.ssao_intensity < 1.6 and env.fog_aerial_perspective < 0.65, "Lighter AO and aerial perspective (#22)")
	var sun := DirectionalLight3D.new()
	RenderProfile.apply_preset(env, sun, null, 0)
	runner.assert_eq(sun.directional_shadow_mode, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, "Low preset uses 2 shadow splits (#23)")
	runner.assert_true(sun.directional_shadow_max_distance <= 120.0, "Low preset shortens shadow distance (#23)")
	RenderProfile.apply_preset(env, sun, null, 3)
	runner.assert_eq(sun.directional_shadow_mode, DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, "Ultra preset uses 4 shadow splits")
	sun.free()


func _make_director(runner: SceneTree) -> Array:
	var host := Node3D.new()
	var sun := DirectionalLight3D.new()
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.sky = sky
	env_node.environment = env
	var director := DayNightWeatherDirector.new()
	director.auto_advance_weather = false
	host.add_child(sun)
	host.add_child(env_node)
	host.add_child(director)
	runner.root.add_child(host)
	director.setup_director(sun, env_node)
	return [host, director, env, sun]


func _test_director_continuity_and_night(runner: SceneTree) -> void:
	var parts: Array = _make_director(runner)
	var host: Node3D = parts[0]
	var director: DayNightWeatherDirector = parts[1]
	var env: Environment = parts[2]
	var sun: DirectionalLight3D = parts[3]
	var saved_hour: float = GameClock.hour_24
	director.transition_weather(&"clear", 0.0, true)

	var max_jump: float = 0.0
	var max_sun_jump: float = 0.0
	var prev_c: Color = Color.BLACK
	var prev_s: Color = Color.BLACK
	var t: float = 0.0
	while t < 24.0:
		var c: Color = director._sample_sky_palette(sin(((t - 6.0) / 12.0) * PI), t, 0.14)["horizon"]
		GameClock.set_time_hours(t)
		director.evaluate_immediate(0.0)
		if t > 0.0:
			max_jump = maxf(max_jump, Vector3(c.r - prev_c.r, c.g - prev_c.g, c.b - prev_c.b).length())
			max_sun_jump = maxf(max_sun_jump, Vector3(sun.light_color.r - prev_s.r, sun.light_color.g - prev_s.g, sun.light_color.b - prev_s.b).length())
		prev_c = c
		prev_s = sun.light_color
		t += 0.05
	runner.assert_true(max_jump < 0.08, "Sky palette changes continuously through the day (max step %.3f) (#27)" % max_jump)
	runner.assert_true(max_sun_jump < 0.08, "Sun colour ramps without pops (max step %.3f) (#25)" % max_sun_jump)

	var pair: Array = director._select_lut_blend(17.4, &"clear", 0.0)
	runner.assert_eq(pair[1], ColorGradingLutLibrary.LUT_GOLDEN_HOUR, "Low evening sun grades toward golden hour (#25)")

	GameClock.set_time_hours(0.5)
	director.evaluate_immediate(0.0)
	runner.assert_true(director.moon_light.light_energy >= 0.25, "Clear night has a usable moon key (#24)")
	runner.assert_true(env.ambient_light_energy >= 0.6 and env.ambient_light_sky_contribution < 0.6, "Night keeps an ambient floor (#24)")
	runner.assert_true(env.tonemap_exposure >= 1.1 * AppConfig.brightness, "Night exposure is lifted (#24)")

	GameClock.set_time_hours(10.0)
	director.transition_weather(&"clear", 0.0, true)
	var clear_fog: float = env.fog_density
	director.transition_weather(&"fog", 0.85, false)
	director.evaluate_immediate(0.1)
	runner.assert_true(env.fog_density < clear_fog * 2.0, "Scheduled weather does not snap the fog (#27)")
	for i: int in range(60):
		director.evaluate_immediate(1.0)
	runner.assert_true(env.fog_density > clear_fog * 4.0, "Fog eases in over time")
	director.transition_weather(&"clear", 0.0, true)
	GameClock.set_time_hours(saved_hour)
	host.queue_free()


func _test_vegetation_lods(runner: SceneTree) -> void:
	var shader: Shader = load(ReserveVegetationDistributor.FOLIAGE_WIND_SHADER_PATH) as Shader
	runner.assert_true(shader.code.contains("impostor_mode"), "Foliage shader has the distant impostor path (#20)")
	var spec: Dictionary = ReserveVegetationDistributor.get_mesh_slot_specs()[0]
	var packed: PackedScene = ReserveVegetationDistributor._build_lod_packed_scene(
		str(spec["glb"]), spec["impostor_size"] as Vector2, spec["impostor_tint"] as Color, shader, 0.14, 0.02, 16.6
	)
	var root: Node = packed.instantiate()
	var lod0: MeshInstance3D = root.get_node("MeshLOD0") as MeshInstance3D
	var lod2: MeshInstance3D = root.get_node("MeshLOD2") as MeshInstance3D
	var lod2_ok: bool = lod2.mesh != null and lod2.mesh.get_surface_count() == lod0.mesh.get_surface_count() and lod2.mesh.get_aabb().size.y > 12.0
	runner.assert_true(lod2_ok, "Legacy LOD2 is the textured mesh, not a crossed card (#21, X16)")
	root.free()
	runner.assert_true(float(spec["r2"]) <= 700.0, "Legacy trees cull before they would need a card")
	for s: Dictionary in ReserveVegetationDistributor.get_mesh_slot_specs():
		if not bool(s.get("authored_lods", false)):
			continue
		var apacked: PackedScene = ReserveVegetationDistributor._build_authored_lod_scene(str(s["glb"]), shader, 0.12, 0.02, 24.0)
		var aroot: Node = apacked.instantiate()
		var imp: MeshInstance3D = aroot.get_node("MeshLOD3") as MeshInstance3D
		var mat: ShaderMaterial = imp.mesh.surface_get_material(0) as ShaderMaterial
		runner.assert_true(mat != null and bool(mat.get_shader_parameter("impostor_mode")), "%s LOD3 renders as a camera-facing impostor" % str(s["name"]))
		var lod0_mat: ShaderMaterial = (aroot.get_node("MeshLOD0") as MeshInstance3D).mesh.surface_get_material(0) as ShaderMaterial
		runner.assert_true(lod0_mat != null and not bool(lod0_mat.get_shader_parameter("impostor_mode")), "%s LOD0 stays a normal mesh" % str(s["name"]))
		aroot.free()
		break


func _test_ambient_crossfade_players(runner: SceneTree) -> void:
	var amb := AmbientSoundscapeController.new()
	runner.root.add_child(amb)
	runner.assert_true(amb.get_node_or_null("AmbientStem_circadian_B") != null, "Each ambient channel has a cross-fade partner (#27)")
	amb.queue_free()
