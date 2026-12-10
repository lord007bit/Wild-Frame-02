class_name FrontendJournalData
extends RefCounted
## Live values for the front-end (Stage 9): every number on the menus comes from the
## newest save, the gallery index or the game catalogues, never from mock text.
## Pure static helpers so the screens and tests share one source of truth.


## Species discovered in a save payload's field guide.
static func field_guide_logged(payload: Dictionary) -> int:
	var n: int = 0
	for e_v: Variant in _guide_entries(payload).values():
		if e_v is Dictionary and bool((e_v as Dictionary).get("discovered", false)):
			n += 1
	return n


static func species_total() -> int:
	return SpeciesCatalog.ALL_SPECIES_IDS.size()


## "3 / 18 species logged".
static func field_guide_note(payload: Dictionary) -> String:
	return "%d / %d species logged" % [field_guide_logged(payload), species_total()]


## One row per species in catalogue order: names, whether logged, best stars, photos.
static func species_rows(payload: Dictionary) -> Array[Dictionary]:
	var entries: Dictionary = _guide_entries(payload)
	var out: Array[Dictionary] = []
	for sp_id: StringName in SpeciesCatalog.ALL_SPECIES_IDS:
		var spec: Dictionary = SpeciesCatalog.get_spec(sp_id)
		var e: Dictionary = entries.get(String(sp_id), entries.get(sp_id, {})) as Dictionary
		out.append({
			"id": sp_id,
			"name": str(spec.get("common_name", String(sp_id).capitalize())),
			"latin": str(spec.get("scientific_name", "")),
			"hours": str(spec.get("hours", "")),
			"logged": bool(e.get("discovered", false)),
			"best_stars": int(e.get("best_stars", 0)),
			"photos": int(e.get("photo_count", 0)),
		})
	return out


static func completed_assignments(payload: Dictionary) -> int:
	return (_progression(payload).get("completed_assignments", {}) as Dictionary).size()


static func assignment_rows(payload: Dictionary) -> Array[Dictionary]:
	var done: Dictionary = _progression(payload).get("completed_assignments", {}) as Dictionary
	var out: Array[Dictionary] = []
	for a_id: StringName in AssignmentCatalog.ORDERED_IDS:
		var d: Dictionary = AssignmentCatalog.get_definition(a_id)
		out.append({
			"id": a_id,
			"title": str(d.get("title", "")),
			"client": str(d.get("client", "")),
			"summary": str(d.get("summary", "")),
			"credits": int(d.get("reward_credits", 0)),
			"reputation": int(d.get("reward_reputation", 0)),
			"done": done.has(String(a_id)) or done.has(a_id),
		})
	return out


## Gear in catalogue order with ownership state from the save (starter kit when new).
static func gear_rows(payload: Dictionary) -> Array[Dictionary]:
	var prog: Dictionary = _progression(payload)
	var owned: Array = (prog.get("unlocked_items", []) as Array).duplicate()
	# The starter kit is always granted on load (ProgressionManager.apply_save_dict).
	for s_id: StringName in UpgradeCatalog.STARTER_UNLOCKED_IDS:
		if not owned.has(String(s_id)):
			owned.append(String(s_id))
	var equipped: Array = [
		str(prog.get("equipped_body_id", "body_harrier_m1")), str(prog.get("equipped_lens_id", "harrier_100_400")),
		str(prog.get("equipped_stabilizer_id", "")), str(prog.get("equipped_call_id", "")),
		str(prog.get("active_guide_tier", "guide_tier_1"))]
	var out: Array[Dictionary] = []
	for item_id: StringName in UpgradeCatalog.ORDERED_ITEM_IDS:
		var it: Dictionary = UpgradeCatalog.get_item(item_id)
		var min_rep: int = int(it.get("min_reputation", 0))
		out.append({
			"id": item_id,
			"name": str(it.get("name", "")),
			"category": String(it.get("category", &"")),
			"description": str(it.get("description", "")),
			"cost": int(it.get("cost_credits", 0)),
			"rank": UpgradeCatalog.compute_rank_title(min_rep),
			"owned": owned.has(String(item_id)) or owned.has(item_id),
			"equipped": equipped.has(String(item_id)),
		})
	return out


static func owned_gear_count(payload: Dictionary) -> int:
	var n: int = 0
	for g: Dictionary in gear_rows(payload):
		if bool(g["owned"]):
			n += 1
	return n


## "2h ago" style age of an ISO timestamp (UTC, as written by the save system).
static func time_ago(iso: String, now_unix: int) -> String:
	if iso.is_empty():
		return ""
	var then: int = int(Time.get_unix_time_from_datetime_string(iso))
	var d: int = maxi(now_unix - then, 0)
	if d < 90:
		return "just now"
	if d < 3600:
		return "%d min ago" % (d / 60)
	if d < 86400:
		return "%dh ago" % (d / 3600)
	var days: int = d / 86400
	return "yesterday" if days == 1 else "%d days ago" % days


static func now_unix() -> int:
	return int(Time.get_unix_time_from_system())


## Continue subtitle: "Mirror Lake Shore · 2h ago".
static func continue_note(card: Dictionary, now: int) -> String:
	if card.is_empty():
		return "No expedition yet"
	var ago: String = time_ago(str(card.get("saved_at_iso", "")), now)
	return str(card.get("location", "")) + ("" if ago.is_empty() else "  ·  " + ago)


## Menu status line: "CENTRAL RANGER CAMP · 06:30 · DAWN · CLEAR".
static func status_line(card: Dictionary) -> String:
	if card.is_empty():
		return "CENTRAL RANGER CAMP  ·  06:30  ·  DAWN  ·  CLEAR"
	return "%s  ·  %s  ·  %s  ·  %s" % [
		str(card.get("location", "")).to_upper(), str(card.get("clock", "")),
		str(card.get("phase", "")).replace("_", " ").to_upper(), str(card.get("weather", "clear")).to_upper()]


## Polaroid caption: "500mm · f/4 · 1/800s · ISO 400" from a gallery record.
static func polaroid_exif(rec: Dictionary) -> String:
	if rec.is_empty():
		return ""
	var f: float = float(rec.get("aperture_f", 0.0))
	var f_txt: String = ("%d" % roundi(f)) if is_equal_approx(f, roundf(f)) else ("%.1f" % f)
	var shutter: String = str(rec.get("shutter_label", ""))
	if shutter.is_empty():
		var s: float = float(rec.get("shutter_s", 0.0))
		shutter = ("1/%d" % roundi(1.0 / s)) if s > 0.0 and s < 1.0 else ("%.1f" % s)
	if not shutter.ends_with("s"):
		shutter += "s"
	return "%dmm  ·  f/%s  ·  %s  ·  ISO %d" % [roundi(float(rec.get("focal_mm", 0.0))), f_txt, shutter, int(rec.get("iso", 0))]


static func species_name(rec: Dictionary) -> String:
	var subject: Dictionary = rec.get("subject", {}) as Dictionary
	var sp: StringName = StringName(str(subject.get("species_id", "")))
	if sp == &"":
		return "Landscape"
	return str(SpeciesCatalog.get_spec(sp).get("common_name", String(sp).replace("_", " ").capitalize()))


static func _progression(payload: Dictionary) -> Dictionary:
	return payload.get("progression", {}) as Dictionary


static func _guide_entries(payload: Dictionary) -> Dictionary:
	return (_progression(payload).get("field_guide", {}) as Dictionary).get("entries", {}) as Dictionary
