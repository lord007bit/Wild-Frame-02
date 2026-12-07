class_name CameraCatalog
extends RefCounted
## Pure primitive registry of camera bodies, lenses, and standard exposure/WB
## stops (`res://data/photography/`, PLAN.md §5.1, §8.3, §21.1).
## Zero static Object/Resource caches so headless shutdown never leaks.

const LENS_100_400: StringName = &"harrier_100_400"
const LENS_600_F4: StringName = &"harrier_600_f4"
const LENS_24_105: StringName = &"harrier_24_105"

const BODY_HARRIER_M1: StringName = &"body_harrier_m1"
const BODY_HARRIER_R5_MK2: StringName = &"body_harrier_r5_mk2"

const BODY_SPECS: Dictionary = {
	&"body_harrier_m1": {
		"body_name": "Harrier M1",
		"burst_fps": 6.0,
		"burst_max_frames": 3,
		"card_capacity": 250,
	},
	&"body_harrier_r5_mk2": {
		"body_name": "Harrier R5 Mk II",
		"burst_fps": 12.0,
		"burst_max_frames": 5,
		"card_capacity": 380,
	},
}

const ALL_LENS_IDS: Array[StringName] = [
	LENS_100_400,
	LENS_600_F4,
	LENS_24_105,
]

const LENS_SPECS: Dictionary = {
	&"harrier_100_400": {
		"lens_name": "Harrier 100-400mm f/4.5-5.6 IS",
		"focal_min_mm": 100.0,
		"focal_max_mm": 400.0,
		"max_aperture_wide_f": 4.5,
		"max_aperture_tele_f": 5.6,
		"min_aperture_f": 22.0,
		"min_focus_distance_m": 1.2,
		"is_stops": 4.5,
	},
	&"harrier_600_f4": {
		"lens_name": "Harrier 600mm f/4L IS Prime",
		"focal_min_mm": 600.0,
		"focal_max_mm": 600.0,
		"max_aperture_wide_f": 4.0,
		"max_aperture_tele_f": 4.0,
		"min_aperture_f": 22.0,
		"min_focus_distance_m": 4.2,
		"is_stops": 5.0,
	},
	&"harrier_24_105": {
		"lens_name": "Harrier 24-105mm f/2.8L IS",
		"focal_min_mm": 24.0,
		"focal_max_mm": 105.0,
		"max_aperture_wide_f": 2.8,
		"max_aperture_tele_f": 2.8,
		"min_aperture_f": 22.0,
		"min_focus_distance_m": 0.45,
		"is_stops": 4.0,
	},
}

const SHUTTER_STOPS_SEC: Array[float] = [
	1.0 / 4000.0,
	1.0 / 2000.0,
	1.0 / 1000.0,
	1.0 / 500.0,
	1.0 / 250.0,
	1.0 / 125.0,
	1.0 / 60.0,
	1.0 / 30.0,
	1.0 / 15.0,
	1.0 / 8.0,
]

const SHUTTER_LABELS: Array[String] = [
	"1/4000 s",
	"1/2000 s",
	"1/1000 s",
	"1/500 s",
	"1/250 s",
	"1/125 s",
	"1/60 s",
	"1/30 s",
	"1/15 s",
	"1/8 s",
]

const APERTURE_STOPS_F: Array[float] = [
	2.8, 4.0, 4.5, 5.6, 8.0, 11.0, 16.0, 22.0,
]

const ISO_STOPS: Array[int] = [
	100, 200, 400, 800, 1600, 3200, 6400, 12800,
]

const WB_PRESETS: Dictionary = {
	&"auto": 0,
	&"daylight": 5500,
	&"cloudy": 6500,
	&"shade": 7500,
	&"golden": 4600,
	&"tungsten": 3200,
}

const WB_ORDER: Array[StringName] = [
	&"auto", &"daylight", &"cloudy", &"shade", &"golden", &"tungsten",
]


static func create_camera_spec(lens_id: StringName = LENS_100_400) -> CameraSpec:
	var key: StringName = lens_id if LENS_SPECS.has(lens_id) else LENS_100_400
	var d: Dictionary = LENS_SPECS[key]
	var spec := CameraSpec.new()
	spec.lens_id = key
	spec.lens_name = str(d["lens_name"])
	spec.focal_min_mm = float(d["focal_min_mm"])
	spec.focal_max_mm = float(d["focal_max_mm"])
	spec.max_aperture_wide_f = float(d["max_aperture_wide_f"])
	spec.max_aperture_tele_f = float(d["max_aperture_tele_f"])
	spec.min_aperture_f = float(d["min_aperture_f"])
	spec.min_focus_distance_m = float(d["min_focus_distance_m"])
	spec.is_stops = float(d["is_stops"])
	return spec


static func format_shutter_label(shutter_s: float) -> String:
	if shutter_s <= 0.0:
		return "1/1000 s"
	if shutter_s >= 1.0:
		return "%.1f s" % shutter_s
	var denom: int = maxi(1, int(roundf(1.0 / shutter_s)))
	return "1/%d s" % denom
