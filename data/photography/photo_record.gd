class_name PhotoRecord
extends Resource
## Captured photograph resource combining the post-processed `Image`, EXIF
## optical metadata, framed `PhotoSubjectInfo`, `0–100` evaluation breakdown,
## medal tier, star rating, and teaching tips (`res://data/photography/`, PLAN.md §5.3, §5.4).

@export var photo_id: StringName = &""
@export var timestamp_iso: String = ""
@export var game_hour_24: float = 6.5
@export var day_phase: StringName = &"dawn"
@export var weather_id: StringName = &"clear"
@export var world_position: Vector3 = Vector3.ZERO
@export var biome_id: StringName = &"mixed_woodland"

# EXIF optical settings
@export var body_name: String = "Harrier M1"
@export var lens_id: StringName = &"harrier_100_400"
@export var lens_name: String = "Harrier 100-400mm f/4.5-5.6 IS"
@export var focal_mm: float = 200.0
@export var aperture_f: float = 5.6
@export var shutter_s: float = 0.001
@export var shutter_label: String = "1/1000 s"
@export var iso: int = 400
@export var ev_comp: float = 0.0
@export var wb_preset: StringName = &"daylight"
@export var wb_kelvin: int = 5500
@export var af_mode: StringName = &"af_s"
@export var focus_dist_m: float = 25.0
@export var metering_mode: StringName = &"matrix"
@export var is_enabled: bool = true
@export var tripod_used: bool = false
@export var breath_held: bool = false
@export var burst_index: int = 0

# Disk & in-memory imagery
@export var image_path: String = ""
@export var thumb_path: String = ""
var captured_image: Image
## Full-resolution GPU photo (#15). Written to `image_path` as JPEG, then released.
var full_image: Image
var thumbnail_image: Image

# Subject & optical diagnostics
@export var subject: PhotoSubjectInfo
@export var coc_mm: float = 0.0
@export var motion_blur_px: float = 0.0
@export var shake_blur_px: float = 0.0
@export var exposure_gain_ratio: float = 1.0
@export var mean_luminance: float = 0.5
@export var clip_ratio: float = 0.0
@export var subject_edge_sharpness: float = 0.0
@export var bg_edge_sharpness: float = 0.0
@export var sky_noise_stddev: float = 0.0

# 0-100 Evaluation & teaching output
@export var total_score: float = 0.0
@export var star_rating: int = 1
@export var badge_tier: StringName = &"none" # none, bronze, silver, gold, diamond
@export var sharpness_score: float = 0.0      # / 25
@export var focus_score: float = 0.0          # / 20
@export var exposure_score: float = 0.0       # / 15
@export var composition_score: float = 0.0    # / 20
@export var subject_score: float = 0.0        # / 20
@export var disturbance_penalty: float = 0.0  # subtracted penalty
@export var tips: PackedStringArray = PackedStringArray()
@export var is_favorite: bool = false


func to_metadata_dict() -> Dictionary:
	return {
		"photo_id": String(photo_id),
		"timestamp_iso": timestamp_iso,
		"game_hour_24": snappedf(game_hour_24, 0.01),
		"day_phase": String(day_phase),
		"weather_id": String(weather_id),
		"world_position": [world_position.x, world_position.y, world_position.z],
		"biome_id": String(biome_id),
		"body_name": body_name,
		"lens_id": String(lens_id),
		"lens_name": lens_name,
		"focal_mm": snappedf(focal_mm, 0.1),
		"aperture_f": snappedf(aperture_f, 0.1),
		"shutter_s": shutter_s,
		"shutter_label": shutter_label,
		"iso": iso,
		"ev_comp": snappedf(ev_comp, 0.1),
		"wb_preset": String(wb_preset),
		"wb_kelvin": wb_kelvin,
		"af_mode": String(af_mode),
		"focus_dist_m": snappedf(focus_dist_m, 0.05),
		"metering_mode": String(metering_mode),
		"is_enabled": is_enabled,
		"tripod_used": tripod_used,
		"breath_held": breath_held,
		"burst_index": burst_index,
		"image_path": image_path,
		"thumb_path": thumb_path,
		"subject": subject.to_dict() if subject != null else {},
		"total_score": snappedf(total_score, 0.1),
		"star_rating": star_rating,
		"badge_tier": String(badge_tier),
		"sharpness_score": snappedf(sharpness_score, 0.1),
		"focus_score": snappedf(focus_score, 0.1),
		"exposure_score": snappedf(exposure_score, 0.1),
		"composition_score": snappedf(composition_score, 0.1),
		"subject_score": snappedf(subject_score, 0.1),
		"disturbance_penalty": snappedf(disturbance_penalty, 0.1),
		"mean_luminance": snappedf(mean_luminance, 0.001),
		"clip_ratio": snappedf(clip_ratio, 0.001),
		"subject_edge_sharpness": snappedf(subject_edge_sharpness, 0.001),
		"bg_edge_sharpness": snappedf(bg_edge_sharpness, 0.001),
		"sky_noise_stddev": snappedf(sky_noise_stddev, 0.0001),
		"tips": Array(tips),
		"is_favorite": is_favorite,
	}


static func from_metadata_dict(d: Dictionary) -> PhotoRecord:
	var rec := PhotoRecord.new()
	rec.photo_id = StringName(str(d.get("photo_id", "")))
	rec.timestamp_iso = str(d.get("timestamp_iso", ""))
	rec.game_hour_24 = float(d.get("game_hour_24", 6.5))
	rec.day_phase = StringName(str(d.get("day_phase", "dawn")))
	rec.weather_id = StringName(str(d.get("weather_id", "clear")))
	var wp: Array = d.get("world_position", [0.0, 0.0, 0.0]) as Array
	if wp.size() == 3:
		rec.world_position = Vector3(float(wp[0]), float(wp[1]), float(wp[2]))
	rec.biome_id = StringName(str(d.get("biome_id", "mixed_woodland")))
	rec.body_name = str(d.get("body_name", "Harrier M1"))
	rec.lens_id = StringName(str(d.get("lens_id", "harrier_100_400")))
	rec.lens_name = str(d.get("lens_name", "Harrier 100-400mm f/4.5-5.6 IS"))
	rec.focal_mm = float(d.get("focal_mm", 200.0))
	rec.aperture_f = float(d.get("aperture_f", 5.6))
	rec.shutter_s = float(d.get("shutter_s", 0.001))
	rec.shutter_label = str(d.get("shutter_label", "1/1000 s"))
	rec.iso = int(d.get("iso", 400))
	rec.ev_comp = float(d.get("ev_comp", 0.0))
	rec.wb_preset = StringName(str(d.get("wb_preset", "daylight")))
	rec.wb_kelvin = int(d.get("wb_kelvin", 5500))
	rec.af_mode = StringName(str(d.get("af_mode", "af_s")))
	rec.focus_dist_m = float(d.get("focus_dist_m", 25.0))
	rec.metering_mode = StringName(str(d.get("metering_mode", "matrix")))
	rec.is_enabled = bool(d.get("is_enabled", true))
	rec.tripod_used = bool(d.get("tripod_used", false))
	rec.breath_held = bool(d.get("breath_held", false))
	rec.burst_index = int(d.get("burst_index", 0))
	rec.image_path = str(d.get("image_path", ""))
	rec.thumb_path = str(d.get("thumb_path", ""))
	rec.subject = PhotoSubjectInfo.from_dict(d.get("subject", {}) as Dictionary)
	rec.total_score = float(d.get("total_score", 0.0))
	rec.star_rating = int(d.get("star_rating", 1))
	rec.badge_tier = StringName(str(d.get("badge_tier", "none")))
	rec.sharpness_score = float(d.get("sharpness_score", 0.0))
	rec.focus_score = float(d.get("focus_score", 0.0))
	rec.exposure_score = float(d.get("exposure_score", 0.0))
	rec.composition_score = float(d.get("composition_score", 0.0))
	rec.subject_score = float(d.get("subject_score", 0.0))
	rec.disturbance_penalty = float(d.get("disturbance_penalty", 0.0))
	rec.mean_luminance = float(d.get("mean_luminance", 0.5))
	rec.clip_ratio = float(d.get("clip_ratio", 0.0))
	rec.subject_edge_sharpness = float(d.get("subject_edge_sharpness", 0.0))
	rec.bg_edge_sharpness = float(d.get("bg_edge_sharpness", 0.0))
	rec.sky_noise_stddev = float(d.get("sky_noise_stddev", 0.0))
	var tips_arr: Array = d.get("tips", []) as Array
	var packed_tips := PackedStringArray()
	for t_v: Variant in tips_arr:
		packed_tips.append(str(t_v))
	rec.tips = packed_tips
	rec.is_favorite = bool(d.get("is_favorite", false))
	return rec
