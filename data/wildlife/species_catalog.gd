class_name SpeciesCatalog
extends RefCounted
## Pure primitive registry + Resource builder for Stage 3's 4 flagship species
## (`roe_deer`, `red_fox`, `european_hare`, `grey_heron` — PLAN.md §8.3, §22, §23).
## Keeps zero static Object/Resource references so headless shutdown never leaks.

const SPECIES_ROE_DEER: StringName = &"roe_deer"
const SPECIES_RED_FOX: StringName = &"red_fox"
const SPECIES_EUROPEAN_HARE: StringName = &"european_hare"
const SPECIES_GREY_HERON: StringName = &"grey_heron"

const ALL_STAGE3_IDS: Array[StringName] = [
	SPECIES_ROE_DEER,
	SPECIES_RED_FOX,
	SPECIES_EUROPEAN_HARE,
	SPECIES_GREY_HERON,
]

const SPECS: Dictionary = {
	&"roe_deer": {
		"common_name": "Roe Deer",
		"scientific_name": "Capreolus capreolus",
		"diet_type": &"grazer",
		"body_length_m": 1.22,
		"shoulder_height_m": 0.78,
		"primary_color": Color(0.55, 0.36, 0.21, 1.0),
		"secondary_color": Color(0.87, 0.83, 0.74, 1.0),
		"walk_speed_mps": 1.65,
		"trot_speed_mps": 3.8,
		"flee_speed_mps": 9.6,
		"turn_rate_rad": 4.4,
		"zig_zag_flee": false,
		"biomes": [&"mixed_woodland", &"dense_forest", &"grassland", &"rolling_hills"],
		"is_herding": true,
		"is_flocking": false,
		"water_affinity": 0.50,
		"group_min": 2,
		"group_max": 4,
		"home_radius_m": 68.0,
		"rarity": 1.0,
		"dawn": 1.0,
		"day": 0.58,
		"dusk": 1.0,
		"night": 0.36,
		"sight_range_m": 62.0,
		"sight_fov_deg": 240.0,
		"hearing": 1.12,
		"scent_range_m": 52.0,
		"curiosity": 0.24,
		"comfort_m": 36.0,
		"curious_th": 0.20,
		"suspicious_th": 0.38,
		"alert_th": 0.60,
		"flee_th": 0.80,
	},
	&"red_fox": {
		"common_name": "Red Fox",
		"scientific_name": "Vulpes vulpes",
		"diet_type": &"omnivore_predator",
		"body_length_m": 0.74,
		"shoulder_height_m": 0.42,
		"primary_color": Color(0.68, 0.30, 0.13, 1.0),
		"secondary_color": Color(0.92, 0.90, 0.86, 1.0),
		"walk_speed_mps": 1.85,
		"trot_speed_mps": 4.1,
		"flee_speed_mps": 8.9,
		"turn_rate_rad": 5.6,
		"zig_zag_flee": false,
		"biomes": [&"dense_forest", &"grassland", &"mixed_woodland"],
		"is_herding": false,
		"is_flocking": false,
		"water_affinity": 0.35,
		"group_min": 1,
		"group_max": 1,
		"home_radius_m": 82.0,
		"rarity": 0.75,
		"dawn": 0.94,
		"day": 0.36,
		"dusk": 0.98,
		"night": 0.90,
		"sight_range_m": 54.0,
		"sight_fov_deg": 200.0,
		"hearing": 1.32,
		"scent_range_m": 58.0,
		"curiosity": 0.82,
		"comfort_m": 28.0,
		"curious_th": 0.16,
		"suspicious_th": 0.44,
		"alert_th": 0.66,
		"flee_th": 0.85,
	},
	&"european_hare": {
		"common_name": "European Hare",
		"scientific_name": "Lepus europaeus",
		"diet_type": &"browser_prey",
		"body_length_m": 0.54,
		"shoulder_height_m": 0.30,
		"primary_color": Color(0.52, 0.43, 0.30, 1.0),
		"secondary_color": Color(0.84, 0.81, 0.74, 1.0),
		"walk_speed_mps": 1.35,
		"trot_speed_mps": 4.2,
		"flee_speed_mps": 11.4,
		"turn_rate_rad": 7.2,
		"zig_zag_flee": true,
		"biomes": [&"grassland", &"rolling_hills", &"mixed_woodland"],
		"is_herding": false,
		"is_flocking": false,
		"water_affinity": 0.25,
		"group_min": 1,
		"group_max": 2,
		"home_radius_m": 46.0,
		"rarity": 0.95,
		"dawn": 0.96,
		"day": 0.30,
		"dusk": 0.98,
		"night": 0.82,
		"sight_range_m": 50.0,
		"sight_fov_deg": 300.0,
		"hearing": 1.38,
		"scent_range_m": 36.0,
		"curiosity": 0.14,
		"comfort_m": 30.0,
		"curious_th": 0.18,
		"suspicious_th": 0.34,
		"alert_th": 0.54,
		"flee_th": 0.72,
	},
	&"grey_heron": {
		"common_name": "Grey Heron",
		"scientific_name": "Ardea cinerea",
		"diet_type": &"wading_bird",
		"body_length_m": 0.86,
		"shoulder_height_m": 0.92,
		"primary_color": Color(0.46, 0.50, 0.55, 1.0),
		"secondary_color": Color(0.90, 0.91, 0.92, 1.0),
		"walk_speed_mps": 0.95,
		"trot_speed_mps": 3.4,
		"flee_speed_mps": 10.6,
		"turn_rate_rad": 4.0,
		"zig_zag_flee": false,
		"biomes": [&"wetland_lake", &"river_valley", &"marsh_reedbeds"],
		"is_herding": false,
		"is_flocking": true,
		"water_affinity": 0.95,
		"group_min": 2,
		"group_max": 5,
		"home_radius_m": 74.0,
		"rarity": 0.88,
		"dawn": 0.96,
		"day": 0.92,
		"dusk": 0.88,
		"night": 0.14,
		"sight_range_m": 68.0,
		"sight_fov_deg": 220.0,
		"hearing": 0.96,
		"scent_range_m": 14.0,
		"curiosity": 0.22,
		"comfort_m": 40.0,
		"curious_th": 0.22,
		"suspicious_th": 0.42,
		"alert_th": 0.62,
		"flee_th": 0.80,
	},
}


static func has_species(species_id: StringName) -> bool:
	return SPECS.has(species_id)


static func create_species_resource(species_id: StringName) -> SpeciesResource:
	var key: StringName = species_id if SPECS.has(species_id) else SPECIES_ROE_DEER
	var d: Dictionary = SPECS[key]
	var res := SpeciesResource.new()
	res.species_id = key
	res.common_name = str(d["common_name"])
	res.scientific_name = str(d["scientific_name"])
	res.diet_type = d["diet_type"] as StringName
	res.body_length_m = float(d["body_length_m"])
	res.shoulder_height_m = float(d["shoulder_height_m"])
	res.primary_coat_color = d["primary_color"] as Color
	res.secondary_coat_color = d["secondary_color"] as Color
	res.walk_speed_mps = float(d["walk_speed_mps"])
	res.trot_speed_mps = float(d["trot_speed_mps"])
	res.flee_speed_mps = float(d["flee_speed_mps"])
	res.turn_rate_rad = float(d["turn_rate_rad"])
	res.zig_zag_flee = bool(d["zig_zag_flee"])

	var biomes: Array[StringName] = []
	for b: Variant in d["biomes"]:
		biomes.append(b as StringName)
	res.preferred_biomes = biomes

	res.is_herding = bool(d["is_herding"])
	res.is_flocking = bool(d["is_flocking"])
	res.water_affinity = float(d["water_affinity"])
	res.group_size_min = int(d["group_min"])
	res.group_size_max = int(d["group_max"])
	res.home_radius_m = float(d["home_radius_m"])
	res.rarity_weight = float(d["rarity"])
	res.dawn_activity = float(d["dawn"])
	res.day_activity = float(d["day"])
	res.dusk_activity = float(d["dusk"])
	res.night_activity = float(d["night"])
	res.sight_range_m = float(d["sight_range_m"])
	res.sight_fov_deg = float(d["sight_fov_deg"])
	res.hearing_sensitivity = float(d["hearing"])
	res.scent_range_m = float(d["scent_range_m"])
	res.curiosity = float(d["curiosity"])
	res.comfort_distance_m = float(d["comfort_m"])
	res.curious_threshold = float(d["curious_th"])
	res.suspicious_threshold = float(d["suspicious_th"])
	res.alert_threshold = float(d["alert_th"])
	res.flee_threshold = float(d["flee_th"])
	return res


static func pick_species_for_biome(biome_id: StringName, rng: RandomNumberGenerator) -> StringName:
	var candidates: Array[StringName] = []
	var weights: PackedFloat32Array = PackedFloat32Array()
	var total_w: float = 0.0
	for sp_id: StringName in ALL_STAGE3_IDS:
		var spec: Dictionary = SPECS[sp_id]
		var biomes: Array = spec["biomes"]
		if biomes.has(biome_id):
			var w: float = float(spec["rarity"])
			candidates.append(sp_id)
			weights.append(w)
			total_w += w
	if candidates.is_empty():
		return SPECIES_ROE_DEER
	var pick: float = rng.randf() * total_w
	var accum: float = 0.0
	for idx: int in range(candidates.size()):
		accum += weights[idx]
		if pick <= accum:
			return candidates[idx]
	return candidates[0]
