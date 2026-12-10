class_name SaveSchemaMigrator
extends RefCounted
## Versioned save-payload schema validator and forward migrator (`res://save/`,
## PLAN.md §11.2, §13 Stage 5, §23). Upgrades legacy `v0` pre-Stage-5 dicts
## cleanly to canonical `save/v1` without data loss or soft-locks.

const SCHEMA_TAG: String = "save/v1"
const CURRENT_VERSION: int = 1


static func create_default_v1_payload() -> Dictionary:
	return {
		"schema_tag": SCHEMA_TAG,
		"schema_version": CURRENT_VERSION,
		"saved_at_iso": Time.get_datetime_string_from_system(true),
		"world_clock": {
			"hour_24": 6.5,
			"weather_id": "clear",
			"weather_intensity": 0.0,
			"wind_dir_xz": [0.7071, 0.7071],
			"wind_speed_mps": 2.8,
		},
		"player": {
			"position": [0.0, 14.5, 14.0],
			"yaw_rad": 0.0,
			"pitch_rad": 0.0,
			"is_crouched": false,
			"stamina": 100.0,
		},
		"camera": {
			"body_id": "body_harrier_m1",
			"lens_id": "harrier_100_400",
			"focal_mm": 200.0,
			"aperture_f": 5.6,
			"shutter_idx": 2,
			"iso_idx": 2,
			"ev_comp": 0.0,
			"wb_idx": 1,
			"af_mode": "af_s",
			"metering_mode": "matrix",
			"is_enabled": true,
			"burst_enabled": false,
		},
		"map_discovery": {
			"fog_mask_hex": "",
			"discovered_pois": ["ranger_camp"],
		},
		"progression": {
			"credits": 120,
			"reputation": 0,
			"unlocked_items": [
				"body_harrier_m1",
				"harrier_100_400",
				"stab_carbon_tripod",
				"guide_tier_1",
			],
			"equipped_body_id": "body_harrier_m1",
			"equipped_lens_id": "harrier_100_400",
			"equipped_stabilizer_id": "stab_carbon_tripod",
			"equipped_call_id": "",
			"active_guide_tier": "guide_tier_1",
			"completed_assignments": {},
			"visited_biomes": [],
			"total_photos_evaluated": 0,
			"total_distance_walked_m": 0.0,
			"field_guide": {
				"entries": {},
				"observation_log": [],
			},
		},
		"vehicle": {
			"stop_id": "ranger_camp",
			"driving": false,
			"position": [],
			"yaw_rad": 0.0,
		},
		"content": {
			"expedition_day": 1,
			"discovered_secrets": [],
			"photographed_rare": [],
			"rolled_phase_keys": [],
		},
		"gallery_records": [],
	}


static func migrate_to_latest(raw_payload: Dictionary) -> Dictionary:
	var base: Dictionary = create_default_v1_payload()
	if raw_payload.is_empty():
		return base

	var ver: int = int(raw_payload.get("schema_version", 0))
	var working: Dictionary = raw_payload.duplicate(true)

	if ver <= 0:
		working = _migrate_v0_to_v1(working)

	# Merge each section onto v1 defaults so missing keys never crash load
	for section_key: String in ["world_clock", "player", "camera", "map_discovery", "progression", "vehicle", "content"]:
		if working.has(section_key) and working[section_key] is Dictionary:
			var target_sec: Dictionary = base[section_key] as Dictionary
			var src_sec: Dictionary = working[section_key] as Dictionary
			for k_v: Variant in src_sec.keys():
				target_sec[str(k_v)] = src_sec[k_v]

	if working.has("gallery_records") and working["gallery_records"] is Array:
		base["gallery_records"] = (working["gallery_records"] as Array).duplicate(true)
	if working.has("saved_at_iso"):
		base["saved_at_iso"] = str(working["saved_at_iso"])

	base["schema_tag"] = SCHEMA_TAG
	base["schema_version"] = CURRENT_VERSION
	return base


static func _migrate_v0_to_v1(v0: Dictionary) -> Dictionary:
	var out: Dictionary = create_default_v1_payload()
	# Support flat v0 keys (`hour_24`, `player_pos`, `credits`, `photos`, `discovered_species`)
	if v0.has("hour_24"):
		(out["world_clock"] as Dictionary)["hour_24"] = float(v0["hour_24"])
	if v0.has("weather_id"):
		(out["world_clock"] as Dictionary)["weather_id"] = str(v0["weather_id"])
	if v0.has("player_pos") and v0["player_pos"] is Array:
		(out["player"] as Dictionary)["position"] = (v0["player_pos"] as Array).duplicate()
	if v0.has("credits"):
		(out["progression"] as Dictionary)["credits"] = maxi(0, int(v0["credits"]))
	if v0.has("reputation"):
		(out["progression"] as Dictionary)["reputation"] = maxi(0, int(v0["reputation"]))
	if v0.has("photos") and v0["photos"] is Array:
		out["gallery_records"] = (v0["photos"] as Array).duplicate(true)
	if v0.has("discovered_species") and v0["discovered_species"] is Array:
		var fg_entries: Dictionary = {}
		for sp_v: Variant in (v0["discovered_species"] as Array):
			var sp_s: String = str(sp_v)
			fg_entries[sp_s] = {
				"species_id": sp_s,
				"discovered": true,
				"discovery_source": "migrated_v0",
				"sighting_count": 1,
				"photo_count": 0,
				"tracks_logged": 0,
				"best_score": 0.0,
				"best_stars": 0,
				"best_badge": "none",
				"pinned_photo_id": "",
				"pinned_thumb_path": "",
				"pinned_score": 0.0,
				"manual_pin_locked": false,
				"observed_behaviors": [],
				"observed_biomes": [],
			}
		((out["progression"] as Dictionary)["field_guide"] as Dictionary)["entries"] = fg_entries

	# Preserve any already-nested v0 sections
	for k: String in ["world_clock", "player", "camera", "map_discovery", "progression", "gallery_records"]:
		if v0.has(k):
			out[k] = v0[k]
	out["schema_version"] = CURRENT_VERSION
	out["schema_tag"] = SCHEMA_TAG
	return out
