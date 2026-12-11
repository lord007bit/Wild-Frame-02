class_name ProgressionManager
extends Node
## Stage 5 gameplay loop orchestrator (`res://progression/`, PLAN.md §6, §7, §11.1, §23):
## - Auto-updates `FieldGuideState` from photos, binocular IDs, and world tracking clues.
## - Evaluates active photography contracts (`AssignmentCatalog`), stamps completions,
##   and awards conservation `credits` + `reputation` without RNG/lootboxes or soft-locks.
## - Manages gear unlocks & equipped loadout (`UpgradeCatalog`), portable blind deployment
##   (`[P]`), and acoustic wildlife calls (`[K]`).

const STARTING_CREDITS: int = 120

## Pop-up blind: pitched this far ahead of the player, door facing back toward them.
const BLIND_PITCH_DISTANCE_M: float = 1.9
## `P` packs the blind only when standing near it; walking/driving this far away
## recovers it automatically (it never vanishes from under a nearby player).
const BLIND_PACK_REACH_M: float = 6.0
const BLIND_AUTO_RECOVER_M: float = 150.0

var field_guide: FieldGuideState = FieldGuideState.new()
var credits: int = STARTING_CREDITS
var reputation: int = 0

var unlocked_items: Array[StringName] = []
var equipped_body_id: StringName = &"body_harrier_m1"
var equipped_lens_id: StringName = &"harrier_100_400"
var equipped_stabilizer_id: StringName = &"stab_carbon_tripod"
var equipped_call_id: StringName = &""
var active_guide_tier: StringName = &"guide_tier_1"

var completed_assignments: Dictionary = {} # StringName -> Dictionary {photo_id, score, timestamp}
var visited_biomes: Array[StringName] = []
var total_photos_evaluated: int = 0
var total_distance_walked_m: float = 0.0

var is_portable_blind_deployed: bool = false
var portable_blind_world_pos: Vector3 = Vector3.ZERO

var _player_world_pos: Vector3 = Vector3(0.0, 14.0, 14.0)
var _player_heading_deg: float = 0.0
var _has_prev_pos: bool = false
var _player_seat_kind: StringName = &""


func _ready() -> void:
	reset_progression_state()
	_connect_signals()


func _exit_tree() -> void:
	_disconnect_signals()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"deploy_portable_blind"):
		if request_portable_blind_toggle():
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"use_wildlife_call"):
		if trigger_equipped_wildlife_call(_player_world_pos):
			get_viewport().set_input_as_handled()


func reset_progression_state() -> void:
	field_guide.reset_to_undiscovered()
	credits = STARTING_CREDITS
	reputation = 0
	unlocked_items.clear()
	for starter_id: StringName in UpgradeCatalog.STARTER_UNLOCKED_IDS:
		unlocked_items.append(starter_id)
	equipped_body_id = &"body_harrier_m1"
	equipped_lens_id = &"harrier_100_400"
	equipped_stabilizer_id = &"stab_carbon_tripod"
	equipped_call_id = &""
	active_guide_tier = &"guide_tier_1"
	completed_assignments.clear()
	visited_biomes.clear()
	total_photos_evaluated = 0
	total_distance_walked_m = 0.0
	is_portable_blind_deployed = false
	portable_blind_world_pos = Vector3.ZERO
	_has_prev_pos = false
	Signals.field_modifiers_changed.emit(get_field_modifiers())


## Stage 8: one-off rewards (secrets, rare individuals). Toast only when `reason` is set.
func award_bonus(bonus_credits: int, bonus_reputation: int, reason: String = "") -> void:
	var prev_rank: String = get_rank_title()
	credits += maxi(0, bonus_credits)
	reputation += maxi(0, bonus_reputation)
	Signals.economy_changed.emit(credits, reputation, get_rank_title())
	if not reason.is_empty():
		Signals.hud_toast_requested.emit("%s  ·  +%d CR  +%d REP" % [reason, bonus_credits, bonus_reputation])
	if get_rank_title() != prev_rank:
		Signals.hud_toast_requested.emit("New rank: %s" % get_rank_title())


## Stage 8: passive fieldcraft / guide-tier modifiers from owned gear.
func get_field_modifiers() -> Dictionary:
	return UpgradeCatalog.compute_field_modifiers(unlocked_items, active_guide_tier)


func get_rank_title() -> String:
	return UpgradeCatalog.compute_rank_title(reputation)


func is_item_unlocked(item_id: StringName) -> bool:
	return unlocked_items.has(item_id)


func is_assignment_completed(assignment_id: StringName) -> bool:
	return completed_assignments.has(assignment_id)


func get_unlocked_lens_ids() -> Array[StringName]:
	var lenses: Array[StringName] = []
	for item_id: StringName in unlocked_items:
		var def: Dictionary = UpgradeCatalog.get_item(item_id)
		if def.get("category", &"") == &"lens":
			lenses.append(item_id)
	if lenses.is_empty():
		lenses.append(&"harrier_100_400")
	return lenses


func can_unlock_item(item_id: StringName) -> Dictionary:
	if not UpgradeCatalog.has_item(item_id):
		return {"ok": false, "reason": "Unknown gear item."}
	if is_item_unlocked(item_id):
		return {"ok": false, "reason": "Already unlocked."}
	var def: Dictionary = UpgradeCatalog.get_item(item_id)
	var cost: int = int(def["cost_credits"])
	var req_rep: int = int(def["min_reputation"])
	if reputation < req_rep:
		return {"ok": false, "reason": "Requires %d Reputation (have %d)." % [req_rep, reputation]}
	if credits < cost:
		return {"ok": false, "reason": "Requires %d Credits (have %d)." % [cost, credits]}
	return {"ok": true, "reason": "Ready to unlock."}


func unlock_item(item_id: StringName) -> bool:
	var check: Dictionary = can_unlock_item(item_id)
	if not bool(check["ok"]):
		return false
	var def: Dictionary = UpgradeCatalog.get_item(item_id)
	var cost: int = int(def["cost_credits"])
	var cat: StringName = def["category"] as StringName
	credits -= cost
	unlocked_items.append(item_id)
	Signals.gear_unlocked.emit(item_id, cat)
	Signals.economy_changed.emit(credits, reputation, get_rank_title())
	Signals.ui_feedback_requested.emit(&"discovery")
	equip_item(item_id)
	return true


func equip_item(item_id: StringName) -> bool:
	if not is_item_unlocked(item_id) or not UpgradeCatalog.has_item(item_id):
		return false
	var def: Dictionary = UpgradeCatalog.get_item(item_id)
	var cat: StringName = def["category"] as StringName
	match cat:
		&"body":
			equipped_body_id = item_id
		&"lens":
			equipped_lens_id = item_id
		&"stabilizer":
			equipped_stabilizer_id = item_id
		&"call":
			equipped_call_id = item_id
		&"guide_tier":
			active_guide_tier = item_id
		_:
			pass
	Signals.gear_equipped.emit(item_id, cat)
	Signals.ui_feedback_requested.emit(&"dial")
	if cat == UpgradeCatalog.CATEGORY_FIELDCRAFT or cat == &"guide_tier":
		Signals.field_modifiers_changed.emit(get_field_modifiers())
	return true


## Direct toggle at an explicit position (tests, scripted placement). The `P` key uses
## `request_portable_blind_toggle()`, which places the blind ahead of the player.
func toggle_portable_blind(world_pos: Vector3) -> bool:
	if not is_item_unlocked(&"tool_portable_blind"):
		Signals.hud_toast_requested.emit("Portable blind not yet unlocked in Field Gear [J]")
		return false
	if is_portable_blind_deployed:
		_pack_portable_blind(world_pos)
	else:
		_deploy_portable_blind(world_pos)
	return true


## `P`: pack the blind when standing near it, otherwise ask the world to pitch it
## `BLIND_PITCH_DISTANCE_M` ahead with its door toward the player.
func request_portable_blind_toggle() -> bool:
	if not is_item_unlocked(&"tool_portable_blind"):
		Signals.hud_toast_requested.emit("Portable blind not yet unlocked in Field Gear [J]")
		return false
	if _player_seat_kind == &"portable_blind":
		Signals.hud_toast_requested.emit("Step out of the blind first (E)")
		return true
	if is_portable_blind_deployed:
		var d: float = _player_world_pos.distance_to(portable_blind_world_pos)
		if d > BLIND_PACK_REACH_M:
			Signals.hud_toast_requested.emit("Walk back to your pop-up blind to pack it (%d m)" % roundi(d))
			return true
		_pack_portable_blind(portable_blind_world_pos)
		return true
	var h: float = deg_to_rad(_player_heading_deg)
	var fwd := Vector3(sin(h), 0.0, -cos(h))
	var center: Vector3 = _player_world_pos + fwd * BLIND_PITCH_DISTANCE_M
	var yaw: float = -h
	if Signals.portable_blind_deploy_requested.get_connections().is_empty():
		_deploy_portable_blind(center)
	else:
		Signals.portable_blind_deploy_requested.emit(center, yaw)
	return true


func _deploy_portable_blind(world_pos: Vector3) -> void:
	is_portable_blind_deployed = true
	portable_blind_world_pos = world_pos
	Signals.portable_blind_changed.emit(true, world_pos)
	Signals.noise_emitted.emit(world_pos, 0.18, &"portable_blind")
	Signals.ui_feedback_requested.emit(&"strap")
	Signals.hud_toast_requested.emit("Pop-up blind pitched · E at the door to sit inside · P nearby to pack")


func _pack_portable_blind(world_pos: Vector3) -> void:
	is_portable_blind_deployed = false
	Signals.portable_blind_changed.emit(false, world_pos)
	Signals.noise_emitted.emit(world_pos, 0.14, &"portable_blind")
	Signals.ui_feedback_requested.emit(&"strap")
	Signals.hud_toast_requested.emit("Pop-up blind packed")


func _on_portable_blind_placement_resolved(ok: bool, center: Vector3, _yaw: float, reason: String) -> void:
	if ok:
		_deploy_portable_blind(center)
	else:
		Signals.hud_toast_requested.emit(reason)


func _on_player_seat_changed(is_seated: bool, seat_kind: StringName) -> void:
	_player_seat_kind = seat_kind if is_seated else &""


func trigger_equipped_wildlife_call(world_pos: Vector3) -> bool:
	if equipped_call_id == &"" or not is_item_unlocked(equipped_call_id):
		# Still audible (#11): a plain hand whistle, which only draws attention (noise).
		Signals.wildlife_call_sounded.emit(&"hand_whistle", world_pos)
		Signals.noise_emitted.emit(world_pos, 0.32, &"hand_whistle")
		Signals.hud_toast_requested.emit("Hand whistle. Equip a wildlife call in Field Gear [J] to lure animals")
		return false
	var def: Dictionary = UpgradeCatalog.get_item(equipped_call_id)
	var target_grp: StringName = def.get("target_group", &"cervid") as StringName
	var rad_m: float = float(def.get("radius_m", 80.0))
	Signals.wildlife_call_used.emit(target_grp, world_pos, rad_m)
	Signals.wildlife_call_sounded.emit(equipped_call_id, world_pos)
	Signals.hud_toast_requested.emit("Sounded %s" % str(def.get("name", "wildlife call")))
	return true


func pin_photo_to_species(species_id: StringName, record: PhotoRecord) -> bool:
	if record == null:
		return false
	var ok: bool = field_guide.pin_photo_manually(
		species_id, record.photo_id, record.total_score, record.thumb_path
	)
	if ok:
		Signals.photo_pinned_to_guide.emit(species_id, record.photo_id)
		Signals.ui_feedback_requested.emit(&"pin")
	return ok


func process_evaluated_photo(record: PhotoRecord) -> Dictionary:
	if record == null:
		return {"credits_earned": 0, "reputation_earned": 0, "completed_assignments": []}
	total_photos_evaluated += 1
	var fg_res: Dictionary = field_guide.record_evaluated_photo(record)
	var earned_cr: int = 0
	var earned_rep: int = 0
	var newly_completed: Array[StringName] = []

	if bool(fg_res.get("valid", false)):
		var sp_id: StringName = fg_res["species_id"] as StringName
		var sp_res: SpeciesResource = SpeciesCatalog.create_species_resource(sp_id)
		var photo_cnt: int = int(fg_res["photo_count"])
		var best_sc: float = float(fg_res["best_score"])

		if bool(fg_res.get("newly_discovered", false)):
			earned_cr += sp_res.base_photo_credits
			earned_rep += 15
			Signals.species_discovered.emit(sp_id, &"photograph")
			Signals.ui_feedback_requested.emit(&"species_unlock")
			Signals.hud_toast_requested.emit("Field guide unlocked: %s" % sp_res.common_name)

		# Conservation research stipend (diminishes cleanly on repeat shots, never 0 for >=35 score so zero soft-locks!)
		if record.total_score >= 35.0 and record.disturbance_penalty <= 4.0:
			var repeat_div: float = 1.0 + float(maxi(0, photo_cnt - 1)) * 0.45
			var stipend: int = maxi(8, int(roundf((float(sp_res.base_photo_credits) * (record.total_score / 85.0)) / repeat_div)))
			earned_cr += stipend
			if bool(fg_res.get("new_best", false)):
				earned_rep += 5

		Signals.species_entry_updated.emit(sp_id, best_sc, photo_cnt)

		# Evaluate all incomplete assignments
		for asg_id: StringName in AssignmentCatalog.ORDERED_IDS:
			if completed_assignments.has(asg_id):
				continue
			var eval_d: Dictionary = AssignmentCatalog.evaluate_photo_against_assignment(asg_id, record)
			if bool(eval_d["matched"]):
				var adef: Dictionary = AssignmentCatalog.get_definition(asg_id)
				var r_cr: int = int(adef["reward_credits"])
				var r_rep: int = int(adef["reward_reputation"])
				completed_assignments[asg_id] = {
					"photo_id": String(record.photo_id),
					"score": snappedf(record.total_score, 0.1),
					"timestamp": record.timestamp_iso,
				}
				earned_cr += r_cr
				earned_rep += r_rep
				newly_completed.append(asg_id)
				Signals.assignment_updated.emit(asg_id, true)
				Signals.assignment_completed.emit(asg_id, r_cr, r_rep)
				Signals.ui_feedback_requested.emit(&"discovery")
				Signals.hud_toast_requested.emit(
					"Contract stamped: %s (+%d CR, +%d REP)" % [str(adef["title"]), r_cr, r_rep]
				)

	if earned_cr > 0 or earned_rep > 0:
		credits += earned_cr
		reputation += earned_rep
		Signals.economy_changed.emit(credits, reputation, get_rank_title())

	return {
		"credits_earned": earned_cr,
		"reputation_earned": earned_rep,
		"completed_assignments": newly_completed,
	}


func to_save_dict() -> Dictionary:
	var unlocked_str: Array[String] = []
	for id: StringName in unlocked_items:
		unlocked_str.append(String(id))
	var biomes_str: Array[String] = []
	for b: StringName in visited_biomes:
		biomes_str.append(String(b))
	var comp_out: Dictionary = {}
	for aid: StringName in completed_assignments.keys():
		comp_out[String(aid)] = (completed_assignments[aid] as Dictionary).duplicate(true)

	return {
		"credits": credits,
		"reputation": reputation,
		"unlocked_items": unlocked_str,
		"equipped_body_id": String(equipped_body_id),
		"equipped_lens_id": String(equipped_lens_id),
		"equipped_stabilizer_id": String(equipped_stabilizer_id),
		"equipped_call_id": String(equipped_call_id),
		"active_guide_tier": String(active_guide_tier),
		"completed_assignments": comp_out,
		"visited_biomes": biomes_str,
		"total_photos_evaluated": total_photos_evaluated,
		"total_distance_walked_m": snappedf(total_distance_walked_m, 0.1),
		"field_guide": field_guide.to_dict(),
	}


func apply_save_dict(d: Dictionary) -> void:
	reset_progression_state()
	credits = maxi(0, int(d.get("credits", STARTING_CREDITS)))
	reputation = maxi(0, int(d.get("reputation", 0)))

	unlocked_items.clear()
	for starter_id: StringName in UpgradeCatalog.STARTER_UNLOCKED_IDS:
		unlocked_items.append(starter_id)
	var saved_unl: Array = d.get("unlocked_items", []) as Array
	for u_v: Variant in saved_unl:
		var uid := StringName(str(u_v))
		if UpgradeCatalog.has_item(uid) and not unlocked_items.has(uid):
			unlocked_items.append(uid)

	equipped_body_id = StringName(str(d.get("equipped_body_id", "body_harrier_m1")))
	if not is_item_unlocked(equipped_body_id):
		equipped_body_id = &"body_harrier_m1"
	equipped_lens_id = StringName(str(d.get("equipped_lens_id", "harrier_100_400")))
	if not is_item_unlocked(equipped_lens_id):
		equipped_lens_id = &"harrier_100_400"
	equipped_stabilizer_id = StringName(str(d.get("equipped_stabilizer_id", "stab_carbon_tripod")))
	equipped_call_id = StringName(str(d.get("equipped_call_id", "")))
	if equipped_call_id != &"" and not is_item_unlocked(equipped_call_id):
		equipped_call_id = &""
	active_guide_tier = StringName(str(d.get("active_guide_tier", "guide_tier_1")))
	if not is_item_unlocked(active_guide_tier):
		active_guide_tier = &"guide_tier_1"

	completed_assignments.clear()
	var saved_comp: Dictionary = d.get("completed_assignments", {}) as Dictionary
	for k_v: Variant in saved_comp.keys():
		var aid := StringName(str(k_v))
		if AssignmentCatalog.has_assignment(aid) and saved_comp[k_v] is Dictionary:
			completed_assignments[aid] = (saved_comp[k_v] as Dictionary).duplicate(true)

	visited_biomes.clear()
	var saved_b: Array = d.get("visited_biomes", []) as Array
	for b_v: Variant in saved_b:
		visited_biomes.append(StringName(str(b_v)))

	total_photos_evaluated = int(d.get("total_photos_evaluated", 0))
	total_distance_walked_m = float(d.get("total_distance_walked_m", 0.0))
	field_guide.from_dict(d.get("field_guide", {}) as Dictionary)

	Signals.gear_equipped.emit(equipped_body_id, &"body")
	Signals.gear_equipped.emit(equipped_lens_id, &"lens")
	Signals.economy_changed.emit(credits, reputation, get_rank_title())
	Signals.field_modifiers_changed.emit(get_field_modifiers())


func _connect_signals() -> void:
	Signals.photo_evaluated.connect(_on_photo_evaluated)
	Signals.wildlife_observed.connect(_on_wildlife_observed)
	Signals.tracking_clue_inspected.connect(_on_tracking_clue_inspected)
	Signals.poi_discovered.connect(_on_poi_discovered)
	Signals.region_entered.connect(_on_region_entered)
	Signals.player_heading_changed.connect(_on_player_heading_changed)
	Signals.portable_blind_placement_resolved.connect(_on_portable_blind_placement_resolved)
	Signals.player_seat_changed.connect(_on_player_seat_changed)


func _disconnect_signals() -> void:
	if Signals.photo_evaluated.is_connected(_on_photo_evaluated):
		Signals.photo_evaluated.disconnect(_on_photo_evaluated)
	if Signals.wildlife_observed.is_connected(_on_wildlife_observed):
		Signals.wildlife_observed.disconnect(_on_wildlife_observed)
	if Signals.tracking_clue_inspected.is_connected(_on_tracking_clue_inspected):
		Signals.tracking_clue_inspected.disconnect(_on_tracking_clue_inspected)
	if Signals.poi_discovered.is_connected(_on_poi_discovered):
		Signals.poi_discovered.disconnect(_on_poi_discovered)
	if Signals.region_entered.is_connected(_on_region_entered):
		Signals.region_entered.disconnect(_on_region_entered)
	if Signals.player_heading_changed.is_connected(_on_player_heading_changed):
		Signals.player_heading_changed.disconnect(_on_player_heading_changed)
	if Signals.portable_blind_placement_resolved.is_connected(_on_portable_blind_placement_resolved):
		Signals.portable_blind_placement_resolved.disconnect(_on_portable_blind_placement_resolved)
	if Signals.player_seat_changed.is_connected(_on_player_seat_changed):
		Signals.player_seat_changed.disconnect(_on_player_seat_changed)


func _on_photo_evaluated(photo_res: Resource) -> void:
	var rec: PhotoRecord = photo_res as PhotoRecord
	if rec != null:
		process_evaluated_photo(rec)


func _on_wildlife_observed(species_id: StringName, behavior_tag: StringName, distance_m: float) -> void:
	var hr: float = GameClock.hour_24 if GameClock != null else 7.0
	var is_new: bool = field_guide.record_binocular_sighting(species_id, behavior_tag, distance_m, hr)
	if is_new:
		reputation += 10
		var sp_res: SpeciesResource = SpeciesCatalog.create_species_resource(species_id)
		Signals.species_discovered.emit(species_id, &"binoculars")
		Signals.economy_changed.emit(credits, reputation, get_rank_title())
		Signals.ui_feedback_requested.emit(&"species_unlock")
		Signals.hud_toast_requested.emit("Binocular ID logged: %s (+10 REP)" % sp_res.common_name)


func _on_tracking_clue_inspected(
	_clue_id: StringName,
	species_id: StringName,
	clue_kind: StringName,
	age_minutes: float,
	heading_xz: Vector2
) -> void:
	var hr: float = GameClock.hour_24 if GameClock != null else 7.0
	var is_new: bool = field_guide.record_tracking_clue(species_id, clue_kind, age_minutes, heading_xz, hr)
	var sp_res: SpeciesResource = SpeciesCatalog.create_species_resource(species_id)
	var bearing_txt: String = FieldGuideState.compass_label_from_xz(heading_xz)
	if is_new:
		reputation += 8
		Signals.species_discovered.emit(species_id, &"tracks")
		Signals.economy_changed.emit(credits, reputation, get_rank_title())
		Signals.ui_feedback_requested.emit(&"species_unlock")
	Signals.hud_toast_requested.emit(
		"%s %s · ~%.0f min old · Bearing %s" % [
			sp_res.common_name,
			String(clue_kind),
			age_minutes,
			bearing_txt,
		]
	)


func _on_poi_discovered(
	_poi_id: StringName,
	display_name: String,
	_icon_kind: StringName,
	_world_pos: Vector3
) -> void:
	credits += 25
	reputation += 10
	Signals.economy_changed.emit(credits, reputation, get_rank_title())
	Signals.hud_toast_requested.emit("Landmark charted: %s (+25 CR, +10 REP)" % display_name)


func _on_region_entered(region_id: StringName, _world_pos: Vector3) -> void:
	if not visited_biomes.has(region_id):
		visited_biomes.append(region_id)


func _on_player_heading_changed(yaw_deg: float, world_pos: Vector3) -> void:
	_player_heading_deg = yaw_deg
	if _has_prev_pos:
		var step_d: float = Vector2(_player_world_pos.x, _player_world_pos.z).distance_to(
			Vector2(world_pos.x, world_pos.z)
		)
		if step_d < 40.0:
			total_distance_walked_m += step_d
		if is_portable_blind_deployed and world_pos.distance_to(portable_blind_world_pos) > BLIND_AUTO_RECOVER_M:
			is_portable_blind_deployed = false
			Signals.portable_blind_changed.emit(false, portable_blind_world_pos)
			Signals.hud_toast_requested.emit("Pop-up blind left far behind: recovered to your pack")
	_player_world_pos = world_pos
	_has_prev_pos = true
