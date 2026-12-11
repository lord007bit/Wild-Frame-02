class_name DayNightWeatherDirector
extends Node3D
## Drives WILD FRAME's continuous 24-hour day-night solar/lunar ephemeris,
## 8 retained `4K` `.hdr` sky panoramas, 4 calibrated 3D color-grading LUTs,
## volumetric/basin fog, 6-state deterministic weather (`clear`, `overcast`,
## `fog`, `rain`, `wind`, `storm`), wind gust oscillation, lightning/thunder,
## and camera-following rain/mist `GPUParticles3D`
## (`res://world/atmosphere/`, PLAN.md §4, §10, §13 Stage 6, §23).

## 2K EXR copies of the Poly Haven 4K sources (CC0), kept in an imported folder so exports
## pack them (the 4K originals sit in `.gdignore` acquisition folders that never ship).
const HDRI_DIR: String = "res://world/atmosphere/hdri/"
const HDRI_PATHS: Dictionary = {
	&"dawn_clear": HDRI_DIR + "spruit_sunrise_2k.exr",
	&"dawn_mist": HDRI_DIR + "misty_pines_2k.exr",
	&"day_clear": HDRI_DIR + "kloofendal_48d_partly_cloudy_2k.exr",
	&"day_breeze": HDRI_DIR + "nature_reserve_forest_2k.exr",
	&"autumn_wind": HDRI_DIR + "autumn_forest_04_2k.exr",
	&"overcast_sky": HDRI_DIR + "farmland_overcast_2k.exr",
	&"dusk_golden": HDRI_DIR + "qwantani_sunset_2k.exr",
	&"night_clear": HDRI_DIR + "rogland_clear_night_2k.exr",
}

## Real-time seconds for HDRI cross-fades and for fog / cloud / mist to ease toward a
## new weather (playtest #27: nothing snaps unless a transition is explicitly instant).
const SKY_FADE_SEC: float = 20.0
const ATMOS_EASE_SEC: float = 14.0
const RAIN_EASE_SEC: float = 6.0
const SKY_BLEND_SHADER_PATH: String = "res://world/atmosphere/sky_blend.gdshader"

const WEATHER_ORDER: Array[StringName] = [
	&"clear", &"overcast", &"fog", &"rain", &"wind", &"storm",
]

@export var auto_advance_weather: bool = true
@export var enable_hdri_panoramas: bool = true

var sun_light: DirectionalLight3D
var moon_light: DirectionalLight3D
var world_env: WorldEnvironment
var rain_particles: GPUParticles3D
var mist_particles: GPUParticles3D
var lut_library: ColorGradingLutLibrary = ColorGradingLutLibrary.new()

var active_hdri_key: StringName = &"dawn_clear"
var gust_factor: float = 0.20
var effective_wind_mps: float = 3.2
var rain_intensity: float = 0.0
var mist_intensity: float = 0.25
var cloud_cover: float = 0.15
var lightning_flash_energy: float = 0.0
var scene_kelvin: int = 5500

var _target_weather: StringName = &"clear"
var _target_intensity: float = 0.0
var _blended_intensity: float = 0.0
var _weather_hold_timer_sec: float = 210.0
var _thunder_pending_sec: float = -1.0
var _thunder_pending_intensity: float = 0.0
var _lightning_cooldown_sec: float = 18.0
var _gust_time_sec: float = 0.0
var _snapshot_emit_accum_sec: float = 0.0
var _observer_pos: Vector3 = Vector3(0.0, 22.0, 0.0)
var _weather_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _procedural_sky_mat: ProceduralSkyMaterial
var _panorama_sky_mat: PanoramaSkyMaterial
var _sky_blend_mat: ShaderMaterial
var _pano_a_key: StringName = &""
var _pano_b_key: StringName = &""
var _pano_blend: float = 1.0
var _fog_density: float = 0.00038
var _snap_next: bool = true
var _frame_delta: float = 0.0
var _cached_hdris: Dictionary = {}


func setup_director(p_sun: DirectionalLight3D, p_env: WorldEnvironment) -> void:
	sun_light = p_sun
	world_env = p_env
	if world_env != null and world_env.environment != null and world_env.environment.sky != null:
		_procedural_sky_mat = world_env.environment.sky.sky_material as ProceduralSkyMaterial
	_ensure_moon_light()
	_ensure_weather_particles()
	lut_library.load_all_strips()
	var seed_val: int = DeterministicRng.get_master_seed() if DeterministicRng != null else 20261205
	_weather_rng.seed = int((seed_val * 2654435761) & 0x7FFFFFFF)
	if GameClock != null:
		_target_weather = GameClock.weather_id
		_target_intensity = GameClock.weather_intensity
		_blended_intensity = _target_intensity
	evaluate_immediate(0.0)


func _ready() -> void:
	Signals.weather_changed.connect(_on_weather_changed)
	Signals.player_heading_changed.connect(_on_player_heading_changed)


func _exit_tree() -> void:
	if Signals.weather_changed.is_connected(_on_weather_changed):
		Signals.weather_changed.disconnect(_on_weather_changed)
	if Signals.player_heading_changed.is_connected(_on_player_heading_changed):
		Signals.player_heading_changed.disconnect(_on_player_heading_changed)
	if world_env != null and world_env.environment != null:
		world_env.environment.adjustment_color_correction = null
	if _panorama_sky_mat != null:
		_panorama_sky_mat.panorama = null
	if _sky_blend_mat != null:
		_sky_blend_mat.set_shader_parameter(&"pano_a", null)
		_sky_blend_mat.set_shader_parameter(&"pano_b", null)
	_cached_hdris.clear()
	lut_library.clear()


func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	evaluate_immediate(delta)


func transition_weather(
	weather_id: StringName,
	intensity: float = 0.65,
	instant: bool = false
) -> void:
	var valid_id: StringName = weather_id if WEATHER_ORDER.has(weather_id) else &"clear"
	var clamped_int: float = 0.0 if valid_id == &"clear" else clampf(intensity, 0.15, 1.0)
	_target_weather = valid_id
	_target_intensity = clamped_int
	if instant:
		_blended_intensity = clamped_int
	if GameClock != null:
		GameClock.set_weather(valid_id, clamped_int)
		var base_wind: float = _default_wind_speed_for_weather(valid_id, clamped_int)
		GameClock.set_wind(GameClock.wind_direction_xz, base_wind)
	# Scheduled / F7 changes ease in over `ATMOS_EASE_SEC`; only explicit instant changes
	# (loads, tests, rest) snap the sky, fog and particles (#27).
	if instant:
		evaluate_immediate(0.0)


func cycle_next_weather() -> StringName:
	var cur: StringName = GameClock.weather_id if GameClock != null else &"clear"
	var idx: int = (WEATHER_ORDER.find(cur) + 1) % WEATHER_ORDER.size()
	var next_w: StringName = WEATHER_ORDER[idx]
	var next_int: float = 0.0 if next_w == &"clear" else 0.72
	transition_weather(next_w, next_int, false)
	return next_w


func evaluate_immediate(delta: float) -> void:
	var hour_24: float = GameClock.hour_24 if GameClock != null else 6.5
	var phase_id: StringName = GameClock.compute_phase_for_hour(hour_24)
	var w_id: StringName = GameClock.weather_id if GameClock != null else _target_weather
	_blended_intensity = move_toward(_blended_intensity, _target_intensity, maxf(delta, 0.02) * 0.65)
	if delta == 0.0:
		_blended_intensity = _target_intensity

	_tick_weather_scheduler_and_storms(delta, w_id, _blended_intensity)
	_tick_wind_and_shader_globals(delta, w_id, _blended_intensity)
	_snap_next = delta == 0.0
	_frame_delta = delta
	_update_ephemeris_lights(hour_24, w_id, _blended_intensity)
	_update_sky_fog_and_lut(hour_24, phase_id, w_id, _blended_intensity)
	_update_weather_particles(w_id, _blended_intensity)

	_snapshot_emit_accum_sec += delta
	if delta == 0.0 or _snapshot_emit_accum_sec >= 0.25:
		_snapshot_emit_accum_sec = 0.0
		Signals.atmosphere_updated.emit(get_atmosphere_snapshot())


static func hdri_file_exists(res_path: String) -> bool:
	if ResourceLoader.exists(res_path):
		return true
	return FileAccess.file_exists(ProjectSettings.globalize_path(res_path))


static func select_hdri_key(phase_id: StringName, weather_id: StringName) -> StringName:
	if weather_id == &"overcast" or weather_id == &"rain" or weather_id == &"storm":
		return &"night_clear" if phase_id == &"night" else &"overcast_sky"
	if weather_id == &"fog" or weather_id == &"mist":
		return &"night_clear" if phase_id == &"night" else &"dawn_mist"
	match phase_id:
		&"dawn":
			return &"autumn_wind" if weather_id == &"wind" else &"dawn_clear"
		&"dusk":
			return &"autumn_wind" if weather_id == &"wind" else &"dusk_golden"
		&"night":
			return &"night_clear"
		_:
			return &"day_breeze" if weather_id == &"wind" else &"day_clear"


func get_atmosphere_snapshot() -> Dictionary:
	var hour_24: float = GameClock.hour_24 if GameClock != null else 6.5
	var phase_id: StringName = GameClock.compute_phase_for_hour(hour_24)
	var w_id: StringName = GameClock.weather_id if GameClock != null else &"clear"
	var horizon_c := Color(0.62, 0.74, 0.84)
	if _procedural_sky_mat != null:
		horizon_c = _procedural_sky_mat.sky_horizon_color
	return {
		"hour_24": hour_24,
		"phase_id": phase_id,
		"weather_id": w_id,
		"weather_intensity": _blended_intensity,
		"hdri_key": active_hdri_key,
		"hdri_path": str(HDRI_PATHS.get(active_hdri_key, "")),
		"primary_lut": lut_library.active_primary_lut,
		"secondary_lut": lut_library.active_secondary_lut,
		"lut_blend": lut_library.active_blend_weight,
		"sun_energy": sun_light.light_energy if sun_light != null else 0.0,
		"moon_energy": moon_light.light_energy if moon_light != null else 0.0,
		"fog_density": world_env.environment.fog_density if (world_env != null and world_env.environment != null) else 0.0,
		"cloud_cover": cloud_cover,
		"rain_intensity": rain_intensity,
		"mist_intensity": mist_intensity,
		"gust_factor": gust_factor,
		"effective_wind_mps": effective_wind_mps,
		"scene_kelvin": scene_kelvin,
		"sky_horizon_color": horizon_c,
	}


func trigger_storm_lightning(flash_strength: float = 0.9, distance_km: float = 1.4) -> void:
	lightning_flash_energy = clampf(flash_strength, 0.2, 1.5)
	_thunder_pending_sec = clampf(distance_km * 2.9, 0.25, 9.0)
	_thunder_pending_intensity = clampf(flash_strength, 0.25, 1.0)


func _tick_weather_scheduler_and_storms(delta: float, w_id: StringName, w_int: float) -> void:
	if lightning_flash_energy > 0.0:
		lightning_flash_energy = maxf(0.0, lightning_flash_energy - delta * 4.8)

	if _thunder_pending_sec >= 0.0:
		_thunder_pending_sec -= delta
		if _thunder_pending_sec <= 0.0:
			_thunder_pending_sec = -1.0
			Signals.thunder_triggered.emit(_thunder_pending_intensity, 0.0)
			Signals.noise_emitted.emit(_observer_pos + Vector3(0.0, 60.0, 0.0), 0.36 * _thunder_pending_intensity, &"thunder")

	if w_id == &"storm" and delta > 0.0:
		_lightning_cooldown_sec -= delta
		if _lightning_cooldown_sec <= 0.0:
			_lightning_cooldown_sec = _weather_rng.randf_range(11.0, 26.0)
			trigger_storm_lightning(_weather_rng.randf_range(0.65, 1.0), _weather_rng.randf_range(0.8, 2.8))

	if auto_advance_weather and delta > 0.0 and GameClock != null and not GameClock.paused:
		_weather_hold_timer_sec -= delta
		if _weather_hold_timer_sec <= 0.0:
			_weather_hold_timer_sec = _weather_rng.randf_range(180.0, 340.0)
			var next_w: StringName = _pick_markov_next_weather(w_id)
			var next_int: float = 0.0 if next_w == &"clear" else _weather_rng.randf_range(0.45, 0.88)
			transition_weather(next_w, next_int, false)


func _pick_markov_next_weather(cur: StringName) -> StringName:
	var table: Dictionary = {
		&"clear": [&"clear", &"overcast", &"wind", &"fog"],
		&"overcast": [&"clear", &"rain", &"fog", &"wind"],
		&"fog": [&"clear", &"overcast", &"rain"],
		&"rain": [&"overcast", &"storm", &"fog", &"clear"],
		&"wind": [&"clear", &"overcast", &"storm"],
		&"storm": [&"rain", &"overcast", &"wind"],
	}
	var options: Array = table.get(cur, [&"clear", &"overcast"])
	return options[_weather_rng.randi_range(0, options.size() - 1)] as StringName


func _tick_wind_and_shader_globals(delta: float, w_id: StringName, w_int: float) -> void:
	_gust_time_sec += delta
	var base_gust: float = 0.16
	if w_id == &"wind":
		base_gust = lerpf(0.38, 0.78, w_int)
	elif w_id == &"storm":
		base_gust = lerpf(0.55, 0.95, w_int)
	elif w_id == &"rain":
		base_gust = lerpf(0.24, 0.48, w_int)
	var osc: float = 0.5 + 0.5 * (sin(_gust_time_sec * 0.73) * 0.65 + cos(_gust_time_sec * 1.91) * 0.35)
	gust_factor = clampf(base_gust * (0.55 + 0.75 * osc), 0.04, 1.0)

	var base_spd: float = GameClock.wind_speed_mps if GameClock != null else 3.2
	effective_wind_mps = base_spd * (1.0 + gust_factor * 0.35)
	if GameClock != null:
		GameClock.wind_gust_mps = effective_wind_mps - base_spd

	var rain_target: float = 0.0
	if w_id == &"rain":
		rain_target = clampf(0.25 + w_int * 0.65, 0.0, 1.0)
	elif w_id == &"storm":
		rain_target = clampf(0.60 + w_int * 0.40, 0.0, 1.0)
	rain_intensity = _ease(rain_intensity, rain_target, delta, RAIN_EASE_SEC)

	var wind_dir: Vector2 = GameClock.wind_direction_xz if GameClock != null else Vector2(0.9487, 0.3162)
	RenderingServer.global_shader_parameter_set(&"wf_wind_dir", wind_dir)
	RenderingServer.global_shader_parameter_set(&"wf_wind_speed", effective_wind_mps)
	RenderingServer.global_shader_parameter_set(&"wf_wind_gust", gust_factor)
	RenderingServer.global_shader_parameter_set(&"wf_rain_wetness", rain_intensity)


func _update_ephemeris_lights(hour_24: float, w_id: StringName, w_int: float) -> void:
	var sun_alt: float = sin(((hour_24 - 6.0) / 12.0) * PI)
	var azimuth_deg: float = lerpf(-82.0, 98.0, fposmod(hour_24 - 5.0, 24.0) / 16.0)
	cloud_cover = _ease_frame(cloud_cover, _compute_cloud_cover(w_id, w_int), ATMOS_EASE_SEC)
	var cloud_trans: float = lerpf(1.0, 0.26, cloud_cover)

	if sun_light != null:
		var pitch_deg: float = -clampf(rad_to_deg(asin(clampf(sun_alt, -0.98, 0.98))), -78.0, 78.0)
		sun_light.rotation_degrees = Vector3(pitch_deg if sun_alt >= -0.05 else -14.0, azimuth_deg, 0.0)
		var daylight_t: float = smoothstep(-0.06, 0.28, sun_alt)
		# Three-stop ramp (#25): deep orange at the horizon, gold through the golden hour,
		# neutral white by mid-morning / mid-afternoon.
		var horizon_c := Color(1.00, 0.56, 0.30)
		var golden_c := Color(1.00, 0.79, 0.56)
		var noon_c := Color(1.00, 0.97, 0.91)
		var overcast_c := Color(0.82, 0.87, 0.93)
		sun_light.light_color = (
			horizon_c.lerp(golden_c, smoothstep(-0.02, 0.12, sun_alt))
			.lerp(noon_c, smoothstep(0.12, 0.5, sun_alt))
			.lerp(overcast_c, cloud_cover * 0.72)
		)
		sun_light.light_energy = (daylight_t * 1.35 * cloud_trans) + lightning_flash_energy * 1.8

	if moon_light != null:
		# Readable night (#24): a cool moon key strong enough to model terrain and trees.
		var night_t: float = smoothstep(0.05, -0.22, sun_alt)
		moon_light.light_energy = night_t * lerpf(0.34, 0.13, cloud_cover)


func _update_sky_fog_and_lut(
	hour_24: float,
	phase_id: StringName,
	w_id: StringName,
	w_int: float
) -> void:
	active_hdri_key = select_hdri_key(phase_id, w_id)
	scene_kelvin = _compute_scene_kelvin(hour_24, w_id)
	var sun_alt: float = sin(((hour_24 - 6.0) / 12.0) * PI)
	# Continuous dawn mist window (was a hard step at 05:00 / 08:12).
	var dawn_mist_boost: float = 0.35 * smoothstep(4.6, 5.4, hour_24) * (1.0 - smoothstep(7.6, 8.6, hour_24))
	var mist_target: float = clampf(
		(lerpf(0.25, 0.95, w_int) if w_id == &"fog" else dawn_mist_boost) + rain_intensity * 0.28, 0.0, 1.0
	)
	mist_intensity = _ease_frame(mist_intensity, mist_target, ATMOS_EASE_SEC)
	_fog_density = _ease_frame(_fog_density, _target_fog_density(w_id, w_int, dawn_mist_boost), ATMOS_EASE_SEC)
	if world_env == null or world_env.environment == null:
		return
	var env: Environment = world_env.environment
	var sky_cols: Dictionary = _sample_sky_palette(sun_alt, hour_24, cloud_cover)
	_apply_sky_material(env, sky_cols, sun_alt)
	_apply_ambient(env, sun_alt)

	env.fog_enabled = true
	env.fog_light_color = sky_cols["horizon"] as Color
	env.fog_density = _fog_density
	env.fog_aerial_perspective = lerpf(0.42, 0.25, clampf(mist_intensity, 0.0, 1.0))
	env.fog_height = ReserveLayout.WATER_LEVEL_Y + 7.5
	env.fog_height_density = mist_intensity * 0.14
	env.volumetric_fog_enabled = RenderProfile.volumetric_fog_allowed() and (mist_intensity > 0.18 or rain_intensity > 0.2)
	env.volumetric_fog_density = clampf(_fog_density * 6.5, 0.002, 0.045)
	# AgX night lift (#24): darkness reads as moonlit, not as a black screen.
	var exposure: float = lerpf(1.14, 1.0, smoothstep(-0.25, 0.35, sun_alt))
	env.tonemap_exposure = (exposure + lightning_flash_energy * 0.35) * AppConfig.brightness

	var lut_pair: Array = _select_lut_blend(hour_24, w_id, mist_intensity)
	var lut_tex: ImageTexture3D = lut_library.update_blended_lut_3d(
		lut_pair[0] as StringName, lut_pair[1] as StringName, float(lut_pair[2])
	)
	env.adjustment_enabled = (lut_tex != null) and AppConfig.color_grading_enabled
	env.adjustment_color_correction = lut_tex


func _target_fog_density(w_id: StringName, w_int: float, dawn_mist_boost: float) -> float:
	match w_id:
		&"fog":
			return lerpf(0.0022, 0.0085, w_int)
		&"storm":
			return lerpf(0.0018, 0.0046, w_int)
		&"rain":
			return lerpf(0.0011, 0.0028, w_int)
		&"overcast":
			return lerpf(0.00065, 0.0014, w_int)
		_:
			return lerpf(0.00038, 0.00105, clampf(dawn_mist_boost / 0.35, 0.0, 1.0))


## Ambient floor (#24/#25): the sky alone gave black nights and flat orange evenings, so a
## neutral fill colour is mixed in, cool and dim at night, neutral by day.
func _apply_ambient(env: Environment, sun_alt: float) -> void:
	var day_t: float = smoothstep(-0.18, 0.35, sun_alt)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.20, 0.26, 0.40).lerp(Color(0.60, 0.64, 0.68), day_t)
	env.ambient_light_sky_contribution = lerpf(0.5, 0.78, day_t)
	env.ambient_light_energy = lerpf(0.62, 1.0, day_t)


## Exponential ease toward `target` with time constant `tau_sec`; snaps on instant frames.
func _ease(current: float, target: float, delta: float, tau_sec: float) -> float:
	if delta <= 0.0:
		return target
	return lerpf(current, target, 1.0 - exp(-delta / maxf(tau_sec, 0.001)))


func _ease_frame(current: float, target: float, tau_sec: float) -> float:
	if _snap_next:
		return target
	return _ease(current, target, _frame_delta, tau_sec)


func _apply_sky_material(env: Environment, sky_cols: Dictionary, sun_alt: float) -> void:
	if _procedural_sky_mat != null:
		_procedural_sky_mat.sky_top_color = sky_cols["top"] as Color
		_procedural_sky_mat.sky_horizon_color = sky_cols["horizon"] as Color
		_procedural_sky_mat.ground_horizon_color = (sky_cols["horizon"] as Color).darkened(0.34)
		_procedural_sky_mat.ground_bottom_color = Color(0.10, 0.13, 0.12)
		_procedural_sky_mat.sky_energy_multiplier = float(sky_cols["energy"]) + lightning_flash_energy * 0.8

	if AppConfig.headless_mode or not enable_hdri_panoramas or env.sky == null:
		return
	var mat: ShaderMaterial = _ensure_sky_blend_material()
	var tex_new: Texture2D = _get_hdri(active_hdri_key)
	if mat == null or tex_new == null:
		return
	if _pano_b_key == &"":
		_pano_a_key = active_hdri_key
		_pano_b_key = active_hdri_key
		_pano_blend = 1.0
	elif active_hdri_key != _pano_b_key:
		# Cross-fade from what is fully shown now to the new panorama (#27).
		_pano_a_key = _pano_b_key if _pano_blend >= 0.5 else _pano_a_key
		_pano_b_key = active_hdri_key
		_pano_blend = 0.0
	_pano_blend = 1.0 if _snap_next else move_toward(_pano_blend, 1.0, _frame_delta / SKY_FADE_SEC)
	var day_t: float = smoothstep(-0.2, 0.35, sun_alt)
	mat.set_shader_parameter(&"pano_a", _get_hdri(_pano_a_key))
	mat.set_shader_parameter(&"pano_b", tex_new)
	mat.set_shader_parameter(&"blend", _pano_blend)
	mat.set_shader_parameter(&"energy", clampf(
		lerpf(0.28, 1.05, smoothstep(-0.25, 0.35, sun_alt)) * lerpf(1.0, 0.62, cloud_cover), 0.18, 1.25
	) + lightning_flash_energy * 0.8)
	# Day-night palette survives on top of the photographed sky (X12).
	mat.set_shader_parameter(&"tint_top", sky_cols["top"] as Color)
	mat.set_shader_parameter(&"tint_horizon", sky_cols["horizon"] as Color)
	mat.set_shader_parameter(&"tint_amount", lerpf(0.42, 0.14, day_t))
	mat.set_shader_parameter(&"tint_energy", float(sky_cols["energy"]))
	if env.sky.sky_material != mat:
		env.sky.sky_material = mat


func _ensure_sky_blend_material() -> ShaderMaterial:
	if _sky_blend_mat == null and ResourceLoader.exists(SKY_BLEND_SHADER_PATH):
		var shader: Shader = load(SKY_BLEND_SHADER_PATH) as Shader
		if shader != null:
			_sky_blend_mat = ShaderMaterial.new()
			_sky_blend_mat.shader = shader
	return _sky_blend_mat


func _get_hdri(key: StringName) -> Texture2D:
	var hdr_path: String = str(HDRI_PATHS.get(key, ""))
	if hdr_path.is_empty() or not hdri_file_exists(hdr_path):
		return null
	if not _cached_hdris.has(key):
		_cached_hdris[key] = _load_hdri_texture(hdr_path)
	return _cached_hdris.get(key) as Texture2D


func _load_hdri_texture(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		return load(res_path) as Texture2D
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img := Image.new()
		if img.load(abs_path) == OK:
			return ImageTexture.create_from_image(img)
	return null


## Continuous sky palette driven by sun altitude (#27): golden at the horizon (dawn or
## dusk flavour), blue by day, lifted moonlit blue at night (#24).
func _sample_sky_palette(sun_alt: float, hour_24: float, clouds: float) -> Dictionary:
	var morning: bool = hour_24 < 12.0
	var gold_top: Color = Color(0.18, 0.28, 0.48) if morning else Color(0.16, 0.22, 0.42)
	var gold_hor: Color = Color(0.86, 0.62, 0.46) if morning else Color(0.90, 0.54, 0.36)
	var day_top := Color(0.19, 0.37, 0.62)
	var day_hor := Color(0.64, 0.75, 0.83)
	var night_top := Color(0.035, 0.06, 0.13)
	var night_hor := Color(0.10, 0.15, 0.25)
	var day_t: float = smoothstep(0.02, 0.40, sun_alt)
	var night_t: float = smoothstep(0.0, -0.22, sun_alt)
	var top: Color = gold_top.lerp(day_top, day_t).lerp(night_top, night_t)
	var hor: Color = gold_hor.lerp(day_hor, day_t).lerp(night_hor, night_t)
	var energy: float = lerpf(lerpf(0.76, 1.0, day_t), 0.36, night_t)
	var grey_top := Color(0.36, 0.40, 0.44)
	var grey_hor := Color(0.54, 0.58, 0.61)
	var night_dim: float = smoothstep(-0.28, 0.12, sun_alt)
	return {
		"top": top.lerp(grey_top * maxf(night_dim, 0.22), clouds * 0.78),
		"horizon": hor.lerp(grey_hor * maxf(night_dim, 0.25), clouds * 0.82),
		"energy": energy * lerpf(1.0, 0.68, clouds),
	}


## Continuous grading weights from sun altitude (#25): neutral -> golden as the sun nears
## the horizon, golden -> cool twilight below it. No hard switches at fixed hours.
func _select_lut_blend(hour_24: float, w_id: StringName, mist_amt: float) -> Array:
	var sun_alt: float = sin(((hour_24 - 6.0) / 12.0) * PI)
	if sun_alt < 0.0:
		var twilight_t: float = smoothstep(0.0, -0.2, sun_alt)
		return [ColorGradingLutLibrary.LUT_GOLDEN_HOUR, ColorGradingLutLibrary.LUT_COOL_TWILIGHT, twilight_t]
	var golden_w: float = 1.0 - smoothstep(0.0, 0.30, sun_alt)
	var mist_w: float = smoothstep(0.2, 0.65, mist_amt) if (w_id == &"fog" or hour_24 < 9.0) else 0.0
	if mist_w > golden_w and mist_w > 0.05:
		return [ColorGradingLutLibrary.LUT_NEUTRAL_DAYLIGHT, ColorGradingLutLibrary.LUT_MORNING_MIST, mist_w]
	if golden_w > 0.01:
		return [ColorGradingLutLibrary.LUT_NEUTRAL_DAYLIGHT, ColorGradingLutLibrary.LUT_GOLDEN_HOUR, golden_w]
	var wet_w: float = 0.38 * smoothstep(0.6, 0.9, cloud_cover)
	if wet_w > 0.01:
		return [ColorGradingLutLibrary.LUT_NEUTRAL_DAYLIGHT, ColorGradingLutLibrary.LUT_COOL_TWILIGHT, wet_w]
	return [ColorGradingLutLibrary.LUT_NEUTRAL_DAYLIGHT, ColorGradingLutLibrary.LUT_NEUTRAL_DAYLIGHT, 0.0]


## Particle overdraw budget per quality preset (#23): Low 45 %, Medium 70 %, High+ 100 %.
static func _particle_budget() -> float:
	return [0.45, 0.7, 1.0, 1.0][clampi(int(AppConfig.quality_preset), 0, 3)]


func _update_weather_particles(w_id: StringName, _w_int: float) -> void:
	if rain_particles != null:
		rain_particles.global_position = _observer_pos + Vector3(0.0, 14.0, 0.0)
		var should_rain: bool = (rain_intensity > 0.05) and (not AppConfig.headless_mode)
		rain_particles.emitting = should_rain
		rain_particles.amount_ratio = clampf(rain_intensity, 0.15, 1.0) * _particle_budget()
		var pmat: ParticleProcessMaterial = rain_particles.process_material as ParticleProcessMaterial
		if pmat != null and GameClock != null:
			var wd: Vector2 = GameClock.wind_direction_xz * effective_wind_mps
			pmat.direction = Vector3(wd.x * 0.08, -1.0, wd.y * 0.08).normalized()

	if mist_particles != null:
		mist_particles.global_position = _observer_pos + Vector3(0.0, 1.6, 0.0)
		var should_mist: bool = (mist_intensity > 0.3 or w_id == &"fog") and (not AppConfig.headless_mode)
		mist_particles.emitting = should_mist
		mist_particles.amount_ratio = clampf(mist_intensity, 0.20, 1.0) * _particle_budget()


func _ensure_moon_light() -> void:
	if moon_light != null:
		return
	moon_light = DirectionalLight3D.new()
	moon_light.name = "ReserveMoonLight"
	moon_light.rotation_degrees = Vector3(-48.0, 142.0, 0.0)
	moon_light.light_color = Color(0.68, 0.78, 0.96)
	moon_light.light_energy = 0.0
	moon_light.shadow_enabled = false
	add_child(moon_light)


func _ensure_weather_particles() -> void:
	if rain_particles == null:
		rain_particles = GPUParticles3D.new()
		rain_particles.name = "RainParticles"
		rain_particles.amount = 900
		rain_particles.lifetime = 1.15
		rain_particles.visibility_aabb = AABB(Vector3(-28.0, -22.0, -28.0), Vector3(56.0, 36.0, 56.0))
		rain_particles.emitting = false
		var r_pmat := ParticleProcessMaterial.new()
		r_pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		r_pmat.emission_box_extents = Vector3(20.0, 1.5, 20.0)
		r_pmat.direction = Vector3(0.12, -1.0, 0.05).normalized()
		r_pmat.spread = 3.5
		r_pmat.initial_velocity_min = 16.0
		r_pmat.initial_velocity_max = 22.0
		r_pmat.gravity = Vector3(0.0, -9.8, 0.0)
		rain_particles.process_material = r_pmat
		var streak := BoxMesh.new()
		streak.size = Vector3(0.014, 0.42, 0.014)
		var streak_mat := StandardMaterial3D.new()
		streak_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		streak_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		streak_mat.albedo_color = Color(0.76, 0.83, 0.90, 0.34)
		streak.material = streak_mat
		rain_particles.draw_pass_1 = streak
		add_child(rain_particles)

	if mist_particles == null:
		mist_particles = _build_mist_particles()
		add_child(mist_particles)


## Soft low wisps (#26): small radial-falloff cards with proximity and distance fade
## instead of 3.6 x 2.2 m hard-edged quads, drifting slowly downwind.
func _build_mist_particles() -> GPUParticles3D:
	var mp := GPUParticles3D.new()
	mp.name = "MistParticles"
	mp.amount = 56
	mp.lifetime = 9.0
	mp.visibility_aabb = AABB(Vector3(-32.0, -6.0, -32.0), Vector3(64.0, 14.0, 64.0))
	mp.emitting = false
	var m_pmat := ParticleProcessMaterial.new()
	m_pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m_pmat.emission_box_extents = Vector3(24.0, 1.2, 24.0)
	m_pmat.direction = Vector3(1.0, 0.02, 0.25).normalized()
	m_pmat.spread = 35.0
	m_pmat.initial_velocity_min = 0.15
	m_pmat.initial_velocity_max = 0.5
	m_pmat.gravity = Vector3.ZERO
	m_pmat.scale_min = 0.7
	m_pmat.scale_max = 1.6
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.3, Color(1, 1, 1, 1))
	fade.add_point(0.7, Color(1, 1, 1, 1))
	var fade_tex := GradientTexture1D.new()
	fade_tex.gradient = fade
	m_pmat.color_ramp = fade_tex
	mp.process_material = m_pmat
	var puff := QuadMesh.new()
	puff.size = Vector2(2.4, 1.1)
	puff.material = _make_wisp_material()
	mp.draw_pass_1 = puff
	return mp


static func _make_wisp_material() -> StandardMaterial3D:
	var radial := Gradient.new()
	radial.set_color(0, Color(1, 1, 1, 1))
	radial.set_color(1, Color(1, 1, 1, 0))
	radial.add_point(0.45, Color(1, 1, 1, 0.55))
	var tex := GradientTexture2D.new()
	tex.gradient = radial
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = tex
	mat.albedo_color = Color(0.86, 0.89, 0.92, 0.07)
	mat.proximity_fade_enabled = true
	mat.proximity_fade_distance = 1.5
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	mat.distance_fade_min_distance = 1.0
	mat.distance_fade_max_distance = 4.0
	mat.disable_receive_shadows = true
	return mat


func _compute_cloud_cover(w_id: StringName, w_int: float) -> float:
	match w_id:
		&"overcast":
			return lerpf(0.55, 0.88, w_int)
		&"fog":
			return lerpf(0.48, 0.82, w_int)
		&"rain":
			return lerpf(0.68, 0.94, w_int)
		&"storm":
			return lerpf(0.85, 1.0, w_int)
		&"wind":
			return lerpf(0.22, 0.45, w_int)
		_:
			return 0.14


func _compute_scene_kelvin(hour_24: float, w_id: StringName) -> int:
	if w_id == &"storm" or w_id == &"rain":
		return 6800
	if w_id == &"fog":
		return 6400
	if w_id == &"overcast":
		return 6200
	if hour_24 >= 5.2 and hour_24 <= 7.6:
		return 4500
	if hour_24 >= 17.5 and hour_24 <= 19.8:
		return 4300
	if hour_24 < 5.2 or hour_24 > 19.8:
		return 4100
	return 5500


func _default_wind_speed_for_weather(w_id: StringName, w_int: float) -> float:
	match w_id:
		&"wind":
			return lerpf(6.8, 12.6, w_int)
		&"storm":
			return lerpf(9.4, 15.8, w_int)
		&"rain":
			return lerpf(3.8, 6.8, w_int)
		&"fog":
			return lerpf(0.8, 1.9, w_int)
		&"overcast":
			return lerpf(2.6, 4.6, w_int)
		_:
			return 2.8


func _on_weather_changed(weather_id: StringName, intensity: float) -> void:
	_target_weather = weather_id
	_target_intensity = intensity


func _on_player_heading_changed(_yaw_deg: float, world_pos: Vector3) -> void:
	_observer_pos = world_pos
