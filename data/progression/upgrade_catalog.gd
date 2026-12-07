class_name UpgradeCatalog
extends RefCounted
## Pure primitive registry of gear unlocks, field tools, Field Guide tiers, and
## conservationist reputation ranks (`res://data/progression/`, PLAN.md §6.2, §11.1, §23).
## Zero static Object/Resource references so headless shutdown never leaks.

const STARTER_UNLOCKED_IDS: Array[StringName] = [
	&"body_harrier_m1",
	&"harrier_100_400",
	&"stab_carbon_tripod",
	&"guide_tier_1",
]

const ORDERED_ITEM_IDS: Array[StringName] = [
	&"body_harrier_m1",
	&"body_harrier_r5_mk2",
	&"harrier_100_400",
	&"harrier_24_105",
	&"harrier_600_f4",
	&"stab_carbon_tripod",
	&"stab_gimbal_head",
	&"tool_roe_call",
	&"tool_predator_squeaker",
	&"tool_portable_blind",
	&"guide_tier_1",
	&"guide_tier_2",
]

const ITEMS: Dictionary = {
	&"body_harrier_m1": {
		"name": "Harrier M1 Body",
		"category": &"body",
		"cost_credits": 0,
		"min_reputation": 0,
		"description": "Weather-sealed 24 MP full-frame body · 6 fps mechanical burst · 250-frame card.",
	},
	&"body_harrier_r5_mk2": {
		"name": "Harrier R5 Mk II Pro Body",
		"category": &"body",
		"cost_credits": 580,
		"min_reputation": 120,
		"description": "Flagship stacked-CMOS body · 12 fps 5-frame burst & expanded 380-frame CFexpress card.",
	},
	&"harrier_100_400": {
		"name": "Harrier 100–400mm f/4.5–5.6 IS",
		"category": &"lens",
		"cost_credits": 0,
		"min_reputation": 0,
		"description": "Versatile telephoto zoom with 4.5-stop optical stabilization for woodland & meadow fauna.",
	},
	&"harrier_24_105": {
		"name": "Harrier 24–105mm f/2.8L IS",
		"category": &"lens",
		"cost_credits": 220,
		"min_reputation": 25,
		"description": "Fast constant-f/2.8 environmental wildlife & golden-hour habitat lens.",
	},
	&"harrier_600_f4": {
		"name": "Harrier 600mm f/4L Super-Tele Prime",
		"category": &"lens",
		"cost_credits": 460,
		"min_reputation": 85,
		"description": "Master 600mm f/4 super-telephoto prime with 5-stop IS for shy Lynx, Heron, and Red Deer.",
	},
	&"stab_carbon_tripod": {
		"name": "Carbon Field Tripod",
		"category": &"stabilizer",
		"cost_credits": 0,
		"min_reputation": 0,
		"description": "Deployable 3-section carbon tripod [T] eliminating handheld telephoto sway.",
	},
	&"stab_gimbal_head": {
		"name": "Fluid Gimbal Tripod Head",
		"category": &"stabilizer",
		"cost_credits": 260,
		"min_reputation": 45,
		"description": "Balanced gimbal mount for effortless panning with 600mm primes when deployed.",
	},
	&"tool_roe_call": {
		"name": "Beechwood Cervid Reed Call",
		"category": &"call",
		"target_group": &"cervid",
		"radius_m": 82.0,
		"cost_credits": 160,
		"min_reputation": 20,
		"description": "Soft contact call [K] coaxing unspooked Roe Deer, Red Deer, and Moose closer; overuse spooks.",
	},
	&"tool_predator_squeaker": {
		"name": "Meadow Vole Distress Squeaker",
		"category": &"call",
		"target_group": &"predator",
		"radius_m": 78.0,
		"cost_credits": 240,
		"min_reputation": 55,
		"description": "High-frequency rodent squeak [K] piquing the curiosity of Red Fox and Eurasian Lynx.",
	},
	&"tool_portable_blind": {
		"name": "Pop-Up Camo Photography Blind",
		"category": &"blind",
		"cost_credits": 300,
		"min_reputation": 50,
		"description": "Deployable spring-steel hide [P] cutting visual silhouette by 90% when stationed inside.",
	},
	&"guide_tier_1": {
		"name": "Naturalist Field Notebook",
		"category": &"guide_tier",
		"cost_credits": 0,
		"min_reputation": 0,
		"description": "Standard illustrated species compendium, pinned best photographs, and track log.",
	},
	&"guide_tier_2": {
		"name": "Ranger Ecological Survey Atlas",
		"category": &"guide_tier",
		"cost_credits": 200,
		"min_reputation": 40,
		"description": "Adds detailed track-aging bearing notes and circadian peak habitat annotations.",
	},
}

const RANK_THRESHOLDS: Array[Dictionary] = [
	{"min_rep": 0, "title": "Novice Naturalist"},
	{"min_rep": 50, "title": "Field Observer"},
	{"min_rep": 140, "title": "Sanctuary Tracker"},
	{"min_rep": 280, "title": "Senior Wildlife Photographer"},
	{"min_rep": 480, "title": "Master Conservationist"},
]


static func has_item(item_id: StringName) -> bool:
	return ITEMS.has(item_id)


static func get_item(item_id: StringName) -> Dictionary:
	return ITEMS.get(item_id, {}) as Dictionary


static func compute_rank_title(reputation: int) -> String:
	var best_title: String = "Novice Naturalist"
	for entry: Dictionary in RANK_THRESHOLDS:
		if reputation >= int(entry["min_rep"]):
			best_title = str(entry["title"])
	return best_title
