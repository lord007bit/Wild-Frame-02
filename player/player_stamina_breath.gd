class_name PlayerStaminaBreath
extends Node
## Manages sprint stamina, exhaustion hysteresis, and ~4s breath-hold steadiness
## for long-lens / binocular aiming (PLAN.md §3.1, §18).

var current_stamina: float = 100.0
var is_exhausted: bool = false

var breath_remaining_sec: float = 4.0
var is_holding_breath: bool = false
var _breath_locked_until_recovered: bool = false
var _last_emitted_stamina: float = -1.0


func setup(config: PlayerMovementConfig) -> void:
	current_stamina = config.max_stamina
	is_exhausted = false
	breath_remaining_sec = config.breath_hold_max_sec
	is_holding_breath = false
	_breath_locked_until_recovered = false
	_emit_stamina(config, true)


func can_sprint() -> bool:
	if not AppConfig.stamina_enabled:
		return true
	return not is_exhausted and current_stamina > 0.0


func tick(
	delta: float,
	state_id: StringName,
	horizontal_speed: float,
	wants_hold_breath: bool,
	optics_active: bool,
	config: PlayerMovementConfig
) -> void:
	_tick_stamina(delta, state_id, horizontal_speed, config)
	_tick_breath(delta, wants_hold_breath, optics_active, config)


func compute_sway_angles_deg(
	time_sec: float,
	focal_equiv_mm: float,
	tripod_deployed: bool,
	config: PlayerMovementConfig
) -> Vector2:
	if AppConfig.reduced_motion:
		return Vector2.ZERO
	if tripod_deployed:
		return Vector2.ZERO

	var stamina_ratio: float = clampf(current_stamina / maxf(config.max_stamina, 1.0), 0.0, 1.0)
	var fatigue_mult: float = lerpf(config.exhausted_sway_multiplier, 1.0, stamina_ratio)
	var breath_mult: float = config.breath_hold_sway_multiplier if is_holding_breath else 1.0
	var lens_mult: float = clampf(focal_equiv_mm / 50.0, 0.65, 4.5)
	var amp: float = config.base_sway_deg * fatigue_mult * breath_mult * lens_mult * AppConfig.handheld_sway_scale

	# Organic two-harmonic Lissajous breathing curve
	var pitch_sway: float = sin(time_sec * 1.45) * amp + sin(time_sec * 2.95) * (amp * 0.25)
	var yaw_sway: float = cos(time_sec * 0.92) * (amp * 0.72) + sin(time_sec * 2.10) * (amp * 0.20)
	return Vector2(pitch_sway, yaw_sway)


func _tick_stamina(
	delta: float,
	state_id: StringName,
	horizontal_speed: float,
	config: PlayerMovementConfig
) -> void:
	if not AppConfig.stamina_enabled:
		current_stamina = config.max_stamina
		is_exhausted = false
		_emit_stamina(config, false)
		return

	if state_id == PlayerStateMachine.STATE_SPRINT and horizontal_speed > 2.5:
		current_stamina = maxf(0.0, current_stamina - config.sprint_drain_per_sec * delta)
		if current_stamina <= 0.05:
			current_stamina = 0.0
			is_exhausted = true
	else:
		var rec_rate: float = config.recover_walk_per_sec
		if horizontal_speed < 0.2:
			rec_rate = config.recover_idle_per_sec
		elif state_id == PlayerStateMachine.STATE_CROUCH:
			rec_rate = config.recover_crouch_per_sec
		current_stamina = minf(config.max_stamina, current_stamina + rec_rate * delta)
		if is_exhausted and current_stamina >= config.exhaustion_recover_threshold:
			is_exhausted = false

	_emit_stamina(config, false)


func _tick_breath(
	delta: float,
	wants_hold_breath: bool,
	optics_active: bool,
	config: PlayerMovementConfig
) -> void:
	var prev_holding: bool = is_holding_breath
	var can_start: bool = not _breath_locked_until_recovered and breath_remaining_sec > 0.35 and not is_exhausted

	if wants_hold_breath and optics_active and (is_holding_breath or can_start):
		is_holding_breath = true
		breath_remaining_sec = maxf(0.0, breath_remaining_sec - delta)
		if breath_remaining_sec <= 0.01:
			breath_remaining_sec = 0.0
			is_holding_breath = false
			_breath_locked_until_recovered = true
	else:
		is_holding_breath = false
		breath_remaining_sec = minf(
			config.breath_hold_max_sec,
			breath_remaining_sec + config.breath_recover_per_sec * delta
		)
		if _breath_locked_until_recovered and breath_remaining_sec >= config.breath_hold_max_sec * 0.45:
			_breath_locked_until_recovered = false

	var ratio: float = clampf(breath_remaining_sec / maxf(config.breath_hold_max_sec, 0.1), 0.0, 1.0)
	if prev_holding != is_holding_breath or is_holding_breath:
		Signals.breath_hold_changed.emit(is_holding_breath, ratio)


func _emit_stamina(config: PlayerMovementConfig, force: bool) -> void:
	if force or absf(current_stamina - _last_emitted_stamina) >= 0.25:
		_last_emitted_stamina = current_stamina
		Signals.player_stamina_changed.emit(current_stamina, config.max_stamina, is_exhausted)
