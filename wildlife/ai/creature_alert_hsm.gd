class_name CreatureAlertHsm
extends LimboHSM
## 5-state Hierarchical State Machine (`Calm` -> `Curious` -> `Suspicious` ->
## `Alert` -> `Flee`) built on `LimboHSM` (`wildlife/ai/`, PLAN.md §4.1, §23).

const STATE_CALM: StringName = &"calm"
const STATE_CURIOUS: StringName = &"curious"
const STATE_SUSPICIOUS: StringName = &"suspicious"
const STATE_ALERT: StringName = &"alert"
const STATE_FLEE: StringName = &"flee"

var current_alert_id: StringName = STATE_CALM
var flee_commitment_sec: float = 0.0

var _s_calm: LimboState
var _s_curious: LimboState
var _s_suspicious: LimboState
var _s_alert: LimboState
var _s_flee: LimboState


func setup_for_creature(owner_creature: Node3D) -> void:
	update_mode = LimboHSM.MANUAL
	_s_calm = LimboState.new().named("Calm")
	_s_curious = LimboState.new().named("Curious")
	_s_suspicious = LimboState.new().named("Suspicious")
	_s_alert = LimboState.new().named("Alert")
	_s_flee = LimboState.new().named("Flee")

	add_child(_s_calm)
	add_child(_s_curious)
	add_child(_s_suspicious)
	add_child(_s_alert)
	add_child(_s_flee)
	initial_state = _s_calm

	# Escalation & de-escalation event wiring across all 5 states
	add_transition(ANYSTATE, _s_flee, &"to_flee")
	add_transition(ANYSTATE, _s_alert, &"to_alert")
	add_transition(ANYSTATE, _s_suspicious, &"to_suspicious")
	add_transition(ANYSTATE, _s_curious, &"to_curious")
	add_transition(ANYSTATE, _s_calm, &"to_calm")

	initialize(owner_creature)
	set_active(true)
	current_alert_id = STATE_CALM


func evaluate_alert_transitions(
	delta: float,
	alertness: float,
	species: SpeciesResource,
	creature_instance_id: int,
	world_pos: Vector3
) -> StringName:
	if species == null:
		return current_alert_id

	if current_alert_id == STATE_FLEE:
		flee_commitment_sec = maxf(0.0, flee_commitment_sec - delta)

	var desired: StringName = _compute_target_state(alertness, species)
	if desired != current_alert_id:
		var prev_id: StringName = current_alert_id
		dispatch(_event_for_state(desired))
		update(delta)
		current_alert_id = _read_active_id()
		if current_alert_id == STATE_FLEE and prev_id != STATE_FLEE:
			flee_commitment_sec = 3.2
		if current_alert_id != prev_id:
			Signals.wildlife_alerted.emit(
				creature_instance_id,
				species.species_id,
				current_alert_id,
				world_pos
			)
	else:
		update(delta)
	return current_alert_id


func force_flee(species: SpeciesResource, creature_instance_id: int, world_pos: Vector3) -> void:
	flee_commitment_sec = 3.5
	if current_alert_id != STATE_FLEE:
		dispatch(&"to_flee")
		update(0.016)
		current_alert_id = STATE_FLEE
		if species != null:
			Signals.wildlife_alerted.emit(creature_instance_id, species.species_id, STATE_FLEE, world_pos)
		var owner_node: Node = get_parent()
		if owner_node != null and owner_node.has_method(&"on_enter_flee"):
			owner_node.call(&"on_enter_flee")


func _compute_target_state(a: float, sp: SpeciesResource) -> StringName:
	if current_alert_id == STATE_FLEE and (flee_commitment_sec > 0.0 or a >= sp.alert_threshold):
		return STATE_FLEE
	var down_pad: float = 0.05
	if a >= sp.flee_threshold:
		return STATE_FLEE
	if a >= sp.alert_threshold or (current_alert_id == STATE_ALERT and a >= sp.alert_threshold - down_pad):
		return STATE_ALERT
	if a >= sp.suspicious_threshold or (current_alert_id == STATE_SUSPICIOUS and a >= sp.suspicious_threshold - down_pad):
		return STATE_SUSPICIOUS
	if a >= sp.curious_threshold or (current_alert_id == STATE_CURIOUS and a >= sp.curious_threshold - down_pad):
		return STATE_CURIOUS
	return STATE_CALM


func _event_for_state(state_id: StringName) -> StringName:
	match state_id:
		STATE_FLEE:
			return &"to_flee"
		STATE_ALERT:
			return &"to_alert"
		STATE_SUSPICIOUS:
			return &"to_suspicious"
		STATE_CURIOUS:
			return &"to_curious"
		_:
			return &"to_calm"


func _read_active_id() -> StringName:
	var st: LimboState = get_active_state()
	if st == null:
		return STATE_CALM
	return StringName(st.name.to_lower())
