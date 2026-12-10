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
	evaluate_immediate(0.0)


func cycle_next_weather() -> StringName:
	var cur: StringName = GameClock.weather_id if GameClock != null else &"clear"
	var idx: int = (WEATHER_ORDER.find(cur) + 1) % WEATHER_ORDER.size()
	var next_w: StringName = WEATHER_ORDER[idx]
	var next_int: float = 0.0 if next_w == &"clear" else 0.72
	transition_weather(next_w, next_int, true)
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

	rain_intensity = 0.0
	if w_id == &"rain":
		rain_intensity = clampf(0.25 + w_int * 0.65, 0.0, 1.0)
	elif w_id == &"storm":
		rain_intensity = clampf(0.60 + w_int * 0.40, 0.0, 1.0)

	var wind_dir: Vector2 = GameClock.wind_direction_xz if GameClock != null else Vector2(0.9487, 0.3162)
	RenderingServer.global_shader_parameter_set(&"wf_wind_dir", wind_dir)
	RenderingServer.global_shader_parameter_set(&"wf_wind_speed", effective_wind_mps)
	RenderingServer.global_shader_parameter_set(&"wf_wind_gust", gust_factor)
	RenderingServer.global_shader_parameter_set(&"wf_rain_wetness", rain_intensity)


func _update_ephemeris_lights(hour_24: float, w_id: StringName, w_int: float) -> void:
	var sun_alt: float = sin(((hour_24 - 6.0) / 12.0) * PI)
	var azimuth_deg: float = lerpf(-82.0, 98.0, fposmod(hour_24 - 5.0, 24.0) / 16.0)
	cloud_cover = _compute_cloud_cover(w_id, w_int)
	var cloud_trans: float = lerpf(1.0, 0.26, cloud_cover)

	if sun_light != null:
		var pitch_deg: float = -clampf(rad_to_deg(asin(clampf(sun_alt, -0.98, 0.98))), -78.0, 78.0)
		sun_light.rotation_degrees = Vector3(pitch_deg if sun_alt >= -0.05 else -14.0, azimuth_deg, 0.0)
		var daylight_t: float = smoothstep(-0.06, 0.28, sun_alt)
		var warm_c := Color(1.00, 0.67, 0.41)
		var noon_c := Color(1.00, 0.97, 0.91)
		var overcast_c := Color(0.82, 0.87, 0.93)
		sun_light.light_color = warm_c.lerp(noon_c, smoothstep(0.05, 0.55, sun_alt)).lerp(overcast_c, cloud_cover * 0.72)
		sun_light.light_energy = (daylight_t * 1.35 * cloud_trans) + lightning_flash_energy * 1.8

	if moon_light != null:
		var night_t: float = smoothstep(0.05, -0.22, sun_alt)
		moon_light.light_energy = night_t * lerpf(0.20, 0.07, cloud_cover)


func _update_sky_fog_and_lut(
	hour_24: float,
	phase_id: StringName,
	w_id: StringName,
	w_int: float
) -> void:
	active_hdri_key = select_hdri_key(phase_id, w_id)
	scene_kelvin = _compute_scene_kelvin(hour_24, w_id)
	if world_env == null or world_env.environment == null:
		return
	var env: Environment = world_env.environment

	var sun_alt: float = sin(((hour_24 - 6.0) / 12.0) * PI)
	var sky_cols: Dictionary = _sample_sky_palette(sun_alt, phase_id, cloud_cover)
	_apply_sky_material(env, sky_cols, sun_alt)

	var dawn_mist_boost: float = 0.35 if (hour_24 >= 5.0 and hour_24 <= 8.2) else 0.0
	mist_intensity = clampf(
		(lerpf(0.25, 0.95, w_int) if w_id == &"fog" else dawn_mist_boost) + rain_intensity * 0.28,
		0.0,
		1.0
	)
	var base_fog: float = 0.00038
	if w_id == &"fog":
		base_fog = lerpf(0.0022, 0.0085, w_int)
	elif w_id == &"storm":
		base_fog = lerpf(0.0018, 0.0046, w_int)
	elif w_id == &"rain":
		base_fog = lerpf(0.0011, 0.0028, w_int)
	elif w_id == &"overcast":
		base_fog = lerpf(0.00065, 0.0014, w_int)
	elif dawn_mist_boost > 0.0:
		base_fog = 0.00105

	env.fog_enabled = true
	env.fog_light_color = sky_cols["horizon"] as Color
	env.fog_density = base_fog
	env.fog_aerial_perspective = lerpf(0.68, 0.32, clampf(mist_intensity, 0.0, 1.0))
	env.fog_height = ReserveLayout.WATER_LEVEL_Y + 7.5
	env.fog_height_density = mist_intensity * 0.14
	env.volumetric_fog_enabled = (not AppConfig.headless_mode) and AppConfig.volumetric_fog_enabled and (mist_intensity > 0.18 or rain_intensity > 0.2)
	env.volumetric_fog_density = clampf(base_fog * 6.5, 0.002, 0.045)
	env.tonemap_exposure = (lerpf(0.86, 1.06, smoothstep(-0.25, 0.35, sun_alt)) + lightning_flash_energy * 0.35) * AppConfig.brightness

	var lut_pair: Array = _select_lut_blend(hour_24, w_id, mist_intensity)
	var lut_tex: ImageTexture3D = lut_library.update_blended_lut_3d(
		lut_pair[0] as StringName, lut_pair[1] as StringName, float(lut_pair[2])
	)
	env.adjustment_enabled = (lut_tex != null) and AppConfig.color_grading_enabled
	env.adjustment_color_correction = lut_tex


func _apply_sky_material(env: Environment, sky_cols: Dictionary, sun_alt: float) -> void:
	if _procedural_sky_mat != null:
		_procedural_sky_mat.sky_top_color = sky_cols["top"] as Color
		_procedural_sky_mat.sky_horizon_color = sky_cols["horizon"] as Color
		_procedural_sky_mat.ground_horizon_color = (sky_cols["horizon"] as Color).darkened(0.34)
		_procedural_sky_mat.ground_bottom_color = Color(0.10, 0.13, 0.12)
		_procedural_sky_mat.sky_energy_multiplier = float(sky_cols["energy"]) + lightning_flash_energy * 0.8

	if not AppConfig.headless_mode and enable_hdri_panoramas and env.sky != null:
		var hdr_path: String = str(HDRI_PATHS.get(active_hdri_key, ""))
		if hdri_file_exists(hdr_path):
			if not _cached_hdris.has(active_hdri_key):
				_cached_hdris[active_hdri_key] = _load_hdri_texture(hdr_path)
			var pano_tex: Texture2D = _cached_hdris.get(active_hdri_key) as Texture2D
			if pano_tex != null:
				if _panorama_sky_mat == null:
					_panorama_sky_mat = PanoramaSkyMaterial.new()
				_panorama_sky_mat.panorama = pano_tex
				_panorama_sky_mat.energy_multiplier = clampf(lerpf(0.28, 1.05, smoothstep(-0.25, 0.35, sun_alt)) * lerpf(1.0, 0.62, cloud_cover), 0.18, 1.25)
				env.sky.sky_material = _panorama_sky_mat


func _load_hdri_texture(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		return load(res_path) as Texture2D
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img := Image.new()
		if img.load(abs_path) == OK:
			return ImageTexture.create_from_image(img)
	return null


func _sample_sky_palette(sun_alt: float, phase_id: StringName, clouds: float) -> Dictionary:
	var top := Color(0.19, 0.37, 0.62)
	var hor := Color(0.64, 0.75, 0.83)
	var energy: float = 1.0
	if phase_id == &"night":
		top = Color(0.03, 0.05, 0.11)
		hor = Color(0.08, 0.12, 0.20)
		energy = 0.28
	elif phase_id == &"dawn":
		top = Color(0.18, 0.28, 0.48)
		hor = Color(0.86, 0.62, 0.46)
		energy = 0.78
	elif phase_id == &"dusk":
		top = Color(0.16, 0.22, 0.42)
		hor = Color(0.90, 0.52, 0.34)
		energy = 0.74
	var grey_top := Color(0.36, 0.40, 0.44)
	var grey_hor := Color(0.54, 0.58, 0.61)
	var night_dim: float = smoothstep(-0.28, 0.12, sun_alt)
	return {
		"top": top.lerp(grey_top * maxf(night_dim, 0.22), clouds * 0.78),
		"horizon": hor.lerp(grey_hor * maxf(night_dim, 0.25), clouds * 0.82),
		"energy": energy * lerpf(1.0, 0.68, clouds),
	}


func _select_lut_blend(hour_24: float, w_id: StringName, mist_amt: float) -> Array:
	if w_id == &"fog" or (hour_24 >= 5.0 and hour_24 < 7.8 and mist_amt >= 0.25):
		var mist_w: float = clampf(mist_amt, 0.35, 1.0)
		return [ColorGradingLutLibrary.LUT_NEUTRAL_DAYLIGHT, ColorGradingLutLibrary.LUT_MORNING_MIST, mist_w]
	if hour_24 >= 5.0 and hour_24 < 8.4:
		var t_dawn: float = 1.0 - clampf((hour_24 - 6.6) / 1.8, 0.0, 1.0)
		return [ColorGradingLutLibrary.LUT_NEUTRAL_DAYLIGHT, ColorGradingLutLibrary.LUT_GOLDEN_HOUR, t_dawn * 0.75]
	if hour_24 >= 17.0 and hour_24 < 20.6:
		var peak: float = 1.0 - clampf(absf(hour_24 - 18.8) / 1.8, 0.0, 1.0)
		return [ColorGradingLutLibrary.LUT_NEUTRAL_DAYLIGHT, ColorGradingLutLibrary.LUT_GOLDEN_HOUR, clampf(peak * 0.92, 0.2, 0.95)]
	if hour_24 >= 20.6 or hour_24 < 5.0:
		return [ColorGradingLutLibrary.LUT_COOL_TWILIGHT, ColorGradingLutLibrary.LUT_COOL_TWILIGHT, 0.0]
	if w_id == &"storm" or w_id == &"rain":
		return [ColorGradingLutLibrary.LUT_NEUTRAL_DAYLIGHT, ColorGradingLutLibrary.LUT_COOL_TWILIGHT, 0.38]
	return [ColorGradingLutLibrary.LUT_NEUTRAL_DAYLIGHT, ColorGradingLutLibrary.LUT_NEUTRAL_DAYLIGHT, 0.0]


func _update_weather_particles(w_id: StringName, _w_int: float) -> void:
	if rain_particles != null:
		rain_particles.global_position = _observer_pos + Vector3(0.0, 14.0, 0.0)
		var should_rain: bool = (rain_intensity > 0.05) and (not AppConfig.headless_mode)
		rain_particles.emitting = should_rain
		rain_particles.amount_ratio = clampf(rain_intensity, 0.15, 1.0)
		var pmat: ParticleProcessMaterial = rain_particles.process_material as ParticleProcessMaterial
		if pmat != null and GameClock != null:
			var wd: Vector2 = GameClock.wind_direction_xz * effective_wind_mps
			pmat.direction = Vector3(wd.x * 0.08, -1.0, wd.y * 0.08).normalized()

	if mist_particles != null:
		mist_particles.global_position = _observer_pos + Vector3(0.0, 1.6, 0.0)
		var should_mist: bool = (mist_intensity > 0.22 or w_id == &"fog") and (not AppConfig.headless_mode)
		mist_particles.emitting = should_mist
		mist_particles.amount_ratio = clampf(mist_intensity, 0.20, 1.0)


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
		mist_particles = GPUParticles3D.new()
		mist_particles.name = "MistParticles"
		mist_particles.amount = 96
		mist_particles.lifetime = 5.5
		mist_particles.visibility_aabb = AABB(Vector3(-32.0, -6.0, -32.0), Vector3(64.0, 18.0, 64.0))
		mist_particles.emitting = false
		var m_pmat := ParticleProcessMaterial.new()
		m_pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		m_pmat.emission_box_extents = Vector3(24.0, 2.8, 24.0)
		m_pmat.direction = Vector3(1.0, 0.05, 0.25).normalized()
		m_pmat.spread = 28.0
		m_pmat.initial_velocity_min = 0.4
		m_pmat.initial_velocity_max = 1.3
		m_pmat.gravity = Vector3.ZERO
		mist_particles.process_material = m_pmat
		var puff := QuadMesh.new()
		puff.size = Vector2(3.6, 2.2)
		var puff_mat := StandardMaterial3D.new()
		puff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		puff_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		puff_mat.albedo_color = Color(0.82, 0.87, 0.90, 0.08)
		puff.material = puff_mat
		mist_particles.draw_pass_1 = puff
		add_child(mist_particles)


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
