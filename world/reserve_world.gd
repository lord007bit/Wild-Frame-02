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
	_setup_distant_horizon_ring()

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
	sun_light.directional_shadow_max_distance = 260.0
	# Stage 7 shadow polish: 4 PSSM splits weighted toward the near canopy, soft PCSS
	# penumbra for 16 m pines/alders, and blend splits to hide cascade seams.
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun_light.directional_shadow_split_1 = 0.06
	sun_light.directional_shadow_split_2 = 0.18
	sun_light.directional_shadow_split_3 = 0.45
	sun_light.directional_shadow_blend_splits = true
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
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = true
	env.fog_light_color = Color(0.62, 0.70, 0.75)
	env.fog_density = 0.00045
	env.fog_aerial_perspective = 0.65
	_apply_stage7_post_stack(env)

	world_env = WorldEnvironment.new()
	world_env.name = "ReserveEnvironment"
	world_env.environment = env
	add_child(world_env)
	apply_quality_flags(int(AppConfig.quality_preset))


func _apply_stage7_post_stack(env: Environment) -> void:
	# Grounding contact shadows under photoreal flora/props, soft sky bounce in forest
	# interiors, and a restrained highlight bloom (no AI-generic haze or heavy vignette).
	var rich: bool = not AppConfig.headless_mode
	env.ssao_enabled = rich
	env.ssao_radius = 1.6
	env.ssao_intensity = 1.6
	env.ssao_power = 1.4
	env.ssao_detail = 0.6
	env.ssao_light_affect = 0.12
	env.ssil_enabled = rich
	env.ssil_radius = 4.0
	env.ssil_intensity = 0.55
	env.glow_enabled = rich
	env.glow_intensity = 0.32
	env.glow_strength = 0.85
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.15
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT


## Stage 8: render-quality preset from Settings (Low trims the post stack and shadows).
func apply_quality_flags(preset: int) -> void:
	var env: Environment = world_env.environment if world_env != null else null
	var rich: bool = not AppConfig.headless_mode
	if env != null:
		env.ssao_enabled = rich and preset >= 1 and AppConfig.ambient_occlusion_enabled
		env.ssil_enabled = rich and preset >= 2 and AppConfig.ambient_occlusion_enabled
		env.glow_enabled = rich and preset >= 1 and AppConfig.bloom_enabled
		env.sdfgi_enabled = false
	if sun_light != null:
		sun_light.shadow_enabled = preset >= 1 or AppConfig.headless_mode
		var shadow_m: Array[float] = [140.0, 200.0, 260.0, 420.0]
		sun_light.directional_shadow_max_distance = shadow_m[clampi(preset, 0, 3)]
	if is_inside_tree():
		get_viewport().msaa_3d = Viewport.MSAA_4X if preset >= 3 else (Viewport.MSAA_2X if preset == 2 else Viewport.MSAA_DISABLED)


func _on_settings_changed(_snapshot: Dictionary) -> void:
	apply_quality_flags(int(AppConfig.quality_preset))


func _setup_distant_horizon_ring() -> void:
	# 8-segment outer mountain silhouette ring (~3.2 km radius) framing the 4x4 km playable core
	var ring_root := Node3D.new()
	ring_root.name = "DistantHorizonRing"
	add_child(ring_root)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.24, 0.29, 0.33)
	mat.roughness = 0.96

	for seg: int in range(8):
		var angle: float = float(seg) * (TAU / 8.0)
		var dist: float = 2950.0
		var peak := MeshInstance3D.new()
		peak.name = "HorizonRidge_%d" % seg
		var prism := PrismMesh.new()
		prism.size = Vector3(2450.0, 340.0 + float(seg % 3) * 85.0, 920.0)
		peak.mesh = prism
		peak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		peak.material_override = mat
		peak.position = Vector3(cos(angle) * dist, 120.0, sin(angle) * dist)
		peak.rotation.y = -angle + PI * 0.5
		ring_root.add_child(peak)


func _on_player_heading_changed(_yaw_deg: float, world_pos: Vector3) -> void:
	if streaming_manager != null:
		streaming_manager.update_focus(world_pos, false)
