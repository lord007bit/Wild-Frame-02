class_name PlayerStateMachine
extends RefCounted
## Deterministic first-person locomotion & optics state machine (PLAN.md §3.1, §23).
## States: idle, walk, sprint, crouch, careful, air, photo, binoculars.

const STATE_IDLE: StringName = &"idle"
const STATE_WALK: StringName = &"walk"
const STATE_SPRINT: StringName = &"sprint"
const STATE_CROUCH: StringName = &"crouch"
const STATE_CAREFUL: StringName = &"careful"
const STATE_AIR: StringName = &"air"
const STATE_PHOTO: StringName = &"photo"
const STATE_BINOCULARS: StringName = &"binoculars"

var current_state: StringName = STATE_IDLE
var previous_state: StringName = STATE_IDLE


func transition_to(next_state: StringName) -> bool:
	if next_state == current_state:
		return false
	previous_state = current_state
	current_state = next_state
	Signals.player_state_changed.emit(previous_state, current_state)
	return true


func evaluate_next_state(
	is_grounded: bool,
	move_intent: Vector2,
	wants_sprint: bool,
	is_crouched: bool,
	wants_careful: bool,
	can_sprint: bool,
	raised_equipment: StringName
) -> StringName:
	if not is_grounded:
		return STATE_AIR
	if raised_equipment == &"camera":
		return STATE_PHOTO
	if raised_equipment == &"binoculars":
		return STATE_BINOCULARS
	if is_crouched:
		return STATE_CROUCH
	if move_intent.length() < 0.06:
		return STATE_IDLE
	if wants_careful:
		return STATE_CAREFUL
	# Require predominantly forward motion (-Y in input vector) to sprint
	if wants_sprint and can_sprint and move_intent.y < -0.25:
		return STATE_SPRINT
	return STATE_WALK


func target_speed_for_state(
	state_id: StringName,
	is_crouched: bool,
	move_len: float,
	config: PlayerMovementConfig
) -> float:
	if move_len < 0.06:
		return 0.0
	var clamped_len: float = clampf(move_len, 0.0, 1.0)
	if state_id == STATE_PHOTO:
		var base_photo: float = config.crouch_speed * 0.85 if is_crouched else config.photo_move_speed
		return base_photo * clamped_len
	if state_id == STATE_BINOCULARS:
		var base_bino: float = config.crouch_speed * 0.90 if is_crouched else config.binoculars_move_speed
		return base_bino * clamped_len
	if is_crouched or state_id == STATE_CROUCH:
		return config.crouch_speed * clamped_len
	if state_id == STATE_CAREFUL:
		return config.careful_speed * clamped_len
	if state_id == STATE_SPRINT:
		return config.sprint_speed * clamped_len
	return config.walk_speed * clamped_len


func gait_id_for_step(state_id: StringName, is_crouched: bool) -> StringName:
	if is_crouched or state_id == STATE_CROUCH:
		return STATE_CROUCH
	if state_id == STATE_CAREFUL or state_id == STATE_PHOTO or state_id == STATE_BINOCULARS:
		return STATE_CAREFUL
	if state_id == STATE_SPRINT:
		return STATE_SPRINT
	return STATE_WALK


func base_step_loudness(
	state_id: StringName,
	is_crouched: bool,
	config: PlayerMovementConfig
) -> float:
	if is_crouched or state_id == STATE_CROUCH:
		return config.noise_crouch
	if state_id == STATE_CAREFUL or state_id == STATE_PHOTO or state_id == STATE_BINOCULARS:
		return config.noise_careful
	if state_id == STATE_SPRINT:
		return config.noise_sprint
	return config.noise_walk


func stride_meters_for_state(
	state_id: StringName,
	is_crouched: bool,
	config: PlayerMovementConfig
) -> float:
	if is_crouched or state_id == STATE_CROUCH:
		return config.stride_crouch_m
	if state_id == STATE_CAREFUL or state_id == STATE_PHOTO or state_id == STATE_BINOCULARS:
		return config.stride_careful_m
	if state_id == STATE_SPRINT:
		return config.stride_sprint_m
	return config.stride_walk_m
