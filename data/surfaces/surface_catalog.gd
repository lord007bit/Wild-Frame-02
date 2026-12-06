class_name SurfaceCatalog
extends RefCounted
## Canonical registry of the 7 WILD FRAME ground surface profiles (PLAN.md §3.1, §3.2).
## Stores pure primitive dictionaries statically so zero `Object`/`Resource` instances
## outlive `SceneTree` shutdown in `ObjectDB`.

const SURFACE_GRASS: StringName = &"grass"
const SURFACE_LEAVES: StringName = &"leaves"
const SURFACE_GRAVEL: StringName = &"gravel"
const SURFACE_ROCK: StringName = &"rock"
const SURFACE_MUD: StringName = &"mud"
const SURFACE_WATER_SHALLOW: StringName = &"water_shallow"
const SURFACE_WOOD: StringName = &"wood"

const SURFACE_SPECS: Dictionary = {
	&"grass": {
		"label": "Meadow grass",
		"walk": 0.85,
		"stealth": 0.72,
		"sprint": 1.12,
		"speed": 1.00,
		"decal": true,
		"tint": Color(0.11, 0.14, 0.09, 0.30),
	},
	&"leaves": {
		"label": "Dry leaf litter",
		"walk": 1.24,
		"stealth": 0.88,
		"sprint": 1.38,
		"speed": 0.98,
		"decal": true,
		"tint": Color(0.18, 0.13, 0.08, 0.34),
	},
	&"gravel": {
		"label": "Gravel trail",
		"walk": 1.18,
		"stealth": 0.84,
		"sprint": 1.28,
		"speed": 1.02,
		"decal": false,
		"tint": Color(0.16, 0.16, 0.15, 0.25),
	},
	&"rock": {
		"label": "Solid rock",
		"walk": 0.94,
		"stealth": 0.75,
		"sprint": 1.02,
		"speed": 1.00,
		"decal": false,
		"tint": Color(0.12, 0.12, 0.12, 0.18),
	},
	&"mud": {
		"label": "Wet mud",
		"walk": 1.06,
		"stealth": 0.82,
		"sprint": 1.22,
		"speed": 0.86,
		"decal": true,
		"tint": Color(0.08, 0.06, 0.04, 0.48),
	},
	# PLAN.md §3.1: crouch-walking through a stream is quiet; sprinting splashes loudly!
	&"water_shallow": {
		"label": "Shallow stream",
		"walk": 1.10,
		"stealth": 0.62,
		"sprint": 1.42,
		"speed": 0.80,
		"decal": true,
		"tint": Color(0.18, 0.26, 0.30, 0.38),
	},
	&"wood": {
		"label": "Timber planks",
		"walk": 1.12,
		"stealth": 0.80,
		"sprint": 1.25,
		"speed": 1.00,
		"decal": false,
		"tint": Color(0.14, 0.10, 0.07, 0.22),
	},
}


static func get_profile(surface_id: StringName) -> SurfaceAcousticProfile:
	var key: StringName = surface_id if SURFACE_SPECS.has(surface_id) else SURFACE_GRASS
	var spec: Dictionary = SURFACE_SPECS[key] as Dictionary
	var p: SurfaceAcousticProfile = SurfaceAcousticProfile.new()
	p.surface_id = key
	p.display_name = str(spec["label"])
	p.walk_noise_multiplier = float(spec["walk"])
	p.stealth_noise_multiplier = float(spec["stealth"])
	p.sprint_noise_multiplier = float(spec["sprint"])
	p.speed_multiplier = float(spec["speed"])
	p.leaves_footprint_decal = bool(spec["decal"])
	p.decal_tint = spec["tint"] as Color
	return p


static func get_all_surface_ids() -> Array[StringName]:
	return [
		SURFACE_GRASS,
		SURFACE_LEAVES,
		SURFACE_GRAVEL,
		SURFACE_ROCK,
		SURFACE_MUD,
		SURFACE_WATER_SHALLOW,
		SURFACE_WOOD,
	]
