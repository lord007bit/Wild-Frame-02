class_name CameraSpec
extends Resource
## Data-driven optical camera body + interchangeable lens specification
## (`res://data/photography/`, PLAN.md §5.1, §21.1).

@export var body_id: StringName = &"harrier_m1"
@export var body_name: String = "Harrier M1"
@export var sensor_width_mm: float = 36.0
@export var sensor_height_mm: float = 24.0
@export var base_iso: int = 100
@export var max_iso: int = 12800
@export var burst_fps: float = 6.0
@export var burst_max_frames: int = 3

@export var lens_id: StringName = &"harrier_100_400"
@export var lens_name: String = "Harrier 100-400mm f/4.5-5.6 IS"
@export var focal_min_mm: float = 100.0
@export var focal_max_mm: float = 400.0
@export var max_aperture_wide_f: float = 4.5
@export var max_aperture_tele_f: float = 5.6
@export var min_aperture_f: float = 22.0
@export var min_focus_distance_m: float = 1.2
@export var is_stops: float = 4.5
@export var focus_breathing_factor: float = 0.035


func clamp_focal_mm(requested_mm: float) -> float:
	return clampf(requested_mm, focal_min_mm, focal_max_mm)


func max_aperture_at_focal(focal_mm: float) -> float:
	if is_equal_approx(focal_max_mm, focal_min_mm):
		return max_aperture_wide_f
	var t: float = clampf((focal_mm - focal_min_mm) / maxf(focal_max_mm - focal_min_mm, 0.001), 0.0, 1.0)
	return lerpf(max_aperture_wide_f, max_aperture_tele_f, t)


func clamp_aperture_f(requested_f: float, focal_mm: float) -> float:
	return clampf(requested_f, max_aperture_at_focal(focal_mm), min_aperture_f)


func vertical_fov_deg(focal_mm: float, focus_dist_m: float = 25.0) -> float:
	# Includes subtle real-world focus breathing at close focus distances (PLAN.md §5.2)
	var f_clamped: float = maxf(clamp_focal_mm(focal_mm), 1.0)
	var close_ratio: float = clampf(min_focus_distance_m / maxf(focus_dist_m, min_focus_distance_m), 0.0, 1.0)
	var eff_f: float = f_clamped * (1.0 + focus_breathing_factor * close_ratio)
	return rad_to_deg(2.0 * atan(sensor_height_mm / (2.0 * eff_f)))


func horizontal_fov_deg(focal_mm: float, focus_dist_m: float = 25.0) -> float:
	var f_clamped: float = maxf(clamp_focal_mm(focal_mm), 1.0)
	var close_ratio: float = clampf(min_focus_distance_m / maxf(focus_dist_m, min_focus_distance_m), 0.0, 1.0)
	var eff_f: float = f_clamped * (1.0 + focus_breathing_factor * close_ratio)
	return rad_to_deg(2.0 * atan(sensor_width_mm / (2.0 * eff_f)))
