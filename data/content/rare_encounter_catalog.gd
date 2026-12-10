class_name RareEncounterCatalog
extends RefCounted
## Stage 8 rare individuals (`res://data/content/`, PLAN.md §13 Stage 8). Each one is
## tied to a landmark and only rolls in the right light and weather, at most once per
## day phase, on the deterministic `content` RNG stream. Primitive-only data.

const CHECK_INTERVAL_SEC: float = 18.0
const MIN_SPAWN_DISTANCE_M: float = 110.0
const MAX_SPAWN_DISTANCE_M: float = 650.0
const DESPAWN_DISTANCE_M: float = 900.0
const PHOTO_MATCH_RADIUS_M: float = 240.0
const PHOTO_MIN_SCORE: float = 40.0

const ORDERED_IDS: Array[StringName] = [
	&"rare_monarch_stag",
	&"rare_twilight_lynx",
	&"rare_otter_holt",
	&"rare_crag_owl",
	&"rare_mist_moose",
	&"rare_kingfisher_pair",
]

const DEFINITIONS: Dictionary = {
	&"rare_monarch_stag": {
		"display_name": "The Monarch Stag",
		"species_id": &"red_deer",
		"poi_id": &"tower_nw",
		"count": 1,
		"visual_scale": 1.22,
		"phases": [&"dawn", &"dusk"],
		"weathers": [],
		"chance": 0.55,
		"hint": "A huge fourteen-point stag has been bellowing below the Alpine Ridge Watchtower.",
		"reward_credits": 260,
		"reward_reputation": 60,
	},
	&"rare_twilight_lynx": {
		"display_name": "The Twilight Lynx",
		"species_id": &"eurasian_lynx",
		"poi_id": &"hidden_glade",
		"count": 1,
		"visual_scale": 1.08,
		"phases": [&"dusk", &"night"],
		"weathers": [&"clear", &"overcast", &"fog"],
		"chance": 0.45,
		"hint": "Fresh lynx tracks circle the Hidden Glade as the light goes.",
		"reward_credits": 360,
		"reward_reputation": 90,
	},
	&"rare_otter_holt": {
		"display_name": "The River Ford Otter Family",
		"species_id": &"eurasian_otter",
		"poi_id": &"river_ford",
		"count": 3,
		"visual_scale": 1.0,
		"phases": [&"dawn", &"dusk"],
		"weathers": [],
		"chance": 0.5,
		"hint": "An otter family is playing in the shallows at the River Ford.",
		"reward_credits": 300,
		"reward_reputation": 70,
	},
	&"rare_crag_owl": {
		"display_name": "The Crag Owl",
		"species_id": &"eurasian_eagle_owl",
		"poi_id": &"eagle_aerie_cliff",
		"count": 1,
		"visual_scale": 1.15,
		"phases": [&"night"],
		"weathers": [&"clear", &"wind"],
		"chance": 0.5,
		"hint": "A pale old eagle-owl is calling from the Eagle Aerie cliffs tonight.",
		"reward_credits": 320,
		"reward_reputation": 80,
	},
	&"rare_mist_moose": {
		"display_name": "The Mist Moose",
		"species_id": &"eurasian_moose",
		"poi_id": &"marsh_boardwalk",
		"count": 1,
		"visual_scale": 1.12,
		"phases": [&"dawn", &"day"],
		"weathers": [&"fog", &"overcast", &"rain"],
		"chance": 0.6,
		"hint": "A bull moose is wading the marsh by the boardwalk under the low cloud.",
		"reward_credits": 280,
		"reward_reputation": 65,
	},
	&"rare_kingfisher_pair": {
		"display_name": "The Lakeshore Kingfishers",
		"species_id": &"common_kingfisher",
		"poi_id": &"lakeshore_blind",
		"count": 2,
		"visual_scale": 1.0,
		"phases": [&"dawn", &"day"],
		"weathers": [&"clear", &"overcast"],
		"chance": 0.5,
		"hint": "A courting kingfisher pair is fishing in front of the Lakeshore Blind.",
		"reward_credits": 240,
		"reward_reputation": 55,
	},
}


static func has_encounter(encounter_id: StringName) -> bool:
	return DEFINITIONS.has(encounter_id)


static func get_definition(encounter_id: StringName) -> Dictionary:
	return DEFINITIONS.get(encounter_id, {}) as Dictionary


static func conditions_met(encounter_id: StringName, phase_id: StringName, weather_id: StringName) -> bool:
	var def: Dictionary = get_definition(encounter_id)
	if def.is_empty():
		return false
	var phases: Array = def["phases"]
	var weathers: Array = def["weathers"]
	if not phases.is_empty() and not phases.has(phase_id):
		return false
	return weathers.is_empty() or weathers.has(weather_id)


## Candidates whose conditions hold, whose anchor is in the spawn band from the
## player, and that have not been photographed yet (pure).
static func eligible_ids(
	phase_id: StringName,
	weather_id: StringName,
	player_xz: Vector2,
	photographed: Array[StringName]
) -> Array[StringName]:
	var out: Array[StringName] = []
	for eid: StringName in ORDERED_IDS:
		if photographed.has(eid) or not conditions_met(eid, phase_id, weather_id):
			continue
		var d: float = player_xz.distance_to(anchor_xz(eid))
		if d >= MIN_SPAWN_DISTANCE_M and d <= MAX_SPAWN_DISTANCE_M:
			out.append(eid)
	return out


static func anchor_xz(encounter_id: StringName) -> Vector2:
	var def: Dictionary = get_definition(encounter_id)
	var poi: Dictionary = PoiCatalog.get_definition(def.get("poi_id", &"") as StringName)
	var center: Vector2 = poi.get("xz", Vector2.ZERO) as Vector2
	# Stand off the landmark pad so the animal is not inside the hide or tower.
	var pad: float = float(poi.get("pad_radius_m", 14.0))
	var dir: Vector2 = (-center).normalized() if center.length() > 1.0 else Vector2(1.0, 0.0)
	return center - dir * (pad + 34.0)
