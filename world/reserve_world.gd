class_name ReserveWorld
extends Node3D
## Root world node for the 4.096 km x 4.096 km WILD FRAME nature reserve
## (PLAN.md §2.1, §4, §13 Stage 2, §22). Owns Terrain3D, 5-layer PBR splat maps,
## vegetation/rock instancing with distant impostor LODs, lake/river/marsh water,
## distant horizon ridge silhouettes, and the 16x16 cell RegionStreamingManager.
## Zero direct dependencies on `player/`, `ui/`, or `audio/` — tracks focus via `Signals`.

@export var terrain_vertex_spacing_m: float = 8.0
@export var terrain_region_px: int = 128
@export var foliage_sample_step_m: float = 34.0
@export var auto_build_on_ready: bool = true

var terrain: Terrain3D
var water_system: ReserveWaterSystem
var streaming_manager: RegionStreamingManager
var atmosphere_director: DayNightWeatherDirector
var sun_light: DirectionalLight3D
var world_env: WorldEnvironment
var vegetation_summary: Dictionary = {}
var is_built: bool = false


func _ready() -> void:
	Signals.player_heading_changed.connect(_on_player_heading_changed)
	Signals.settings_changed.connect(_on_settings_changed)
	if auto_build_on_ready and not is_built:
		build_world()


func _exit_tree() -> void:
	if Signals.player_heading_changed.is_connected(_on_player_heading_changed):
		Signals.player_heading_changed.disconnect(_on_player_heading_changed)
	if Signals.settings_changed.is_connected(_on_settings_changed):
		Signals.settings_changed.disconnect(_on_settings_changed)


func build_world() -> void:
	if is_built:
		return
	var seed_val: int = DeterministicRng.get_master_seed() if DeterministicRng != null else 472026
	GraphicsSafety.trace("world: lighting, sky and horizon")
	_setup_lighting_and_atmosphere()
	_setup_distant_horizon_ring(seed_val)

	GraphicsSafety.trace("world: terrain (%.0f m spacing, %d px regions)" % [terrain_vertex_spacing_m, terrain_region_px])

	terrain = ReserveTerrainGenerator.create_terrain_node(
		terrain_vertex_spacing_m, terrain_region_px
	)
	add_child(terrain)
	ReserveTerrainGenerator.populate_terrain_data(terrain, seed_val, terrain_region_px)

	var foliage_rng: RandomNumberGenerator = (
		DeterministicRng.stream(&"world_foliage")
		if DeterministicRng != null
		else RandomNumberGenerator.new()
	)
	GraphicsSafety.trace("world: vegetation and rock instancing")
	vegetation_summary = ReserveVegetationDistributor.populate_vegetation(
		terrain, foliage_rng, foliage_sample_step_m
	)
	GraphicsSafety.trace("world: %d vegetation instances; water bodies" % int(vegetation_summary.get("total", 0)))

	water_system = ReserveWaterSystem.new()
	water_system.name = "ReserveWaterSystem"
	add_child(water_system)
	water_system.build_water_bodies()

	GraphicsSafety.trace("world: region streaming and atmosphere")
	streaming_manager = RegionStreamingManager.new()
	streaming_manager.name = "RegionStreamingManager"
	add_child(streaming_manager)
	streaming_manager.setup(terrain)
	streaming_manager.update_focus(Vector3.ZERO, true)

	atmosphere_director = DayNightWeatherDirector.new()
	atmosphere_director.name = "DayNightWeatherDirector"
	add_child(atmosphere_director)
	atmosphere_director.setup_director(sun_light, world_env)
	is_built = true
	GraphicsSafety.trace("world: built")


func sample_ground_height(x: float, z: float) -> float:
	if terrain != null and terrain.data != null:
		var h: float = float(terrain.data.get_height(Vector3(x, 0.0, z)))
		if not is_nan(h):
			return h
	var fallback_noise: FastNoiseLite = ReserveLayout.make_terrain_noise(472026)
	return ReserveLayout.sample_height(x, z, fallback_noise)


func _setup_lighting_and_atmosphere() -> void:
	sun_light = DirectionalLight3D.new()
	sun_light.name = "ReserveSunLight"
	sun_light.rotation_degrees = Vector3(-42.0, -34.0, 0.0)
	sun_light.light_color = Color(1.0, 0.96, 0.89)
	sun_light.light_energy = 1.25
	sun_light.shadow_enabled = not AppConfig.headless_mode
	# Cascade count / distance per quality preset: `RenderProfile.apply_preset`.
	sun_light.light_angular_distance = 0.5
	sun_light.shadow_bias = 0.04
	sun_light.shadow_normal_bias = 1.4
	add_child(sun_light)

	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.22, 0.38, 0.58)
	sky_mat.sky_horizon_color = Color(0.64, 0.72, 0.78)
	sky_mat.ground_horizon_color = Color(0.46, 0.50, 0.48)
	sky_mat.ground_bottom_color = Color(0.16, 0.19, 0.17)

	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.72
	env.fog_enabled = true
	env.fog_light_color = Color(0.62, 0.70, 0.75)
	env.fog_density = 0.00045
	_apply_stage7_post_stack(env)

	world_env = WorldEnvironment.new()
	world_env.name = "ReserveEnvironment"
	world_env.environment = env
	add_child(world_env)
	apply_quality_flags(int(AppConfig.quality_preset))


func _apply_stage7_post_stack(env: Environment) -> void:
	# AgX tonemap, tuned AO/SSIL, restrained bloom (`RenderProfile`, playtest #22).
	RenderProfile.apply_base(env)


## Stage 8: render-quality preset from Settings (Low trims the post stack and shadows).
func apply_quality_flags(preset: int) -> void:
	var env: Environment = world_env.environment if world_env != null else null
	RenderProfile.apply_preset(env, sun_light, get_viewport() if is_inside_tree() else null, preset)


func _on_settings_changed(_snapshot: Dictionary) -> void:
	apply_quality_flags(int(AppConfig.quality_preset))


## Continuous noise ridge + tree-line + far range, fogged into the sky (playtest #19).
func _setup_distant_horizon_ring(seed_val: int) -> void:
	HorizonRidgeBuilder.build(self, seed_val)


func _on_player_heading_changed(_yaw_deg: float, world_pos: Vector3) -> void:
	if streaming_manager != null:
		streaming_manager.update_focus(world_pos, false)
