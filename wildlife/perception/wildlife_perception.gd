class_name WildlifePerception
extends RefCounted
## Multi-modal ecological perception (`Sight`, `Sound`, `Smell/Wind`) + per-animal
## `trust_score` habituation memory (`wildlife/perception/`, PLAN.md §4.2, §20).

var alertness: float = 0.0
var trust_score: float = 0.0 # -1.0 (skittish) .. +1.0 (habituated)
var last_stimulus_pos: Vector3 = Vector3.ZERO
var has_stimulus: bool = false
var last_sight_factor: float = 0.0
var last_sound_factor: float = 0.0
var last_scent_factor: float = 0.0

var _pending_noise_impulse: float = 0.0

## Stage 8: observer fieldcraft multipliers (ghillie suit / scent cover), shared by all animals.
static var observer_sight_mult: float = 1.0
static var observer_scent_mult: float = 1.0


static func reset_observer_modifiers() -> void:
	observer_sight_mult = 1.0
	observer_scent_mult = 1.0


static func stance_silhouette_multiplier(stance_id: StringName) -> float:
	match stance_id:
		&"crouch":
			return 0.38
		&"careful":
			return 0.56
		&"sprint":
			return 1.42
		&"air":
			return 1.35
		&"blind":
			return 0.10
		_:
			return 1.0


static func phase_sight_multiplier(phase_id: StringName) -> float:
	match phase_id:
		&"night":
			return 0.48
		&"dawn", &"dusk":
			return 0.84
		_:
			return 1.0


static func weather_sensory_multipliers(weather_id: StringName, intensity: float) -> Vector2:
	# Returns Vector2(sight_mult, sound_mult)
	var t: float = clampf(intensity, 0.0, 1.0)
	match weather_id:
		&"overcast":
			return Vector2(lerpf(1.0, 0.92, t), 1.0)
		&"rain":
			return Vector2(lerpf(1.0, 0.72, t), lerpf(1.0, 0.62, t))
		&"storm":
			return Vector2(lerpf(1.0, 0.52, t), lerpf(1.0, 0.42, t))
		&"fog":
			return Vector2(lerpf(1.0, 0.46, t), 1.0)
		&"wind":
			return Vector2(lerpf(1.0, 0.94, t), lerpf(1.0, 0.68, t))
		_:
			return Vector2.ONE


func register_noise_event(
	animal_pos: Vector3,
	noise_pos: Vector3,
	raw_loudness: float,
	species: SpeciesResource,
	weather_id: StringName = &"clear",
	weather_intensity: float = 0.0
) -> float:
	if raw_loudness <= 0.01 or species == null:
		return 0.0
	var dist: float = animal_pos.distance_to(noise_pos)
	var w_mult: Vector2 = weather_sensory_multipliers(weather_id, weather_intensity)
	var atten: float = 1.0 / (1.0 + pow(dist / 20.0, 1.65))
	var perceived: float = raw_loudness * atten * species.hearing_sensitivity * w_mult.y
	if perceived >= 0.04:
		_pending_noise_impulse = maxf(_pending_noise_impulse, perceived)
		last_stimulus_pos = noise_pos
		has_stimulus = true
	return perceived


func evaluate_step(
	delta: float,
	animal_pos: Vector3,
	animal_forward_xz: Vector2,
	observer_pos: Vector3,
	observer_valid: bool,
	observer_stance: StringName,
	observer_speed_mps: float,
	species: SpeciesResource,
	space_state: PhysicsDirectSpaceState3D,
	phase_id: StringName,
	weather_id: StringName,
	weather_intensity: float,
	wind_dir_xz: Vector2,
	wind_speed_mps: float
) -> float:
	last_sight_factor = 0.0
	last_scent_factor = 0.0
	last_sound_factor = _pending_noise_impulse
	_pending_noise_impulse = maxf(0.0, _pending_noise_impulse - delta * 2.2)

	if observer_valid and species != null:
		last_sight_factor = compute_sight_stimulus(
			animal_pos, animal_forward_xz, observer_pos, observer_stance,
			observer_speed_mps, species, space_state, phase_id, weather_id, weather_intensity
		)
		last_scent_factor = compute_wind_scent_stimulus(
			animal_pos, observer_pos, species, wind_dir_xz, wind_speed_mps
		)
		if last_sight_factor > 0.08 or last_scent_factor > 0.08:
			last_stimulus_pos = observer_pos
			has_stimulus = true
		_update_trust_memory(
			delta, animal_pos.distance_to(observer_pos), observer_stance, observer_speed_mps, species
		)

	# Trust modifier: positive trust dampens alertness gain; negative skittishness amplifies it
	var trust_scale: float = clampf(1.0 - trust_score * 0.28, 0.72, 1.32)
	var drive_rate: float = (last_sight_factor * 0.85 + last_scent_factor * 0.65) * trust_scale
	var sound_spike: float = last_sound_factor * 0.78 * trust_scale

	var next_alert: float = alertness + drive_rate * delta
	if sound_spike > next_alert:
		next_alert = lerpf(next_alert, sound_spike, 0.65)

	if drive_rate < 0.04 and last_sound_factor < 0.04:
		var decay_rate: float = 0.16 + maxf(0.0, trust_score) * 0.08
		next_alert = maxf(0.0, next_alert - decay_rate * delta)

	alertness = clampf(next_alert, 0.0, 1.0)
	return alertness


func notify_spooked() -> void:
	trust_score = clampf(minf(trust_score - 0.55, -0.25), -1.0, 1.0)


func compute_sight_stimulus(
	animal_pos: Vector3,
	animal_fwd_xz: Vector2,
	obs_pos: Vector3,
	obs_stance: StringName,
	obs_speed: float,
	species: SpeciesResource,
	space_state: PhysicsDirectSpaceState3D,
	phase_id: StringName,
	weather_id: StringName,
	weather_intensity: float
) -> float:
	var w_mult: Vector2 = weather_sensory_multipliers(weather_id, weather_intensity)
	var eff_range: float = species.sight_range_m * phase_sight_multiplier(phase_id) * w_mult.x * observer_sight_mult
	var dist: float = animal_pos.distance_to(obs_pos)
	if dist > eff_range or eff_range <= 0.1:
		return 0.0

	var to_obs_xz := Vector2(obs_pos.x - animal_pos.x, obs_pos.z - animal_pos.z)
	var fwd_norm: Vector2 = animal_fwd_xz.normalized() if animal_fwd_xz.length_squared() > 0.001 else Vector2(0.0, -1.0)
	var dir_norm: Vector2 = to_obs_xz.normalized() if to_obs_xz.length_squared() > 0.001 else fwd_norm
	var cos_ang: float = clampf(fwd_norm.dot(dir_norm), -1.0, 1.0)
	var ang_deg: float = rad_to_deg(acos(cos_ang))
	var half_fov: float = species.sight_fov_deg * 0.5
	if ang_deg > half_fov and dist > 4.5:
		return 0.0

	# Line-of-sight occlusion raycast against terrain & static cover (blinds, rocks, cabins)
	if space_state != null:
		var eye_from: Vector3 = animal_pos + Vector3(0.0, maxf(0.35, species.shoulder_height_m * 0.85), 0.0)
		var eye_to: Vector3 = obs_pos + Vector3(0.0, 1.15 if obs_stance != &"crouch" else 0.65, 0.0)
		var query := PhysicsRayQueryParameters3D.create(
			eye_from,
			eye_to,
			AppConfig.LAYER_TERRAIN | AppConfig.LAYER_ENVIRONMENT_STATIC
		)
		var hit: Dictionary = space_state.intersect_ray(query)
		if not hit.is_empty():
			return 0.0

	# Approach direction factor: frontal > flank > rear periphery
	var dir_mult: float = 1.28 if cos_ang > 0.55 else (0.95 if cos_ang > -0.15 else 0.45)
	var sil_mult: float = stance_silhouette_multiplier(obs_stance)
	var motion_mult: float = 1.0 + clampf(obs_speed / 6.0, 0.0, 0.65)
	var prox: float = 1.0 - clampf(dist / eff_range, 0.0, 1.0)
	return clampf(prox * prox * dir_mult * sil_mult * motion_mult * 1.6, 0.0, 2.2)


func compute_wind_scent_stimulus(
	animal_pos: Vector3,
	obs_pos: Vector3,
	species: SpeciesResource,
	wind_dir_xz: Vector2,
	wind_speed_mps: float
) -> float:
	if wind_speed_mps <= 0.15 or species.scent_range_m <= 1.0:
		return 0.0
	var obs_to_animal := Vector2(animal_pos.x - obs_pos.x, animal_pos.z - obs_pos.z)
	var dist: float = obs_to_animal.length()
	var max_scent_d: float = species.scent_range_m * clampf(0.75 + wind_speed_mps * 0.08, 0.75, 1.45) * observer_scent_mult
	if dist < 0.05 or dist > max_scent_d:
		return 0.0

	var w_norm: Vector2 = wind_dir_xz.normalized() if wind_dir_xz.length_squared() > 0.001 else Vector2(1.0, 0.0)
	# Positive alignment means wind blows FROM observer TOWARD animal (player is upwind!)
	var plume_align: float = (obs_to_animal / dist).dot(w_norm)
	if plume_align <= 0.35:
		return 0.0
	var cone: float = clampf((plume_align - 0.35) / 0.65, 0.0, 1.0)
	var prox: float = 1.0 - clampf(dist / max_scent_d, 0.0, 1.0)
	return cone * prox * 1.25


func _update_trust_memory(
	delta: float,
	dist_m: float,
	obs_stance: StringName,
	obs_speed: float,
	species: SpeciesResource
) -> void:
	if dist_m >= species.comfort_distance_m * 0.60 and dist_m <= species.sight_range_m and obs_speed <= 0.45:
		if obs_stance == &"crouch" or obs_stance == &"careful" or obs_stance == &"idle" or obs_stance == &"blind":
			var rate: float = 0.065 if obs_stance == &"blind" else 0.04
			trust_score = clampf(trust_score + delta * rate, -1.0, 1.0)
	elif dist_m < species.comfort_distance_m * 0.45 and obs_stance == &"sprint":
		trust_score = clampf(trust_score - delta * 0.25, -1.0, 1.0)
