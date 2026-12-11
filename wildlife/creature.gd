class_name Creature
extends CharacterBody3D
## Autonomous wildlife agent combining `SpeciesResource` ecology, multi-modal
## `WildlifePerception` (sight/sound/wind + trust memory), 5-state `CreatureAlertHsm`
## (`LimboHSM`), and a `LimboAI` reactive + utility `BehaviorTree` (`BTPlayer`)
## (`wildlife/creature.gd`, PLAN.md §4, §8.3, §13 Stage 3, §20, §23).

@export var species: SpeciesResource
@export var auto_tick_in_physics: bool = true

var perception: WildlifePerception = WildlifePerception.new()
var alert_hsm: CreatureAlertHsm
var bt_player: BTPlayer

var hunger: float = 0.45
var thirst: float = 0.35
var fatigue: float = 0.20

var home_anchor: Vector3 = Vector3.ZERO
var water_target_xz: Vector2 = Vector2.ZERO
var roam_waypoint_xz: Vector2 = Vector2.ZERO
var velocity_xz: Vector2 = Vector2.ZERO
var heading_xz: Vector2 = Vector2(0.0, -1.0)
var current_behavior_tag: StringName = &"idle"
var is_airborne_flight: bool = false
var is_swimming: bool = false
var flight_altitude_m: float = 0.0
var behavior_transition_log: Array[StringName] = []

var height_sampler: Callable = Callable()
var neighbor_provider: Callable = Callable()

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _calm_cue_count: int = 0
var _visual_rig: Dictionary = {}
var _observer_pos: Vector3 = Vector3.ZERO
var _observer_valid: bool = false
var _observer_stance: StringName = &"idle"
var _observer_speed_mps: float = 0.0
var _is_initialized: bool = false
var _last_emitted_alert: StringName = &"calm"
var _vocal_cooldown_sec: float = 8.0
var _step_accum_m: float = 0.0
## Deterministic simulated AI clock + per-creature phase (replaces wall-clock/instance-id
## noise so identical seeds always replay identical behaviour).
var _sim_time_sec: float = 0.0
var _sway_phase: float = 0.0
## Playtest #28: smooth turn-away at water edges, feeler-ray obstacle avoidance and
## terrain-aligned body pitch/roll (visual rig only; the body stays upright).
var _avoid_dir_xz: Vector2 = Vector2.ZERO
var _avoid_timer: float = 0.0
var _feeler_dir_xz: Vector2 = Vector2.ZERO
var _feeler_hold_sec: float = 0.0
var _feeler_tick: int = 0
var _tilt_target: Vector2 = Vector2.ZERO
var _tilt: Vector2 = Vector2.ZERO
var _tilt_sample_accum_m: float = 999.0

const FEELER_SPREAD_RAD: float = 0.62
const FEELER_EVERY_TICKS: int = 3
const MAX_TILT_PITCH_RAD: float = 0.45
const MAX_TILT_ROLL_RAD: float = 0.3


func setup_creature(
	p_species: SpeciesResource,
	spawn_pos: Vector3,
	rng_seed: int,
	nearest_water_xz: Vector2 = Vector2(790.0, -980.0)
) -> void:
	species = p_species
	position = spawn_pos
	home_anchor = spawn_pos
	water_target_xz = nearest_water_xz
	_rng.seed = rng_seed
	_sway_phase = float(posmod(rng_seed, 97))
	hunger = _rng.randf_range(0.28, 0.68)
	thirst = _rng.randf_range(0.22, 0.64)
	fatigue = _rng.randf_range(0.12, 0.48)
	_vocal_cooldown_sec = _rng.randf_range(5.0, 19.0)
	var yaw: float = _rng.randf_range(0.0, TAU)
	heading_xz = Vector2(sin(yaw), cos(yaw))
	rotation.y = atan2(-heading_xz.x, -heading_xz.y)
	_pick_new_roam_waypoint()


func _ready() -> void:
	if species == null:
		species = SpeciesCatalog.create_species_resource(SpeciesCatalog.SPECIES_ROE_DEER)
	if home_anchor == Vector3.ZERO and position != Vector3.ZERO:
		home_anchor = position
	_configure_collision_and_meta()
	_build_visuals_and_ai()
	_is_initialized = true


func _exit_tree() -> void:
	_visual_rig.clear()
	height_sampler = Callable()
	neighbor_provider = Callable()


func _physics_process(delta: float) -> void:
	if auto_tick_in_physics and _is_initialized:
		step_ai(delta)


func set_observer_state(
	obs_pos: Vector3,
	is_valid: bool,
	stance_id: StringName = &"walk",
	speed_mps: float = 0.0
) -> void:
	_observer_pos = obs_pos
	_observer_valid = is_valid
	_observer_stance = stance_id
	_observer_speed_mps = speed_mps


func receive_noise_event(noise_pos: Vector3, loudness: float) -> float:
	var w_id: StringName = GameClock.weather_id if GameClock != null else &"clear"
	var w_int: float = GameClock.weather_intensity if GameClock != null else 0.0
	return perception.register_noise_event(
		global_position, noise_pos, loudness, species, w_id, w_int
	)


func receive_lure_call(call_pos: Vector3, is_overused: bool = false) -> bool:
	if species == null or alert_hsm == null:
		return false
	if is_overused:
		perception.last_stimulus_pos = call_pos
		perception.alertness = maxf(perception.alertness, species.flee_threshold + 0.05)
		alert_hsm.force_flee(species, get_instance_id(), global_position)
		return false
	if perception.alertness >= species.alert_threshold:
		return false
	perception.last_stimulus_pos = call_pos
	perception.has_stimulus = true
	perception.alertness = clampf(species.curious_threshold + 0.04, 0.05, species.suspicious_threshold - 0.03)
	var to_call := Vector2(call_pos.x - global_position.x, call_pos.z - global_position.z)
	if to_call.length() > 9.0:
		roam_waypoint_xz = Vector2(call_pos.x, call_pos.z) - to_call.normalized() * 9.0
	return true


func step_ai(delta: float) -> void:
	if not _is_initialized or species == null or delta <= 0.0:
		return

	_sim_time_sec += delta
	_advance_physiological_drives(delta)

	var phase_id: StringName = GameClock.get_phase() if GameClock != null else &"day"
	var w_id: StringName = GameClock.weather_id if GameClock != null else &"clear"
	var w_int: float = GameClock.weather_intensity if GameClock != null else 0.0
	var wind_dir: Vector2 = GameClock.wind_direction_xz if GameClock != null else Vector2(1.0, 0.0)
	var wind_spd: float = GameClock.wind_speed_mps if GameClock != null else 3.0
	var space_state: PhysicsDirectSpaceState3D = (
		get_world_3d().direct_space_state if is_inside_tree() and get_world_3d() != null else null
	)

	var alert_val: float = perception.evaluate_step(
		delta, global_position, heading_xz, _observer_pos, _observer_valid,
		_observer_stance, _observer_speed_mps, species, space_state,
		phase_id, w_id, w_int, wind_dir, wind_spd
	)
	var active_alert: StringName = alert_hsm.evaluate_alert_transitions(
		delta, alert_val, species, get_instance_id(), global_position
	)

	if bt_player != null and bt_player.blackboard != null:
		bt_player.blackboard.set_var(&"alert_state", active_alert)
		bt_player.blackboard.set_var(&"stimulus_pos", perception.last_stimulus_pos)
		bt_player.update(delta)

	_apply_kinematic_motion(delta)
	_tick_acoustic_emissions(delta, active_alert, phase_id)
	CreatureRigBuilder.animate_rig(
		_visual_rig, delta, velocity_xz.length(), current_behavior_tag, is_airborne_flight, is_swimming
	)


func on_enter_flee() -> void:
	perception.notify_spooked()
	_set_behavior_tag(&"flee")
	Signals.wildlife_vocalized.emit(get_instance_id(), species.species_id, &"alarm", global_position, 0.94)
	var burst_motion: StringName = &"wingbeats" if _is_avian_species() else &"brush"
	Signals.wildlife_motion_sfx.emit(get_instance_id(), species.species_id, burst_motion, global_position, 0.88)
	if (species.is_herding or species.is_flocking) and neighbor_provider.is_valid():
		var mates: Array = neighbor_provider.call(self, 28.0) as Array
		for mate_v: Variant in mates:
			var mate: Creature = mate_v as Creature
			if mate != null and mate != self and mate.alert_hsm != null:
				mate.perception.last_stimulus_pos = perception.last_stimulus_pos
				mate.perception.alertness = maxf(mate.perception.alertness, mate.species.flee_threshold + 0.05)
				mate.alert_hsm.force_flee(mate.species, mate.get_instance_id(), mate.global_position)


func steer_flee_step(delta: float, threat_pos: Vector3, flee_elapsed: float) -> void:
	_set_behavior_tag(&"flee")
	is_airborne_flight = _is_avian_species()
	var away := Vector2(global_position.x - threat_pos.x, global_position.z - threat_pos.z)
	var base_dir: Vector2 = away.normalized() if away.length_squared() > 0.001 else heading_xz
	if species.zig_zag_flee:
		var perp := Vector2(-base_dir.y, base_dir.x)
		var jink: float = sin(flee_elapsed * 7.5) * 0.68
		base_dir = (base_dir + perp * jink).normalized()
	_steer_toward_direction(base_dir, species.flee_speed_mps, delta)


func steer_vigilance_step(delta: float, stim_pos: Vector3) -> void:
	_set_behavior_tag(&"vigilance")
	is_airborne_flight = false
	velocity_xz = velocity_xz.move_toward(Vector2.ZERO, 9.0 * delta)
	var to_stim := Vector2(stim_pos.x - global_position.x, stim_pos.z - global_position.z)
	if to_stim.length_squared() > 0.05:
		_turn_heading_toward(to_stim.normalized(), delta)


func steer_investigate_step(delta: float, stim_pos: Vector3, alert_id: StringName) -> void:
	_set_behavior_tag(&"investigate")
	is_airborne_flight = false
	var to_stim := Vector2(stim_pos.x - global_position.x, stim_pos.z - global_position.z)
	var dist: float = to_stim.length()
	var dir: Vector2 = to_stim / maxf(dist, 0.001)
	_turn_heading_toward(dir, delta)
	# Curious predators / lured deer approach cautiously down to safe stand-off (~11m)
	if (species.curiosity >= 0.55 or roam_waypoint_xz.distance_to(Vector2(stim_pos.x, stim_pos.z)) < 12.0) and alert_id == &"curious" and dist > 11.0:
		velocity_xz = velocity_xz.move_toward(dir * (species.walk_speed_mps * 0.78), 4.5 * delta)
	else:
		velocity_xz = velocity_xz.move_toward(Vector2.ZERO, 6.5 * delta)


func compute_ecological_utility_scores(recent_history: Array[StringName]) -> Dictionary:
	var phase_id: StringName = GameClock.get_phase() if GameClock != null else &"day"
	var w_id: StringName = GameClock.weather_id if GameClock != null else &"clear"
	var w_int: float = GameClock.weather_intensity if GameClock != null else 0.0
	var weather_mod: float = SpeciesCatalog.weather_activity_modifier(species.species_id, w_id, w_int)
	var circadian: float = clampf(species.activity_for_phase(phase_id) * weather_mod, 0.05, 1.15)
	var shelter_bias: float = (1.0 - minf(weather_mod, 1.0)) * 0.85
	var rest_bias: float = (1.0 - minf(circadian, 1.0)) * 0.92 + fatigue * 0.85 + shelter_bias

	var forage_id: StringName = _forage_behavior_id()
	var drink_score: float = thirst * (0.85 + species.water_affinity * 0.45) * (0.45 + circadian * 0.55)
	var forage_score: float = hunger * (0.55 + circadian * 0.68)
	var roam_score: float = (0.34 + circadian * 0.42)
	if _is_soaring_roamer() and w_id != &"storm":
		roam_score += 0.28 * circadian

	var social_id: StringName = &"flock" if species.is_flocking else &"herd"
	var social_score: float = -1.0
	if (species.is_herding or species.is_flocking) and _count_nearby_mates(32.0) > 0:
		social_score = (0.44 + circadian * 0.38)

	var raw: Dictionary = {
		forage_id: forage_score,
		&"drink": drink_score,
		&"rest": rest_bias,
		&"roam": roam_score,
	}
	if social_score > 0.0:
		raw[social_id] = social_score

	return _apply_anti_loop_and_jitter(raw, recent_history)


func begin_ecological_behavior(choice_id: StringName) -> float:
	_set_behavior_tag(choice_id)
	var w_id: StringName = GameClock.weather_id if GameClock != null else &"clear"
	is_airborne_flight = (
		(choice_id == &"flock" and _is_avian_species())
		or (choice_id == &"roam" and _is_soaring_roamer() and w_id != &"storm")
	)
	if choice_id == &"roam":
		_pick_new_roam_waypoint()
		return _rng.randf_range(3.2, 6.2)
	if choice_id == &"rest":
		return _rng.randf_range(4.0, 7.5)
	return _rng.randf_range(2.8, 5.4)


func execute_ecological_behavior_step(delta: float, choice_id: StringName) -> void:
	_set_behavior_tag(choice_id)
	var w_id: StringName = GameClock.weather_id if GameClock != null else &"clear"
	match choice_id:
		&"rest":
			is_airborne_flight = false
			velocity_xz = velocity_xz.move_toward(Vector2.ZERO, 6.0 * delta)
			fatigue = maxf(0.0, fatigue - delta * 0.14)
		&"drink":
			is_airborne_flight = false
			_execute_drink_step(delta)
		&"herd", &"flock":
			is_airborne_flight = (choice_id == &"flock" and _is_avian_species() and w_id != &"storm")
			_execute_boids_social_step(delta)
		&"graze", &"stalk_forage", &"fish_stalk":
			is_airborne_flight = false
			_execute_forage_step(delta, choice_id)
		_:
			is_airborne_flight = (_is_soaring_roamer() and w_id != &"storm")
			_execute_roam_step(delta)


func _execute_drink_step(delta: float) -> void:
	var my_xz := Vector2(global_position.x, global_position.z)
	var to_water: Vector2 = water_target_xz - my_xz
	if to_water.length() > 3.2:
		_steer_toward_direction(to_water.normalized(), species.walk_speed_mps * 1.1, delta)
	else:
		velocity_xz = velocity_xz.move_toward(Vector2.ZERO, 6.0 * delta)
		thirst = maxf(0.0, thirst - delta * 0.22)


func _execute_forage_step(delta: float, forage_id: StringName) -> void:
	hunger = maxf(0.0, hunger - delta * 0.16)
	var drift_spd: float = species.walk_speed_mps * (0.55 if forage_id == &"stalk_forage" else 0.24)
	var sway_yaw: float = sin(_sim_time_sec + _sway_phase) * 0.35
	var dir: Vector2 = heading_xz.rotated(sway_yaw * delta)
	_steer_toward_direction(dir.normalized(), drift_spd, delta)


func _execute_roam_step(delta: float) -> void:
	var my_xz := Vector2(global_position.x, global_position.z)
	var to_wp: Vector2 = roam_waypoint_xz - my_xz
	if to_wp.length() < (8.5 if is_airborne_flight else 2.5):
		_pick_new_roam_waypoint()
		to_wp = roam_waypoint_xz - my_xz
	if to_wp.length_squared() > 0.01:
		var spd: float = species.trot_speed_mps if is_airborne_flight else species.walk_speed_mps
		_steer_toward_direction(to_wp.normalized(), spd, delta)


func _execute_boids_social_step(delta: float) -> void:
	var n_pos := PackedVector3Array()
	var n_vel := PackedVector2Array()
	if neighbor_provider.is_valid():
		var mates: Array = neighbor_provider.call(self, 28.0) as Array
		for m_v: Variant in mates:
			var m: Creature = m_v as Creature
			if m != null and m != self:
				n_pos.append(m.global_position)
				n_vel.append(m.velocity_xz)
	var boids_vec: Vector2 = BoidsSteering.compute_boids_vector_xz(
		global_position, velocity_xz, n_pos, n_vel
	)
	var home_pull := Vector2(home_anchor.x - global_position.x, home_anchor.z - global_position.z)
	var combined: Vector2 = boids_vec + (home_pull.normalized() * 0.28 if home_pull.length() > species.home_radius_m else Vector2.ZERO)
	var spd: float = species.trot_speed_mps if is_airborne_flight else species.walk_speed_mps * 1.15
	var dir: Vector2 = combined.normalized() if combined.length_squared() > 0.01 else heading_xz
	_steer_toward_direction(dir, spd, delta)


func _apply_anti_loop_and_jitter(raw_scores: Dictionary, recent: Array[StringName]) -> Dictionary:
	var adjusted: Dictionary = {}
	var last_1: StringName = recent[recent.size() - 1] if recent.size() >= 1 else &""
	var last_2: StringName = recent[recent.size() - 2] if recent.size() >= 2 else &""
	for k: Variant in raw_scores.keys():
		var key: StringName = k as StringName
		var s: float = float(raw_scores[key]) + _rng.randf_range(0.0, 0.22)
		if key == last_1:
			s -= 0.34
		elif key == last_2:
			s -= 0.16
		adjusted[key] = s
	return adjusted


func _advance_physiological_drives(delta: float) -> void:
	hunger = clampf(hunger + delta * 0.022, 0.0, 1.0)
	thirst = clampf(thirst + delta * 0.019, 0.0, 1.0)
	var exertion: float = 0.032 if velocity_xz.length() > species.walk_speed_mps * 1.4 else 0.012
	if current_behavior_tag != &"rest":
		fatigue = clampf(fatigue + delta * exertion, 0.0, 1.0)


func _steer_toward_direction(desired_dir: Vector2, target_speed: float, delta: float) -> void:
	var dir: Vector2 = desired_dir
	var speed: float = target_speed
	if _avoid_timer > 0.0:
		# Turning away from a water edge: swing round at the species' turn rate and only
		# pick up speed once facing away (no instant 180° flip).
		_avoid_timer -= delta
		dir = _avoid_dir_xz
		speed *= clampf(heading_xz.dot(_avoid_dir_xz), 0.1, 1.0)
	elif not is_airborne_flight and target_speed > 0.05 and dir.length_squared() > 0.0001:
		dir = _feeler_adjusted_dir(dir.normalized(), target_speed, delta)
	if dir.length_squared() > 0.0001:
		_turn_heading_toward(dir.normalized(), delta)
	velocity_xz = velocity_xz.move_toward(heading_xz * speed, 8.5 * delta)


## Steers round cabins, rocks, trunks and the cruiser: a forward feeler ray (staggered
## every few ticks) and, when it hits, two angled feelers pick the clearer side.
func _feeler_adjusted_dir(dir: Vector2, speed: float, delta: float) -> Vector2:
	_feeler_hold_sec = maxf(_feeler_hold_sec - delta, 0.0)
	_feeler_tick += 1
	if (_feeler_tick + int(_sway_phase)) % FEELER_EVERY_TICKS == 0:
		var reach: float = species.body_length_m * 0.5 + clampf(speed * 0.8, 1.2, 6.0)
		var ahead: float = _feeler_clearance(dir, reach)
		if ahead < reach:
			var left: Vector2 = dir.rotated(FEELER_SPREAD_RAD)
			var right: Vector2 = dir.rotated(-FEELER_SPREAD_RAD)
			var pick_left: bool = _feeler_clearance(left, reach) >= _feeler_clearance(right, reach)
			_feeler_dir_xz = dir.rotated(FEELER_SPREAD_RAD * 2.0 * (1.0 if pick_left else -1.0))
			_feeler_hold_sec = 0.7
		elif _feeler_hold_sec <= 0.0:
			_feeler_dir_xz = Vector2.ZERO
	if _feeler_dir_xz == Vector2.ZERO:
		return dir
	return (dir + _feeler_dir_xz * 2.0).normalized()


## Distance along `dir` (xz) to the first static obstacle at chest height, or `reach`.
func _feeler_clearance(dir: Vector2, reach: float) -> float:
	if not is_inside_tree() or get_world_3d() == null:
		return reach
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if space == null:
		return reach
	var origin: Vector3 = global_position + Vector3(0.0, clampf(species.shoulder_height_m * 0.6, 0.12, 1.2), 0.0)
	var q := PhysicsRayQueryParameters3D.create(origin, origin + Vector3(dir.x, 0.0, dir.y) * reach, AppConfig.LAYER_ENVIRONMENT_STATIC)
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty():
		return reach
	return origin.distance_to(hit["position"] as Vector3)


func _turn_heading_toward(target_dir: Vector2, delta: float) -> void:
	var ang: float = heading_xz.angle_to(target_dir)
	var max_step: float = species.turn_rate_rad * delta
	heading_xz = heading_xz.rotated(clampf(ang, -max_step, max_step)).normalized()
	rotation.y = atan2(-heading_xz.x, -heading_xz.y)


func _apply_kinematic_motion(delta: float) -> void:
	var next_x: float = clampf(
		global_position.x + velocity_xz.x * delta,
		-ReserveLayout.WORLD_HALF_EXTENT_M + 24.0,
		ReserveLayout.WORLD_HALF_EXTENT_M - 24.0
	)
	var next_z: float = clampf(
		global_position.z + velocity_xz.y * delta,
		-ReserveLayout.WORLD_HALF_EXTENT_M + 24.0,
		ReserveLayout.WORLD_HALF_EXTENT_M - 24.0
	)
	var ground_y: float = _sample_ground_y(next_x, next_z)
	# Keep terrestrial animals out of deep water (>0.35m below waterline)
	if not is_airborne_flight and species.water_affinity < 0.8 and ground_y < ReserveLayout.WATER_LEVEL_Y - 0.35 and height_sampler.is_valid():
		# Stop at the edge and turn away over the next second (was an instant 180° flip).
		velocity_xz = velocity_xz * 0.2
		if _avoid_timer <= 0.0:
			_avoid_dir_xz = -heading_xz
			_pick_new_roam_waypoint()
		_avoid_timer = 1.4
		return
	var target_alt: float = 0.0
	if is_airborne_flight:
		target_alt = SpeciesCatalog.flight_altitude_m(species.species_id)
	flight_altitude_m = move_toward(flight_altitude_m, target_alt, 5.5 * delta)
	is_swimming = (
		not is_airborne_flight
		and SpeciesCatalog.is_swimmer(species.species_id)
		and ground_y <= ReserveLayout.WATER_LEVEL_Y + 0.06
	)
	var final_y: float = (ReserveLayout.WATER_LEVEL_Y if is_swimming else ground_y) + flight_altitude_m
	global_position = Vector3(next_x, final_y, next_z)
	velocity = Vector3(velocity_xz.x, 0.0, velocity_xz.y)
	_update_body_tilt(delta)


## Pitches/rolls the visual rig to the ground under the legs, eased, re-sampled every
## ~0.25 m travelled (or when standing still after spawning).
func _update_body_tilt(delta: float) -> void:
	var grounded: bool = not is_airborne_flight and not is_swimming and flight_altitude_m < 0.05 and height_sampler.is_valid()
	if not grounded:
		_tilt_target = Vector2.ZERO
		_tilt_sample_accum_m = 999.0
	else:
		_tilt_sample_accum_m += velocity_xz.length() * delta
		if _tilt_sample_accum_m >= 0.25:
			_tilt_sample_accum_m = 0.0
			_tilt_target = compute_ground_tilt()
	_tilt = _tilt.lerp(_tilt_target, 1.0 - exp(-6.0 * delta))
	var rig_root: Node3D = _visual_rig.get("root") as Node3D
	if rig_root != null:
		rig_root.rotation = Vector3(_tilt.x, 0.0, _tilt.y)


## (pitch, roll) in radians: + pitch = nose up (front higher), + roll = right side up.
func compute_ground_tilt() -> Vector2:
	var half_len: float = maxf(species.body_length_m * 0.45, 0.06)
	var half_w: float = maxf(species.shoulder_height_m * 0.3, 0.05)
	var p := Vector2(global_position.x, global_position.z)
	var right := Vector2(-heading_xz.y, heading_xz.x)
	var front: Vector2 = p + heading_xz * half_len
	var back: Vector2 = p - heading_xz * half_len
	var r_pt: Vector2 = p + right * half_w
	var l_pt: Vector2 = p - right * half_w
	var pitch: float = atan2(_sample_ground_y(front.x, front.y) - _sample_ground_y(back.x, back.y), half_len * 2.0)
	var roll: float = atan2(_sample_ground_y(r_pt.x, r_pt.y) - _sample_ground_y(l_pt.x, l_pt.y), half_w * 2.0)
	return Vector2(clampf(pitch, -MAX_TILT_PITCH_RAD, MAX_TILT_PITCH_RAD), clampf(roll, -MAX_TILT_ROLL_RAD, MAX_TILT_ROLL_RAD))


func _is_avian_species() -> bool:
	if species == null:
		return false
	return SpeciesCatalog.is_avian(species.species_id)


func _is_soaring_roamer() -> bool:
	# Raptors patrol their range on the wing: the eagle by day, the eagle-owl after dusk.
	if species.species_id == &"white_tailed_eagle":
		return true
	if species.species_id == &"eurasian_eagle_owl":
		var phase_id: StringName = GameClock.get_phase() if GameClock != null else &"day"
		return phase_id == &"dusk" or phase_id == &"night"
	return false


func _forage_behavior_id() -> StringName:
	match species.species_id:
		&"grey_heron", &"common_kingfisher", &"eurasian_otter":
			return &"fish_stalk"
		&"red_fox", &"eurasian_lynx", &"eurasian_eagle_owl", &"european_badger":
			return &"stalk_forage"
		_:
			return &"graze"


func _tick_acoustic_emissions(delta: float, active_alert: StringName, phase_id: StringName) -> void:
	if active_alert != _last_emitted_alert:
		if active_alert == &"alert" or active_alert == &"suspicious":
			Signals.wildlife_vocalized.emit(get_instance_id(), species.species_id, &"alarm", global_position, 0.82)
		_last_emitted_alert = active_alert

	_vocal_cooldown_sec -= delta
	if _vocal_cooldown_sec <= 0.0:
		var act: float = species.activity_for_phase(phase_id)
		_vocal_cooldown_sec = _rng.randf_range(14.0, 32.0)
		if active_alert == &"calm" and act >= 0.45 and current_behavior_tag != &"rest":
			# Feeding animals sometimes give a forage cue (boar wallow, hare nibbling) instead of a call.
			var feeding: bool = current_behavior_tag in [&"graze", &"stalk_forage", &"fish_stalk"]
			_calm_cue_count += 1
			var calm_cue: StringName = &"forage" if feeding and _calm_cue_count % 9 < 4 else &"call"
			Signals.wildlife_vocalized.emit(get_instance_id(), species.species_id, calm_cue, global_position, 0.68)

	var spd: float = velocity_xz.length()
	if spd >= 0.45:
		_step_accum_m += spd * delta
		var stride_m: float = 2.4 if is_airborne_flight else clampf(species.body_length_m * 0.85, 0.65, 2.2)
		if _step_accum_m >= stride_m:
			_step_accum_m = fmod(_step_accum_m, stride_m)
			var m_kind: StringName = &"footsteps"
			if is_airborne_flight:
				m_kind = &"wingbeats"
			elif is_swimming or (species.water_affinity >= 0.8 and global_position.y <= ReserveLayout.WATER_LEVEL_Y + 0.18):
				m_kind = &"water"
			var loud: float = clampf(0.32 + (spd / maxf(species.flee_speed_mps, 1.0)) * 0.55, 0.25, 0.92)
			Signals.wildlife_motion_sfx.emit(get_instance_id(), species.species_id, m_kind, global_position, loud)


func _sample_ground_y(wx: float, wz: float) -> float:
	if height_sampler.is_valid():
		var h: Variant = height_sampler.call(wx, wz)
		if h is float and not is_nan(float(h)):
			return maxf(float(h), ReserveLayout.WATER_LEVEL_Y - 0.25) if species.water_affinity >= 0.8 else float(h)
	return global_position.y


func _pick_new_roam_waypoint() -> void:
	var radius: float = species.home_radius_m if species != null else 45.0
	var ang: float = _rng.randf_range(0.0, TAU)
	var dist: float = _rng.randf_range(radius * 0.25, radius)
	roam_waypoint_xz = Vector2(home_anchor.x + cos(ang) * dist, home_anchor.z + sin(ang) * dist)


func _count_nearby_mates(radius_m: float) -> int:
	if not neighbor_provider.is_valid():
		return 0
	var mates: Array = neighbor_provider.call(self, radius_m) as Array
	return maxi(0, mates.size() - 1) if mates.has(self) else mates.size()


func _set_behavior_tag(new_tag: StringName) -> void:
	if current_behavior_tag == new_tag:
		return
	current_behavior_tag = new_tag
	behavior_transition_log.append(new_tag)
	if behavior_transition_log.size() > 64:
		behavior_transition_log.pop_front()


func _configure_collision_and_meta() -> void:
	collision_layer = AppConfig.LAYER_WILDLIFE | AppConfig.LAYER_PHOTO_SUBJECT
	collision_mask = 0
	set_meta(&"species_id", species.species_id)
	set_meta(&"creature_ref", true)

	var col := CollisionShape3D.new()
	col.name = "SubjectCapsule"
	var cap := CapsuleShape3D.new()
	cap.radius = maxf(0.18, species.shoulder_height_m * 0.35)
	cap.height = maxf(cap.radius * 2.1, species.body_length_m)
	col.shape = cap
	col.position = Vector3(0.0, species.shoulder_height_m * 0.55, 0.0)
	add_child(col)


func _build_visuals_and_ai() -> void:
	_visual_rig = CreatureRigBuilder.build_visual_rig(species)
	var rig_root: Node3D = _visual_rig.get("root") as Node3D
	if rig_root != null:
		add_child(rig_root)

	alert_hsm = CreatureAlertHsm.new()
	alert_hsm.name = "CreatureAlertHsm"
	add_child(alert_hsm)
	alert_hsm.setup_for_creature(self)

	bt_player = BTPlayer.new()
	bt_player.name = "CreatureBTPlayer"
	bt_player.set_scene_root_hint(self)
	bt_player.agent_node = NodePath("..")
	bt_player.update_mode = BTPlayer.MANUAL
	bt_player.behavior_tree = CreatureBtBuilder.build_species_behavior_tree()
	add_child(bt_player)


## Stage 8: scale only the visual rig (rare individuals). The CharacterBody3D itself is
## never scaled, so physics, perception and photo capsules stay well-formed.
func set_visual_scale(factor: float) -> void:
	var rig_root: Node3D = _visual_rig.get("root") as Node3D
	if rig_root != null:
		rig_root.scale = Vector3.ONE * clampf(factor, 0.5, 2.0)
	set_meta(&"visual_scale", factor)
