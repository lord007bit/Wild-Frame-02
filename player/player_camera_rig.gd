class_name PlayerCameraRig
extends Node3D
## First-person head/eye rig: pitch/yaw look, crouch eye-height smoothing,
## subtle head-bob (disabled in optics or accessibility toggle), landing dip,
## velocity look-ahead, wall-safe peek lean, FOV zoom, and breathing sway (PLAN.md §3.1, §18).

const MAX_PITCH_RAD: float = deg_to_rad(86.0)
const WALL_LEAN_MARGIN_M: float = 0.26

var yaw_rad: float = 0.0
var pitch_rad: float = 0.0
var current_eye_height: float = 1.64
var current_lean_ratio: float = 0.0
var bob_phase_rad: float = 0.0

var camera: Camera3D
var equipment_rig: PlayerEquipmentRig
var interactor: PlayerInteractor
var flashlight: PlayerFlashlight

var _head_pivot: Node3D
var _landing_dip_m: float = 0.0
var _landing_dip_vel: float = 0.0
var _look_ahead_roll_deg: float = 0.0
var _sway_time_sec: float = 0.0
var _fov_vel: float = 0.0
## Seats, viewing ports and fixed optics clamp the look around an anchor heading.
var look_anchor_enabled: bool = false
var look_anchor_yaw_rad: float = 0.0
var look_anchor_yaw_limit_rad: float = PI
var look_anchor_pitch_limit_rad: float = MAX_PITCH_RAD
## > 0 forces the camera FOV (fixed optics zoom); the spring still smooths it.
var fov_override_deg: float = -1.0


func _ready() -> void:
	_ensure_hierarchy()


func apply_look_delta(yaw_delta_rad: float, pitch_delta_rad: float) -> void:
	yaw_rad = wrapf(yaw_rad + yaw_delta_rad, -PI, PI)
	pitch_rad = clampf(pitch_rad + pitch_delta_rad, -MAX_PITCH_RAD, MAX_PITCH_RAD)
	if look_anchor_enabled:
		_clamp_to_look_anchor()


## Locks the head to `anchor_yaw` +/- `yaw_limit` (and +/- `pitch_limit`), e.g. a bench
## seat, a blind viewing port or a tower telescope. The current view is pulled inside.
func set_look_anchor(anchor_yaw: float, yaw_limit_rad: float, pitch_limit_rad: float) -> void:
	look_anchor_enabled = true
	look_anchor_yaw_rad = wrapf(anchor_yaw, -PI, PI)
	look_anchor_yaw_limit_rad = clampf(yaw_limit_rad, 0.0, PI)
	look_anchor_pitch_limit_rad = clampf(pitch_limit_rad, 0.0, MAX_PITCH_RAD)
	_clamp_to_look_anchor()


## Rotates the anchor with a moving seat (the cruiser) so the head turns with the body.
func shift_look_anchor(delta_yaw: float) -> void:
	look_anchor_yaw_rad = wrapf(look_anchor_yaw_rad + delta_yaw, -PI, PI)
	yaw_rad = wrapf(yaw_rad + delta_yaw, -PI, PI)


func clear_look_anchor() -> void:
	look_anchor_enabled = false
	fov_override_deg = -1.0


func _clamp_to_look_anchor() -> void:
	var rel: float = wrapf(yaw_rad - look_anchor_yaw_rad, -PI, PI)
	if look_anchor_yaw_limit_rad < PI:
		rel = clampf(rel, -look_anchor_yaw_limit_rad, look_anchor_yaw_limit_rad)
	yaw_rad = wrapf(look_anchor_yaw_rad + rel, -PI, PI)
	pitch_rad = clampf(pitch_rad, -look_anchor_pitch_limit_rad, look_anchor_pitch_limit_rad)


## Seated / fixed-optics camera update: no bob, lean or landing dip; eye at `eye_height`.
func tick_seated(delta: float, eye_height: float) -> void:
	_ensure_hierarchy()
	current_eye_height = lerpf(current_eye_height, eye_height, clampf(10.0 * delta, 0.0, 1.0))
	current_lean_ratio = 0.0
	position = Vector3(0.0, current_eye_height, 0.0)
	rotation = Vector3(0.0, yaw_rad, 0.0)
	_head_pivot.position = Vector3.ZERO
	_head_pivot.rotation = Vector3(pitch_rad, 0.0, 0.0)
	_update_fov(delta, equipment_rig.target_fov_deg(AppConfig.base_fov_deg))


func register_landing_dip(fall_speed_mps: float, config: PlayerMovementConfig) -> void:
	if AppConfig.reduced_motion:
		return
	var dip: float = clampf((fall_speed_mps - 1.5) * 0.022, 0.0, config.landing_dip_max_m)
	_landing_dip_m = maxf(_landing_dip_m, dip)


func tick_camera(
	delta: float,
	is_grounded: bool,
	is_crouched: bool,
	local_velocity: Vector3,
	lean_input: float,
	stamina_breath: PlayerStaminaBreath,
	world_3d: World3D,
	exclude_rid: RID,
	config: PlayerMovementConfig
) -> void:
	_ensure_hierarchy()
	_sway_time_sec += delta

	var target_eye: float = config.crouching_eye_height if is_crouched else config.standing_eye_height
	current_eye_height = lerpf(current_eye_height, target_eye, clampf(config.stance_lerp_speed * delta, 0.0, 1.0))

	# Wall-safe lateral lean (never clips camera into trunks/rocks/walls)
	var desired_lean: float = clampf(lean_input, -1.0, 1.0)
	var safe_lean: float = _clamp_lean_against_walls(desired_lean, world_3d, exclude_rid, config)
	current_lean_ratio = lerpf(current_lean_ratio, safe_lean, clampf(10.0 * delta, 0.0, 1.0))

	# Head-bob: disabled when optics are raised or comfort toggles disable it (PLAN.md §18)
	var horiz_speed: float = Vector2(local_velocity.x, local_velocity.z).length()
	var optics_damp: float = 1.0 - clampf(equipment_rig.raise_blend * 1.4, 0.0, 1.0)
	var bob_offset: Vector2 = _compute_head_bob(delta, is_grounded, horiz_speed, optics_damp, config)

	# Spring recovery for landing dip
	var dip_accel: float = -160.0 * _landing_dip_m - 20.0 * _landing_dip_vel
	_landing_dip_vel += dip_accel * delta
	_landing_dip_m = maxf(0.0, _landing_dip_m + _landing_dip_vel * delta)

	# Subtle strafe look-ahead roll
	var target_roll: float = 0.0
	if not AppConfig.reduced_motion:
		target_roll = clampf(-local_velocity.x / maxf(config.sprint_speed, 1.0), -1.0, 1.0) * config.look_ahead_deg
	_look_ahead_roll_deg = lerpf(_look_ahead_roll_deg, target_roll, clampf(8.0 * delta, 0.0, 1.0))

	# Breathing steadiness sway + high-wind telephoto buffeting (tripod-stabilized)
	var focal_eq: float = equipment_rig.current_focal_equivalent_mm()
	var sway_deg: Vector2 = stamina_breath.compute_sway_angles_deg(
		_sway_time_sec,
		focal_eq,
		equipment_rig.is_tripod_deployed,
		config
	) + compute_wind_buffet_deg(_sway_time_sec, focal_eq, equipment_rig.is_tripod_deployed)

	position = Vector3(0.0, current_eye_height - _landing_dip_m, 0.0)
	rotation = Vector3(0.0, yaw_rad, 0.0)

	_head_pivot.position = Vector3(
		current_lean_ratio * config.lean_offset_m + bob_offset.x,
		bob_offset.y,
		0.0
	)
	var total_pitch_rad: float = clampf(pitch_rad + deg_to_rad(sway_deg.x), -MAX_PITCH_RAD, MAX_PITCH_RAD)
	var total_yaw_sway_rad: float = deg_to_rad(sway_deg.y)
	var total_roll_rad: float = deg_to_rad(-current_lean_ratio * config.lean_roll_deg + _look_ahead_roll_deg)
	_head_pivot.rotation = Vector3(total_pitch_rad, total_yaw_sway_rad, total_roll_rad)

	var desired_fov: float = equipment_rig.target_fov_deg(AppConfig.base_fov_deg)
	if equipment_rig.active_equipment == PlayerEquipmentRig.EQUIP_NONE and horiz_speed > config.walk_speed + 0.6 and not AppConfig.reduced_motion:
		desired_fov += 2.5
	_update_fov(delta, desired_fov)


func _update_fov(delta: float, desired_fov: float) -> void:
	var fixed_optics: bool = fov_override_deg > 0.0
	if fixed_optics:
		desired_fov = fov_override_deg
	var min_fov: float = (
		AppConfig.MIN_OPTICAL_TELEPHOTO_VFOV_DEG
		if fixed_optics or equipment_rig.active_equipment == PlayerEquipmentRig.EQUIP_CAMERA
		else AppConfig.MIN_COMFORT_FOV_DEG
	)
	var clamped_fov: float = clampf(desired_fov, min_fov, AppConfig.MAX_COMFORT_FOV_DEG)
	var fov_err: float = clamped_fov - camera.fov
	var fov_accel: float = 144.0 * fov_err - 24.0 * _fov_vel
	_fov_vel += fov_accel * minf(delta, 0.05)
	camera.fov = clampf(camera.fov + _fov_vel * minf(delta, 0.05), min_fov, AppConfig.MAX_COMFORT_FOV_DEG)


func compute_wind_buffet_deg(
	time_sec: float,
	focal_mm: float,
	is_tripod: bool
) -> Vector2:
	if AppConfig.reduced_motion or GameClock == null:
		return Vector2.ZERO
	var total_wind: float = GameClock.wind_speed_mps + GameClock.wind_gust_mps
	if total_wind <= 4.5:
		return Vector2.ZERO
	var wind_excess: float = clampf((total_wind - 4.5) / 11.0, 0.0, 1.2)
	var tele_factor: float = clampf(focal_mm / 180.0, 0.25, 2.8)
	var tripod_damp: float = 0.08 if is_tripod else 1.0
	var amp: float = 0.16 * wind_excess * tele_factor * tripod_damp
	return Vector2(
		sin(time_sec * 4.3 + cos(time_sec * 1.9)) * amp,
		cos(time_sec * 3.6 + sin(time_sec * 2.4)) * amp * 1.15
	)


func _compute_head_bob(
	delta: float,
	is_grounded: bool,
	horiz_speed: float,
	optics_damp: float,
	config: PlayerMovementConfig
) -> Vector2:
	if not AppConfig.head_bob_enabled or AppConfig.reduced_motion or optics_damp <= 0.02:
		return Vector2.ZERO
	if not is_grounded or horiz_speed < 0.2:
		bob_phase_rad = lerpf(bob_phase_rad, 0.0, clampf(6.0 * delta, 0.0, 1.0))
		return Vector2.ZERO

	bob_phase_rad = fmod(bob_phase_rad + horiz_speed * config.bob_freq_per_mps * delta * TAU * 0.5, TAU)
	var speed_scale: float = clampf(horiz_speed / maxf(config.walk_speed, 0.5), 0.25, 1.35) * optics_damp
	var x_off: float = cos(bob_phase_rad) * config.bob_amp_horizontal_m * speed_scale
	var y_off: float = absf(sin(bob_phase_rad)) * config.bob_amp_vertical_m * speed_scale
	return Vector2(x_off, y_off)


func _clamp_lean_against_walls(
	desired_lean: float,
	world_3d: World3D,
	exclude_rid: RID,
	config: PlayerMovementConfig
) -> float:
	if absf(desired_lean) < 0.02 or world_3d == null or not is_inside_tree():
		return desired_lean
	var space: PhysicsDirectSpaceState3D = world_3d.direct_space_state
	if space == null:
		return desired_lean

	var sign_dir: float = signf(desired_lean)
	var right_world: Vector3 = Basis(Vector3.UP, yaw_rad).x * sign_dir
	var origin: Vector3 = global_position
	var max_dist: float = config.lean_offset_m * absf(desired_lean) + WALL_LEAN_MARGIN_M
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		origin,
		origin + right_world * max_dist,
		AppConfig.LAYER_TERRAIN | AppConfig.LAYER_ENVIRONMENT_STATIC
	)
	if exclude_rid.is_valid():
		query.exclude = [exclude_rid]
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return desired_lean

	var hit_pos: Vector3 = hit.get("position", origin)
	var avail_m: float = maxf(0.0, origin.distance_to(hit_pos) - WALL_LEAN_MARGIN_M)
	var allowed_ratio: float = clampf(avail_m / maxf(config.lean_offset_m, 0.05), 0.0, absf(desired_lean))
	return sign_dir * allowed_ratio


func _ensure_hierarchy() -> void:
	if _head_pivot != null:
		return
	_head_pivot = get_node_or_null("HeadPivot") as Node3D
	if _head_pivot == null:
		_head_pivot = Node3D.new()
		_head_pivot.name = "HeadPivot"
		add_child(_head_pivot)

	camera = _head_pivot.get_node_or_null("PlayerCamera3D") as Camera3D
	if camera == null:
		camera = Camera3D.new()
		camera.name = "PlayerCamera3D"
		camera.fov = AppConfig.base_fov_deg
		camera.near = 0.05
		camera.far = 4500.0
		_head_pivot.add_child(camera)
		var pcam_script: Script = load("res://addons/phantom_camera/scripts/phantom_camera_host/phantom_camera_host.gd") as Script
		if pcam_script != null:
			var host: Node = pcam_script.new() as Node
			host.name = "PhantomCameraHost"
			camera.add_child(host)

	equipment_rig = _head_pivot.get_node_or_null("EquipmentRig") as PlayerEquipmentRig
	if equipment_rig == null:
		equipment_rig = PlayerEquipmentRig.new()
		equipment_rig.name = "EquipmentRig"
		_head_pivot.add_child(equipment_rig)

	flashlight = camera.get_node_or_null("Flashlight") as PlayerFlashlight
	if flashlight == null:
		flashlight = PlayerFlashlight.new()
		flashlight.name = "Flashlight"
		camera.add_child(flashlight)

	interactor = _head_pivot.get_node_or_null("PlayerInteractor") as PlayerInteractor
	if interactor == null:
		interactor = PlayerInteractor.new()
		interactor.name = "PlayerInteractor"
		_head_pivot.add_child(interactor)
