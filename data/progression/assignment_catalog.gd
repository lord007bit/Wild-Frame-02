class_name AssignmentCatalog
extends RefCounted
## Pure primitive registry + evaluator for Stage 5 photography assignments and
## ranger conservation contracts (`res://data/progression/`, PLAN.md §6.1, §11.1, §23).
## Zero static Object/Resource references so headless shutdown never leaks.

const ORDERED_IDS: Array[StringName] = [
	&"asg_woodland_roe",
	&"asg_roe_grazing_dawn",
	&"asg_fox_portrait_tele",
	&"asg_hare_freeze_shutter",
	&"asg_heron_wetland_ethic",
	&"asg_red_deer_monarch",
	&"asg_moose_marsh_wader",
	&"asg_mallard_mirror_lake",
	&"asg_boar_dusk_rooter",
	&"asg_eagle_crag_soarer",
	&"asg_golden_hour_ethicist",
	&"asg_lynx_shadow_ghost",
	&"asg_master_portfolio",
]

const DEFINITIONS: Dictionary = {
	&"asg_woodland_roe": {
		"title": "Morning Browser",
		"client": "Reserve Warden Office",
		"summary": "Document a healthy Roe Deer anywhere in the sanctuary (score >= 45).",
		"species_any": [&"roe_deer"],
		"behaviors_any": [],
		"phases_any": [],
		"biomes_any": [],
		"min_score": 45.0,
		"min_stars": 2,
		"min_focal_mm": 0.0,
		"max_shutter_s": 99.0,
		"min_composition": 0.0,
		"max_disturbance": 99.0,
		"required_badges": [],
		"reward_credits": 160,
		"reward_reputation": 25,
	},
	&"asg_roe_grazing_dawn": {
		"title": "Dew on the Meadow",
		"client": "Temperate Ungulate Survey",
		"summary": "Capture a Roe Deer actively grazing at dawn or dusk (score >= 58, zero spook).",
		"species_any": [&"roe_deer"],
		"behaviors_any": [&"graze"],
		"phases_any": [&"dawn", &"dusk"],
		"biomes_any": [],
		"min_score": 58.0,
		"min_stars": 3,
		"min_focal_mm": 0.0,
		"max_shutter_s": 99.0,
		"min_composition": 0.0,
		"max_disturbance": 0.1,
		"required_badges": [],
		"reward_credits": 240,
		"reward_reputation": 45,
	},
	&"asg_fox_portrait_tele": {
		"title": "Russet Sentinel",
		"client": "Nocturnal Carnivore Trust",
		"summary": "Photograph an unspooked Red Fox at >= 200 mm focal length (score >= 60).",
		"species_any": [&"red_fox"],
		"behaviors_any": [],
		"phases_any": [],
		"biomes_any": [],
		"min_score": 60.0,
		"min_stars": 3,
		"min_focal_mm": 200.0,
		"max_shutter_s": 99.0,
		"min_composition": 0.0,
		"max_disturbance": 0.1,
		"required_badges": [],
		"reward_credits": 280,
		"reward_reputation": 55,
	},
	&"asg_hare_freeze_shutter": {
		"title": "Grassland Reflex",
		"client": "Meadow Ecology Journal",
		"summary": "Freeze a European Hare at >= 1/1000 s shutter speed (score >= 56).",
		"species_any": [&"european_hare"],
		"behaviors_any": [],
		"phases_any": [],
		"biomes_any": [],
		"min_score": 56.0,
		"min_stars": 2,
		"min_focal_mm": 0.0,
		"max_shutter_s": 0.00105,
		"min_composition": 0.0,
		"max_disturbance": 99.0,
		"required_badges": [],
		"reward_credits": 250,
		"reward_reputation": 45,
	},
	&"asg_heron_wetland_ethic": {
		"title": "Still Water Patience",
		"client": "Riparian Bird Atlas",
		"summary": "Capture a Grey Heron stalking fish or drinking with zero disturbance (score >= 62).",
		"species_any": [&"grey_heron"],
		"behaviors_any": [&"fish_stalk", &"drink"],
		"phases_any": [],
		"biomes_any": [],
		"min_score": 62.0,
		"min_stars": 3,
		"min_focal_mm": 0.0,
		"max_shutter_s": 99.0,
		"min_composition": 0.0,
		"max_disturbance": 0.05,
		"required_badges": [],
		"reward_credits": 300,
		"reward_reputation": 60,
	},
	&"asg_red_deer_monarch": {
		"title": "Monarch of the Uplands",
		"client": "European Cervid Archive",
		"summary": "Photograph a European Red Deer stag with >= 3 stars and score >= 64.",
		"species_any": [&"red_deer"],
		"behaviors_any": [],
		"phases_any": [],
		"biomes_any": [],
		"min_score": 64.0,
		"min_stars": 3,
		"min_focal_mm": 0.0,
		"max_shutter_s": 99.0,
		"min_composition": 0.0,
		"max_disturbance": 0.1,
		"required_badges": [],
		"reward_credits": 330,
		"reward_reputation": 65,
	},
	&"asg_moose_marsh_wader": {
		"title": "Northern Marsh Giant",
		"client": "Boreal Wetland Commission",
		"summary": "Document a Eurasian Moose in marsh, lake, or river valley habitat (score >= 66).",
		"species_any": [&"eurasian_moose"],
		"behaviors_any": [],
		"phases_any": [],
		"biomes_any": [&"marsh_reedbeds", &"wetland_lake", &"river_valley", &"dense_forest"],
		"min_score": 66.0,
		"min_stars": 3,
		"min_focal_mm": 0.0,
		"max_shutter_s": 99.0,
		"min_composition": 0.0,
		"max_disturbance": 0.1,
		"required_badges": [],
		"reward_credits": 390,
		"reward_reputation": 80,
	},
	&"asg_mallard_mirror_lake": {
		"title": "Mirror Cove Dabblers",
		"client": "Waterfowl Banding Survey",
		"summary": "Document a Mallard on lake, marsh, or river water with zero spook (score >= 56).",
		"species_any": [&"mallard"],
		"behaviors_any": [],
		"phases_any": [],
		"biomes_any": [&"wetland_lake", &"marsh_reedbeds", &"river_valley"],
		"min_score": 56.0,
		"min_stars": 2,
		"min_focal_mm": 0.0,
		"max_shutter_s": 99.0,
		"min_composition": 0.0,
		"max_disturbance": 0.05,
		"required_badges": [],
		"reward_credits": 240,
		"reward_reputation": 50,
	},
	&"asg_boar_dusk_rooter": {
		"title": "Twilight Understory Sounder",
		"client": "Temperate Forest Ecology Lab",
		"summary": "Photograph a Wild Boar at dawn, dusk, or night without spooking it (score >= 62).",
		"species_any": [&"wild_boar"],
		"behaviors_any": [],
		"phases_any": [&"dawn", &"dusk", &"night"],
		"biomes_any": [],
		"min_score": 62.0,
		"min_stars": 3,
		"min_focal_mm": 0.0,
		"max_shutter_s": 99.0,
		"min_composition": 0.0,
		"max_disturbance": 0.05,
		"required_badges": [],
		"reward_credits": 320,
		"reward_reputation": 70,
	},
	&"asg_eagle_crag_soarer": {
		"title": "Sovereign of Eagle Crag",
		"client": "Raptor Conservation Ring",
		"summary": "Capture a White-tailed Eagle at >= 300 mm focal length (score >= 72, >= 4 stars).",
		"species_any": [&"white_tailed_eagle"],
		"behaviors_any": [],
		"phases_any": [],
		"biomes_any": [],
		"min_score": 72.0,
		"min_stars": 4,
		"min_focal_mm": 300.0,
		"max_shutter_s": 99.0,
		"min_composition": 0.0,
		"max_disturbance": 0.05,
		"required_badges": [],
		"reward_credits": 520,
		"reward_reputation": 125,
	},
	&"asg_golden_hour_ethicist": {
		"title": "Golden Hour Ethicist",
		"client": "Wild Frame Editorial",
		"summary": "Compose any unspooked wildlife frame at dawn or dusk (composition >= 12.5, score >= 68).",
		"species_any": [],
		"behaviors_any": [],
		"phases_any": [&"dawn", &"dusk"],
		"biomes_any": [],
		"min_score": 68.0,
		"min_stars": 3,
		"min_focal_mm": 0.0,
		"max_shutter_s": 99.0,
		"min_composition": 12.5,
		"max_disturbance": 0.05,
		"required_badges": [],
		"reward_credits": 360,
		"reward_reputation": 75,
	},
	&"asg_lynx_shadow_ghost": {
		"title": "Ghost of the Crags",
		"client": "Apex Felid Conservation",
		"summary": "Capture an unspooked Eurasian Lynx without alerting it into flight (score >= 70).",
		"species_any": [&"eurasian_lynx"],
		"behaviors_any": [],
		"phases_any": [],
		"biomes_any": [],
		"min_score": 70.0,
		"min_stars": 4,
		"min_focal_mm": 0.0,
		"max_shutter_s": 99.0,
		"min_composition": 0.0,
		"max_disturbance": 0.05,
		"required_badges": [],
		"reward_credits": 480,
		"reward_reputation": 110,
	},
	&"asg_master_portfolio": {
		"title": "Sanctuary Gold Plate",
		"client": "National Natural History Museum",
		"summary": "Earn a Gold or Diamond medal (score >= 78) on Red Deer, Lynx, or Moose.",
		"species_any": [&"red_deer", &"eurasian_lynx", &"eurasian_moose"],
		"behaviors_any": [],
		"phases_any": [],
		"biomes_any": [],
		"min_score": 78.0,
		"min_stars": 4,
		"min_focal_mm": 0.0,
		"max_shutter_s": 99.0,
		"min_composition": 0.0,
		"max_disturbance": 0.05,
		"required_badges": [&"gold", &"diamond"],
		"reward_credits": 560,
		"reward_reputation": 140,
	},
}


static func has_assignment(assignment_id: StringName) -> bool:
	return DEFINITIONS.has(assignment_id)


static func get_definition(assignment_id: StringName) -> Dictionary:
	return DEFINITIONS.get(assignment_id, {}) as Dictionary


static func evaluate_photo_against_assignment(
	assignment_id: StringName,
	record: PhotoRecord
) -> Dictionary:
	var reasons := PackedStringArray()
	if not DEFINITIONS.has(assignment_id) or record == null:
		reasons.append("Invalid assignment or photograph.")
		return {"matched": false, "reasons": reasons}

	var subj: PhotoSubjectInfo = record.subject
	if subj == null or not subj.has_subject or subj.is_occluded:
		reasons.append("No clear unoccluded wildlife subject in frame.")
		return {"matched": false, "reasons": reasons}

	var def: Dictionary = DEFINITIONS[assignment_id]
	var sp_list: Array = def["species_any"]
	if not sp_list.is_empty() and not sp_list.has(subj.species_id):
		reasons.append("Species mismatch (%s)." % String(subj.species_id))

	var beh_list: Array = def["behaviors_any"]
	if not beh_list.is_empty() and not beh_list.has(subj.behavior_tag):
		reasons.append("Behavior mismatch (%s)." % String(subj.behavior_tag))

	var phase_list: Array = def["phases_any"]
	if not phase_list.is_empty() and not phase_list.has(record.day_phase):
		reasons.append("Time of day mismatch (%s)." % String(record.day_phase))

	var biome_list: Array = def["biomes_any"]
	if not biome_list.is_empty() and not biome_list.has(record.biome_id):
		reasons.append("Habitat biome mismatch (%s)." % String(record.biome_id))

	if record.total_score < float(def["min_score"]):
		reasons.append("Score %.1f below %.0f." % [record.total_score, float(def["min_score"])])
	if record.star_rating < int(def["min_stars"]):
		reasons.append("Star rating %d below %d." % [record.star_rating, int(def["min_stars"])])
	if record.focal_mm + 0.1 < float(def["min_focal_mm"]):
		reasons.append("Focal length %.0f mm below %.0f mm." % [record.focal_mm, float(def["min_focal_mm"])])
	if record.shutter_s > float(def["max_shutter_s"]):
		reasons.append("Shutter %s slower than required." % record.shutter_label)
	if record.composition_score < float(def["min_composition"]):
		reasons.append("Composition %.1f below %.1f." % [record.composition_score, float(def["min_composition"])])
	if record.disturbance_penalty > float(def["max_disturbance"]):
		reasons.append("Subject disturbed (ethical photography penalty).")

	var badge_list: Array = def["required_badges"]
	if not badge_list.is_empty() and not badge_list.has(record.badge_tier):
		reasons.append("Medal tier %s does not meet %s." % [String(record.badge_tier), str(badge_list)])

	return {
		"matched": reasons.is_empty(),
		"reasons": reasons,
	}
