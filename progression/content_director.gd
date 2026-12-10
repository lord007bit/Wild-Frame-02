class_name ContentDirector
extends Node
## Stage 8 content loop (`res://progression/`, PLAN.md §13 Stage 8):
## - Rare individuals (`RareEncounterCatalog`): rolled at most once per day phase per
##   encounter on the deterministic `content` stream, spawned through the wildlife
##   manager with a scaled visual rig, and rewarded once when photographed well.
## - Reserve secrets (`SecretCatalog`): sensory hint at 85 m, discovery at 16 m,
##   one-off reward and a Field Guide journal entry.
## Talks to other systems through `Signals` and the injected manager references.

const SECRET_TICK_SEC: float = 0.5

var progression: ProgressionManager
var wildlife_manager: WildlifeSpawnManager
var auto_tick: bool = true

var discovered_secrets: Array[StringName] = []
var hinted_secrets: Array[StringName] = []
var photographed_rare: Array[StringName] = []
var rolled_phase_keys: Array[String] = []
var active_encounter_id: StringName = &""
var active_creatures: Array[Creature] = []

var _player_pos: Vector3 = Vector3.ZERO
var _encounter_accum: float = 0.0
var _secret_accum: float = 0.0


func _ready() -> void:
	Signals.player_heading_changed.connect(_on_player_heading_changed)
	Signals.photo_evaluated.connect(_on_photo_evaluated)


func _exit_tree() -> void:
	if Signals.player_heading_changed.is_connected(_on_player_heading_changed):
		Signals.player_heading_changed.disconnect(_on_player_heading_changed)
	if Signals.photo_evaluated.is_connected(_on_photo_evaluated):
		Signals.photo_evaluated.disconnect(_on_photo_evaluated)


func _process(delta: float) -> void:
	if not auto_tick:
		return
	_secret_accum += delta
	if _secret_accum >= SECRET_TICK_SEC:
		_secret_accum = 0.0
		tick_secrets()
	_encounter_accum += delta
	if _encounter_accum >= RareEncounterCatalog.CHECK_INTERVAL_SEC:
		_encounter_accum = 0.0
		tick_encounters()


func set_player_position(world_pos: Vector3) -> void:
	_player_pos = world_pos


# --- Secrets -----------------------------------------------------------------------

func tick_secrets() -> void:
	var near: Dictionary = SecretCatalog.nearest_undiscovered(Vector2(_player_pos.x, _player_pos.z), discovered_secrets)
	var sid: StringName = near["id"] as StringName
	if sid == &"":
		return
	var d: float = float(near["distance_m"])
	if d <= SecretCatalog.DISCOVER_RADIUS_M:
		discover_secret(sid)
	elif d <= SecretCatalog.HINT_RADIUS_M and not hinted_secrets.has(sid):
		hinted_secrets.append(sid)
		Signals.hud_toast_requested.emit(str(SecretCatalog.get_definition(sid)["hint"]))


func discover_secret(sid: StringName) -> void:
	if discovered_secrets.has(sid) or not SecretCatalog.has_secret(sid):
		return
	discovered_secrets.append(sid)
	var def: Dictionary = SecretCatalog.get_definition(sid)
	var xz: Vector2 = def["xz"] as Vector2
	Signals.secret_discovered.emit(sid, str(def["display_name"]), Vector3(xz.x, 0.0, xz.y))
	Signals.ui_feedback_requested.emit(&"discovery")
	# One combined toast: the HUD shows a single line, so a second toast would hide the note.
	Signals.hud_toast_requested.emit("Secret found: %s — %s  ·  +%d CR  +%d REP" % [
		str(def["display_name"]), str(def["note"]), int(def["reward_credits"]), int(def["reward_reputation"])
	])
	if progression != null:
		progression.field_guide.record_journal_note("Secret", str(def["display_name"]), str(def["note"]), GameClock.hour_24)
		progression.award_bonus(int(def["reward_credits"]), int(def["reward_reputation"]))


# --- Rare encounters ---------------------------------------------------------------

func tick_encounters() -> void:
	var phase_id: StringName = GameClock.get_phase()
	var weather_id: StringName = GameClock.weather_id
	if active_encounter_id != &"":
		_maybe_end_active(phase_id, weather_id)
		return
	var eligible: Array[StringName] = RareEncounterCatalog.eligible_ids(
		phase_id, weather_id, Vector2(_player_pos.x, _player_pos.z), photographed_rare
	)
	var rng: RandomNumberGenerator = DeterministicRng.stream(&"content")
	for eid: StringName in eligible:
		var key: String = "%d:%s:%s" % [GameClock.day_index, String(phase_id), String(eid)]
		if rolled_phase_keys.has(key):
			continue
		rolled_phase_keys.append(key)
		if rng.randf() <= float(RareEncounterCatalog.get_definition(eid)["chance"]):
			start_encounter(eid)
			return


func start_encounter(eid: StringName) -> bool:
	if wildlife_manager == null or not RareEncounterCatalog.has_encounter(eid) or active_encounter_id != &"":
		return false
	var def: Dictionary = RareEncounterCatalog.get_definition(eid)
	var anchor: Vector2 = RareEncounterCatalog.anchor_xz(eid)
	var group_seed: int = absi(hash("%s:%d" % [String(eid), GameClock.day_index]))
	var spawned: Array[Creature] = wildlife_manager.spawn_species_group(
		def["species_id"] as StringName, anchor, int(def["count"]), group_seed
	)
	if spawned.is_empty():
		return false
	for c: Creature in spawned:
		c.set_visual_scale(float(def["visual_scale"]))
		c.set_meta(&"rare_encounter_id", eid)
	active_encounter_id = eid
	active_creatures = spawned
	var pos3: Vector3 = spawned[0].global_position if spawned[0].is_inside_tree() else Vector3(anchor.x, 0.0, anchor.y)
	Signals.rare_encounter_started.emit(eid, str(def["display_name"]), pos3)
	if progression != null and bool(progression.get_field_modifiers().get("rare_hints", false)):
		Signals.hud_toast_requested.emit("Ranger radio: %s" % str(def["hint"]))
	return true


func end_active_encounter() -> void:
	if wildlife_manager != null:
		wildlife_manager.despawn_creatures(active_creatures)
	active_creatures.clear()
	active_encounter_id = &""


func _maybe_end_active(phase_id: StringName, weather_id: StringName) -> void:
	var alive: bool = false
	for c: Creature in active_creatures:
		if is_instance_valid(c):
			alive = true
			break
	var far: bool = Vector2(_player_pos.x, _player_pos.z).distance_to(
		RareEncounterCatalog.anchor_xz(active_encounter_id)
	) > RareEncounterCatalog.DESPAWN_DISTANCE_M
	if not alive or far or not RareEncounterCatalog.conditions_met(active_encounter_id, phase_id, weather_id):
		end_active_encounter()


## True when `record` is a qualifying frame of the active rare individual (pure check).
func photo_matches_active(record: PhotoRecord) -> bool:
	if active_encounter_id == &"" or record == null or record.subject == null or not record.subject.has_subject:
		return false
	var def: Dictionary = RareEncounterCatalog.get_definition(active_encounter_id)
	if record.subject.species_id != (def["species_id"] as StringName):
		return false
	if record.total_score < RareEncounterCatalog.PHOTO_MIN_SCORE:
		return false
	for c: Creature in active_creatures:
		if is_instance_valid(c) and c.global_position.distance_to(record.world_position) <= RareEncounterCatalog.PHOTO_MATCH_RADIUS_M:
			return true
	return false


func _on_photo_evaluated(photo_res: Resource) -> void:
	var record: PhotoRecord = photo_res as PhotoRecord
	if not photo_matches_active(record) or photographed_rare.has(active_encounter_id):
		return
	var eid: StringName = active_encounter_id
	var def: Dictionary = RareEncounterCatalog.get_definition(eid)
	photographed_rare.append(eid)
	Signals.rare_encounter_photographed.emit(eid, record.photo_id)
	Signals.ui_feedback_requested.emit(&"rare_discovery")
	if progression != null:
		progression.field_guide.record_journal_note(
			"Rare", String(def["species_id"]),
			"Photographed %s (score %d)" % [str(def["display_name"]), roundi(record.total_score)], GameClock.hour_24
		)
		progression.award_bonus(int(def["reward_credits"]), int(def["reward_reputation"]), "Rare individual: %s" % str(def["display_name"]))


func _on_player_heading_changed(_yaw_deg: float, world_pos: Vector3) -> void:
	_player_pos = world_pos


# --- Save ---------------------------------------------------------------------------

func to_save_dict() -> Dictionary:
	return {
		"expedition_day": GameClock.day_index,
		"discovered_secrets": _to_strings(discovered_secrets),
		"photographed_rare": _to_strings(photographed_rare),
		"rolled_phase_keys": rolled_phase_keys.duplicate(),
	}


func apply_save_dict(d: Dictionary) -> void:
	end_active_encounter()
	discovered_secrets = _to_names(d.get("discovered_secrets", []) as Array, true)
	photographed_rare = _to_names(d.get("photographed_rare", []) as Array, false)
	hinted_secrets = discovered_secrets.duplicate()
	rolled_phase_keys.clear()
	for k_v: Variant in d.get("rolled_phase_keys", []) as Array:
		rolled_phase_keys.append(str(k_v))
	GameClock.day_index = maxi(1, int(d.get("expedition_day", 1)))


static func _to_strings(ids: Array[StringName]) -> Array[String]:
	var out: Array[String] = []
	for id: StringName in ids:
		out.append(String(id))
	return out


static func _to_names(raw: Array, secrets: bool) -> Array[StringName]:
	var out: Array[StringName] = []
	for v: Variant in raw:
		var id := StringName(str(v))
		var known: bool = SecretCatalog.has_secret(id) if secrets else RareEncounterCatalog.has_encounter(id)
		if known and not out.has(id):
			out.append(id)
	return out
