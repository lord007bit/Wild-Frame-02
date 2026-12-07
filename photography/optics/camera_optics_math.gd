class_name CameraOpticsMath
extends RefCounted
## Pure physical optics & photometry math for WILD FRAME's simulated camera
## (`res://photography/optics/`, PLAN.md §5.2, §21.1).

const SENSOR_WIDTH_MM: float = 36.0
const SENSOR_HEIGHT_MM: float = 24.0


static func kelvin_to_rgb(kelvin: float) -> Vector3:
	# Tanner-Helland blackbody approximation (1000K..40000K -> normalized 0..1 RGB)
	var temp: float = clampf(kelvin, 1000.0, 40000.0) / 100.0
	var r: float = 1.0
	var g: float = 1.0
	var b: float = 1.0

	if temp <= 66.0:
		r = 1.0
		g = clampf((99.4708025861 * log(maxf(temp, 1.0)) - 161.1195681661) / 255.0, 0.05, 1.0)
		if temp <= 19.0:
			b = 0.05
		else:
			b = clampf((138.5177312231 * log(maxf(temp - 10.0, 1.0)) - 305.0447927307) / 255.0, 0.05, 1.0)
	else:
		r = clampf((329.698727446 * pow(temp - 60.0, -0.1332047592)) / 255.0, 0.05, 1.0)
		g = clampf((288.1221695283 * pow(temp - 60.0, -0.0755148492)) / 255.0, 0.05, 1.0)
		b = 1.0
	return Vector3(r, g, b)


static func estimate_scene_kelvin(hour_24: float, weather_id: StringName) -> int:
	if weather_id == &"storm" or weather_id == &"rain":
		return 6800
	if weather_id == &"fog":
		return 6400
	if weather_id == &"overcast":
		return 6200
	if hour_24 >= 5.2 and hour_24 <= 7.6:
		return 4500
	if hour_24 >= 17.5 and hour_24 <= 19.8:
		return 4300
	if hour_24 < 5.2 or hour_24 > 19.8:
		return 4100
	return 5500


static func compute_wb_rgb_gains(camera_wb_kelvin: int, scene_kelvin: int) -> Vector3:
	# Auto WB (0) matches scene illuminant for neutral color balance
	if camera_wb_kelvin <= 0 or camera_wb_kelvin == scene_kelvin:
		return Vector3.ONE
	# Higher camera WB Kelvin = camera assumes cooler scene light -> warms the photo (+R, -B)
	var scene_rgb: Vector3 = kelvin_to_rgb(float(scene_kelvin))
	var cam_rgb: Vector3 = kelvin_to_rgb(float(camera_wb_kelvin))
	var raw := Vector3(
		cam_rgb.x / maxf(scene_rgb.x, 0.05),
		cam_rgb.y / maxf(scene_rgb.y, 0.05),
		cam_rgb.z / maxf(scene_rgb.z, 0.05)
	)
	#Wait: verify sign! At 7500K, kelvin_to_rgb has smaller R (0.85) and B=1.0; at 3200K, R=1.0 and B=0.45.
	#Wait: if camera is set to Shade (7500K), photo should look WARMER (+R, -B) than at Tungsten (3200K)!
	# Since cam_rgb(7500K) has R=0.85, B=1.0, dividing scene_rgb / cam_rgb gives R = 1.0/0.85 = 1.18 (>1!), B = 0.9/1.0 = 0.90 (<1!) -> WARMER!
	var corrected := Vector3(
		scene_rgb.x / maxf(cam_rgb.x, 0.05),
		scene_rgb.y / maxf(cam_rgb.y, 0.05),
		scene_rgb.z / maxf(cam_rgb.z, 0.05)
	)
	return corrected / maxf(corrected.y, 0.05)


static func compute_scene_ev100(
	hour_24: float,
	weather_id: StringName,
	weather_intensity: float
) -> float:
	# Daylight sunny ~ 12.8 EV100 (f/5.6, 1/1000s, ISO 400 -> 12.93 EV100 = well exposed)
	var sun_alt: float = sin(((hour_24 - 6.0) / 12.0) * PI)
	var base_ev: float = 12.8
	if sun_alt < -0.15:
		base_ev = 5.0
	elif sun_alt < 0.08:
		base_ev = lerpf(6.8, 10.6, (sun_alt + 0.15) / 0.23)
	else:
		base_ev = lerpf(10.6, 12.9, clampf(sun_alt, 0.0, 1.0))

	var t: float = clampf(weather_intensity, 0.0, 1.0)
	match weather_id:
		&"overcast":
			base_ev -= lerpf(0.35, 1.05, t)
		&"rain":
			base_ev -= lerpf(0.5, 1.8, t)
		&"storm":
			base_ev -= lerpf(1.2, 2.8, t)
		&"fog":
			base_ev -= lerpf(0.3, 1.1, t)
		&"wind":
			base_ev -= lerpf(0.05, 0.25, t)
	return base_ev


static func compute_exposure_gain_ratio(
	shutter_s: float,
	aperture_f: float,
	iso: int,
	ev_comp: float,
	scene_ev100: float
) -> float:
	var safe_f: float = maxf(aperture_f, 1.0)
	var safe_t: float = maxf(shutter_s, 0.00005)
	var safe_iso: float = maxf(float(iso), 50.0)
	var ev_camera: float = (log((safe_f * safe_f) / safe_t) / log(2.0)) - (log(safe_iso / 100.0) / log(2.0))
	var delta_stops: float = (ev_camera - scene_ev100) - ev_comp
	# Note: higher ev_camera means LESS light admitted (faster shutter / smaller aperture), so gain = 2^(scene_ev100 - ev_camera + ev_comp)
	delta_stops = (scene_ev100 - ev_camera) + ev_comp
	return pow(2.0, clampf(delta_stops, -8.0, 8.0))


static func compute_coc_mm(
	focal_mm: float,
	aperture_f: float,
	focus_dist_m: float,
	depth_m: float
) -> float:
	# Exact thin-lens Circle of Confusion in mm (PLAN.md §21.1)
	var sf_mm: float = maxf(focus_dist_m, 0.3) * 1000.0
	var sz_mm: float = maxf(depth_m, 0.3) * 1000.0
	var f_mm: float = maxf(focal_mm, 10.0)
	var denom: float = maxf(aperture_f, 1.2) * sf_mm * maxf(sz_mm - f_mm, 25.0)
	return (f_mm * f_mm * absf(sf_mm - sz_mm)) / maxf(denom, 1.0)


static func coc_to_blur_px(coc_mm: float, image_width_px: int) -> float:
	# Sensor CoC fraction mapped to image pixel blur radius (capped at 12 px)
	var px: float = (coc_mm / SENSOR_WIDTH_MM) * float(image_width_px)
	return clampf(px, 0.0, 12.0)


static func compute_subject_motion_blur_px(
	focal_mm: float,
	shutter_s: float,
	subject_speed_mps: float,
	subject_dist_m: float,
	image_width_px: int
) -> float:
	# Pinhole sensor projection smear during shutter interval t (PLAN.md §21.1)
	if subject_speed_mps <= 0.02 or subject_dist_m <= 0.2:
		return 0.0
	var raw_px: float = (focal_mm / SENSOR_WIDTH_MM) * (subject_speed_mps / subject_dist_m) * shutter_s * float(image_width_px)
	return clampf(raw_px, 0.0, 14.0)


static func compute_handheld_shake_blur_px(
	focal_mm: float,
	shutter_s: float,
	is_enabled: bool,
	is_stops: float,
	tripod_used: bool,
	breath_held: bool
) -> float:
	if tripod_used:
		return 0.0
	var eff_stops: float = (is_stops if is_enabled else 0.0) + (1.5 if breath_held else 0.0)
	var safe_shutter_s: float = (1.0 / maxf(focal_mm, 24.0)) * pow(2.0, eff_stops)
	if shutter_s <= safe_shutter_s:
		return 0.0
	return clampf((shutter_s / safe_shutter_s - 1.0) * 1.85, 0.0, 10.0)


static func compute_iso_noise_sigma(iso: int, base_iso: int = 100) -> float:
	var ratio: float = maxf(float(iso) / float(maxi(base_iso, 50)), 1.0)
	# Sub-linear shot + read noise scaling: ISO 100 ~ 0.0025, ISO 400 ~ 0.009, ISO 6400 ~ 0.055, ISO 12800 ~ 0.095
	return clampf(0.0025 * pow(ratio, 0.78), 0.001, 0.14)
