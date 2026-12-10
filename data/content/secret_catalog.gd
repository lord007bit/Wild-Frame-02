class_name SecretCatalog
extends RefCounted
## Stage 8 hidden reserve places (`res://data/content/`, PLAN.md §13 Stage 8): off-trail
## spots with a sensory hint at `HINT_RADIUS_M` and a discovery at `DISCOVER_RADIUS_M`.
## Each pays a one-off reward and is physically dressed by `SecretSiteDressing`.

const HINT_RADIUS_M: float = 85.0
const DISCOVER_RADIUS_M: float = 16.0

const ORDERED_IDS: Array[StringName] = [
	&"secret_glade_spring",
	&"secret_ancient_sett",
	&"secret_thousand_year_oak",
	&"secret_heron_rookery",
	&"secret_rangers_cache",
	&"secret_feather_ledge",
	&"secret_moss_boulder_field",
]

const DEFINITIONS: Dictionary = {
	&"secret_glade_spring": {
		"display_name": "Glade Spring",
		"xz": Vector2(-905.0, -818.0),
		"hint": "You hear running water somewhere beyond the glade.",
		"note": "A clear spring rises among birch snags; deer come here to drink at dusk.",
		"reward_credits": 120,
		"reward_reputation": 25,
	},
	&"secret_ancient_sett": {
		"display_name": "The Ancient Sett",
		"xz": Vector2(-742.0, -688.0),
		"hint": "Fresh spoil heaps and a musky smell: badgers live close by.",
		"note": "A centuries-old badger sett with dozens of entrances under mossy logs.",
		"reward_credits": 140,
		"reward_reputation": 30,
	},
	&"secret_thousand_year_oak": {
		"display_name": "The Thousand-Year Oak",
		"xz": Vector2(-470.0, 300.0),
		"hint": "One crown towers above the rest of the wood.",
		"note": "A hollow veteran oak, home to woodpeckers, bats and owls.",
		"reward_credits": 120,
		"reward_reputation": 30,
	},
	&"secret_heron_rookery": {
		"display_name": "Heron Rookery",
		"xz": Vector2(905.0, -862.0),
		"hint": "Harsh croaks and the clatter of bills from the lake edge.",
		"note": "Grey herons nest in the dead birches above the water.",
		"reward_credits": 150,
		"reward_reputation": 35,
	},
	&"secret_rangers_cache": {
		"display_name": "The Old Ranger's Cache",
		"xz": Vector2(310.0, 655.0),
		"hint": "A faded blaze is cut into a birch trunk here.",
		"note": "A tin of spare film and a 1978 field notebook. The rangers left you a gift.",
		"reward_credits": 260,
		"reward_reputation": 20,
	},
	&"secret_feather_ledge": {
		"display_name": "Feather Ledge",
		"xz": Vector2(1432.0, 1398.0),
		"hint": "Downy feathers drift across the scree.",
		"note": "A raptor plucking post; eagle and owl pellets litter the boulders.",
		"reward_credits": 160,
		"reward_reputation": 40,
	},
	&"secret_moss_boulder_field": {
		"display_name": "Moss Boulder Field",
		"xz": Vector2(-1310.0, -560.0),
		"hint": "The ground turns soft and green underfoot.",
		"note": "Glacial erratics under a thick moss quilt, a cool refuge for frogs and hares.",
		"reward_credits": 130,
		"reward_reputation": 30,
	},
}


static func has_secret(secret_id: StringName) -> bool:
	return DEFINITIONS.has(secret_id)


static func get_definition(secret_id: StringName) -> Dictionary:
	return DEFINITIONS.get(secret_id, {}) as Dictionary


## Nearest undiscovered secret to `player_xz` → {id, distance_m} (id empty if none).
static func nearest_undiscovered(player_xz: Vector2, discovered: Array[StringName]) -> Dictionary:
	var best_id: StringName = &""
	var best_d: float = INF
	for sid: StringName in ORDERED_IDS:
		if discovered.has(sid):
			continue
		var d: float = player_xz.distance_to(DEFINITIONS[sid]["xz"] as Vector2)
		if d < best_d:
			best_d = d
			best_id = sid
	return {"id": best_id, "distance_m": best_d}
