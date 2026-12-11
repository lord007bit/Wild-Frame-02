class_name RenderProfile
extends RefCounted
## Shared post stack and per-preset render budgets for the reserve (playtest #22, #23).
## - AgX tonemapping: softer highlight roll-off than ACES, so skies and backlit foliage
##   keep colour instead of clipping to flat white/orange.
## - Lighter, tighter SSAO (the old 1.6 / 1.4 settings turned every contact murky); SSIL
##   only on High+.
## - Shadow cascades and distance scale with the preset: 2 splits on Low/Medium iGPUs,
##   4 blended splits on High/Ultra.

const SHADOW_DISTANCE_M: Array[float] = [110.0, 160.0, 240.0, 380.0]
const MSAA_BY_PRESET: Array[int] = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X]


static func apply_base(env: Environment) -> void:
	var rich: bool = not AppConfig.headless_mode
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0
	env.ssao_enabled = rich
	env.ssao_radius = 1.1
	env.ssao_intensity = 1.05
	env.ssao_power = 1.1
	env.ssao_detail = 0.5
	env.ssao_horizon = 0.06
	env.ssao_sharpness = 0.98
	env.ssao_light_affect = 0.05
	env.ssao_ao_channel_affect = 0.0
	env.ssil_enabled = rich
	env.ssil_radius = 3.0
	env.ssil_intensity = 0.4
	env.glow_enabled = rich
	env.glow_intensity = 0.28
	env.glow_strength = 0.85
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.2
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	# Mid-distance stays readable: aerial perspective only tints toward the sky.
	env.fog_aerial_perspective = 0.42


## Applies the Settings quality preset (0 Low .. 3 Ultra) to the environment, sun and
## viewport. Safe to call repeatedly (settings changes).
static func apply_preset(env: Environment, sun: DirectionalLight3D, viewport: Viewport, preset: int) -> void:
	var p: int = clampi(preset, 0, 3)
	var rich: bool = not AppConfig.headless_mode
	if env != null:
		env.ssao_enabled = rich and p >= 1 and AppConfig.ambient_occlusion_enabled
		env.ssil_enabled = rich and p >= 2 and AppConfig.ambient_occlusion_enabled
		env.glow_enabled = rich and p >= 1 and AppConfig.bloom_enabled
		env.sdfgi_enabled = false
	if sun != null:
		sun.shadow_enabled = p >= 1 or AppConfig.headless_mode
		sun.directional_shadow_max_distance = SHADOW_DISTANCE_M[p]
		if p >= 2:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
			sun.directional_shadow_split_1 = 0.06
			sun.directional_shadow_split_2 = 0.18
			sun.directional_shadow_split_3 = 0.45
			sun.directional_shadow_blend_splits = true
		else:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			sun.directional_shadow_split_1 = 0.2
			sun.directional_shadow_blend_splits = false
	if viewport != null:
		viewport.msaa_3d = MSAA_BY_PRESET[p] as Viewport.MSAA


## Volumetric fog is the single most expensive effect on integrated GPUs: High+ only.
static func volumetric_fog_allowed() -> bool:
	return (
		not AppConfig.headless_mode
		and AppConfig.volumetric_fog_enabled
		and int(AppConfig.quality_preset) >= 2
	)
