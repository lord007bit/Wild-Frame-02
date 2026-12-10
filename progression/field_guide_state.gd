class_name FieldGuideState
extends RefCounted
## Auto-populated naturalist Field Guide & observation journal state (`res://progression/`,
## PLAN.md §7.1, §7.2, §13 Stage 5, §23). Tracks discovered species, binocular/track/photo
## discovery source, observed behaviors, best photograph & score, manual/auto pinned
## photo ID, and chronological observation log entries.

const MAX_LOG_ENTRIES: int = 80

var entries: Dictionary = {} # StringName -> Dictionary
var observation_log: Array[Dictionary] = []


func _init() -> void:
	reset_to_undiscovered()


func reset_to_undiscovered() -> void:
	entries.clear()
	observation_log.clear()
	for sp_id: StringName in SpeciesCatalog.ALL_SPECIES_IDS:
		entries[sp_id] = _make_blank_entry(sp_id)


func is_species_discovered(species_id: StringName) -> bool:
	if not entries.has(species_id):
		return false
	return bool((entries[species_id] as Dictionary).get("discovered", false))


func get_discovered_count() -> int:
	var count: int = 0
	for sp_id: StringName in entries.keys():
		if bool((entries[sp_id] as Dictionary).get("discovered", false)):
			count += 1
	return count


func get_entry(species_id: StringName) -> Dictionary:
	if not entries.has(species_id):
		entries[species_id] = _make_blank_entry(species_id)
	return entries[species_id] as Dictionary


func record_binocular_sighting(
	species_id: StringName,
	behavior_tag: StringName,
	distance_m: float,
	hour_24: float
) -> bool:
	if not SpeciesCatalog.has_species(species_id):
		return false
	var e: Dictionary = get_entry(species_id)
	var newly_discovered: bool = not bool(e["discovered"])
	e["discovered"] = true
	if str(e["discovery_source"]).is_empty():
		e["discovery_source"] = "binoculars"
	e["sighting_count"] = int(e["sighting_count"]) + 1
	_add_unique_string(e["observed_behaviors"] as Array, String(behavior_tag))
	_append_log_entry("Binoculars", species_id, "%s observed at %.0f m" % [String(behavior_tag), distance_m], hour_24)
	return newly_discovered


func record_tracking_clue(
	species_id: StringName,
	clue_kind: StringName,
	age_minutes: float,
	heading_xz: Vector2,
	hour_24: float
) -> bool:
	if not SpeciesCatalog.has_species(species_id):
		return false
	var e: Dictionary = get_entry(species_id)
	var newly_discovered: bool = not bool(e["discovered"])
	e["discovered"] = true
	if str(e["discovery_source"]).is_empty():
		e["discovery_source"] = "tracks"
	e["tracks_logged"] = int(e["tracks_logged"]) + 1
	var compass: String = compass_label_from_xz(heading_xz)
	_append_log_entry(
		"Sign",
		species_id,
		"%s (~%.0f min old, heading %s)" % [String(clue_kind), age_minutes, compass],
		hour_24
	)
	return newly_discovered


func record_evaluated_photo(record: PhotoRecord) -> Dictionary:
	if record == null or record.subject == null or not record.subject.has_subject or record.subject.is_occluded:
		return {"valid": false, "newly_discovered": false, "new_best": false}
	var sp_id: StringName = record.subject.species_id
	if not SpeciesCatalog.has_species(sp_id):
		return {"valid": false, "newly_discovered": false, "new_best": false}

	var e: Dictionary = get_entry(sp_id)
	var newly_discovered: bool = not bool(e["discovered"])
	e["discovered"] = true
	if str(e["discovery_source"]).is_empty():
		e["discovery_source"] = "photograph"
	e["photo_count"] = int(e["photo_count"]) + 1
	_add_unique_string(e["observed_behaviors"] as Array, String(record.subject.behavior_tag))
	_add_unique_string(e["observed_biomes"] as Array, String(record.biome_id))

	var prev_best: float = float(e["best_score"])
	var is_new_best: bool = record.total_score > prev_best or str(e["pinned_photo_id"]).is_empty()
	if record.total_score > prev_best:
		e["best_score"] = snappedf(record.total_score, 0.1)
		e["best_stars"] = record.star_rating
		e["best_badge"] = String(record.badge_tier)
	if is_new_best and not bool(e["manual_pin_locked"]):
		e["pinned_photo_id"] = String(record.photo_id)
		e["pinned_thumb_path"] = record.thumb_path
		e["pinned_score"] = snappedf(record.total_score, 0.1)

	_append_log_entry(
		"Photo",
		sp_id,
		"Score %.1f (%d★ %s) · %s" % [
			record.total_score,
			record.star_rating,
			String(record.badge_tier),
			String(record.subject.behavior_tag),
		],
		record.game_hour_24
	)
	return {
		"valid": true,
		"species_id": sp_id,
		"newly_discovered": newly_discovered,
		"new_best": is_new_best,
		"photo_count": int(e["photo_count"]),
		"best_score": float(e["best_score"]),
	}


func pin_photo_manually(
	species_id: StringName,
	photo_id: StringName,
	score: float,
	thumb_path: String = ""
) -> bool:
	if not SpeciesCatalog.has_species(species_id) or String(photo_id).is_empty():
		return false
	var e: Dictionary = get_entry(species_id)
	e["discovered"] = true
	e["pinned_photo_id"] = String(photo_id)
	e["pinned_score"] = snappedf(score, 0.1)
	if not thumb_path.is_empty():
		e["pinned_thumb_path"] = thumb_path
	e["manual_pin_locked"] = true
	return true


static func compass_label_from_xz(dir_xz: Vector2) -> String:
	if dir_xz.length_squared() < 0.0001:
		return "N"
	# Godot -Z is North, +X is East
	var bearing_deg: float = fposmod(rad_to_deg(atan2(dir_xz.x, -dir_xz.y)), 360.0)
	var dirs: Array[String] = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
	var idx: int = int(roundf(bearing_deg / 45.0)) % 8
	return "%s (%03d°)" % [dirs[idx], int(roundf(bearing_deg))]


func to_dict() -> Dictionary:
	var out_entries: Dictionary = {}
	for sp_id: StringName in entries.keys():
		out_entries[String(sp_id)] = (entries[sp_id] as Dictionary).duplicate(true)
	return {
		"entries": out_entries,
		"observation_log": observation_log.duplicate(true),
	}


func from_dict(d: Dictionary) -> void:
	reset_to_undiscovered()
	var saved_entries: Dictionary = d.get("entries", {}) as Dictionary
	for k_v: Variant in saved_entries.keys():
		var sp_id := StringName(str(k_v))
		if entries.has(sp_id):
			var merged: Dictionary = (entries[sp_id] as Dictionary).duplicate(true)
			var src: Dictionary = saved_entries[k_v] as Dictionary
			for fk: Variant in src.keys():
				merged[str(fk)] = src[fk]
			entries[sp_id] = merged
	observation_log.clear()
	var saved_log: Array = d.get("observation_log", []) as Array
	for item_v: Variant in saved_log:
		if item_v is Dictionary:
			observation_log.append((item_v as Dictionary).duplicate(true))


func _make_blank_entry(sp_id: StringName) -> Dictionary:
	return {
		"species_id": String(sp_id),
		"discovered": false,
		"discovery_source": "",
		"sighting_count": 0,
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


func _add_unique_string(arr: Array, value: String) -> void:
	if not value.is_empty() and not arr.has(value):
		arr.append(value)


## Stage 8: free-form journal entries (secrets found, rare individuals photographed).
## `subject` fills the log's second column (species id or a place name).
func record_journal_note(kind: String, subject: String, detail: String, hour_24: float) -> void:
	_append_log_entry(kind, StringName(subject.to_lower().replace(" ", "_")), detail, hour_24)


func _append_log_entry(kind: String, species_id: StringName, detail: String, hour_24: float) -> void:
	var hh: int = clampi(int(floor(hour_24)), 0, 23)
	var mm: int = clampi(int(floor((hour_24 - float(hh)) * 60.0)), 0, 59)
	observation_log.push_front({
		"time": "%02d:%02d" % [hh, mm],
		"kind": kind,
		"species_id": String(species_id),
		"detail": detail,
	})
	if observation_log.size() > MAX_LOG_ENTRIES:
		observation_log.pop_back()
