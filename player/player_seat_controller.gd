class_name PlayerSeatController
extends Node
## Sit / stand flow for benches, porch chairs, blind viewing ports and fixed tower
## telescopes (`Signals.seat_requested`, `Signals.optics_view_requested`). Places the
## eye exactly on the requested transform, clamps the look around the seat heading,
## drives telescope zoom (mouse wheel / + -) and stands the player back up on `E`.
## The cruiser wheel is owned by the game bootstrap and only shares `set_seated()`.

const SCOPE_KIND: StringName = &"scope"
const STAND_GUARD_SEC: float = 0.3
const ZOOM_STEP: float = 1.25
const ZOOM_SMOOTH_PER_SEC: float = 7.0

var player: PlayerController
var active: bool = false
var seat_kind: StringName = &""
var scope_id: StringName = &""
var eye_height_m: float = 1.2
var magnification: float = 1.0
var target_magnification: float = 1.0

var _exit_world: Vector3 = Vector3.ZERO
var _body_world: Vector3 = Vector3.ZERO
var _zoom_min: float = 1.0
var _zoom_max: float = 1.0
var _guard_sec: float = 0.0
var _mag_emit_accum: float = 0.0


func _ready() -> void:
	Signals.seat_requested.connect(_on_seat_requested)
	Signals.optics_view_requested.connect(_on_optics_view_requested)


func _exit_tree() -> void:
	if Signals.seat_requested.is_connected(_on_seat_requested):
		Signals.seat_requested.disconnect(_on_seat_requested)
	if Signals.optics_view_requested.is_connected(_on_optics_view_requested):
		Signals.optics_view_requested.disconnect(_on_optics_view_requested)


## Called by the player while seated. Returns true when the seat consumed the frame.
func tick(delta: float, wants_stand: bool) -> bool:
	if not active or player == null:
		return false
	_guard_sec = maxf(_guard_sec - delta, 0.0)
	# Pin the body: the frame we sat down still ran one move_and_slide with collision on.
	player.global_position = _body_world
	player.velocity = Vector3.ZERO
	if seat_kind == SCOPE_KIND:
		_tick_zoom(delta)
	player.camera_rig.tick_seated(delta, eye_height_m)
	if wants_stand and _guard_sec <= 0.0:
		stand_up()
	return true


func stand_up() -> void:
	if not active or player == null:
		return
	var was_kind: StringName = seat_kind
	active = false
	player.camera_rig.clear_look_anchor()
	player.set_seated(false)
	player.global_position = _exit_world
	player.velocity = Vector3.ZERO
	if was_kind == SCOPE_KIND:
		Signals.optics_view_changed.emit(false, scope_id, 1.0)
	seat_kind = &""
	scope_id = &""
	Signals.player_seat_changed.emit(false, was_kind)


func _unhandled_input(event: InputEvent) -> void:
	if not active or seat_kind != SCOPE_KIND:
		return
	var dir: int = 0
	if event is InputEventMouseButton and event.is_pressed():
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			dir = 1
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			dir = -1
	elif event is InputEventKey and event.is_pressed() and not event.is_echo():
		var k: Key = (event as InputEventKey).keycode
		if k == KEY_EQUAL or k == KEY_KP_ADD:
			dir = 1
		elif k == KEY_MINUS or k == KEY_KP_SUBTRACT:
			dir = -1
	if dir != 0:
		step_zoom(dir)
		get_viewport().set_input_as_handled()


func step_zoom(dir: int) -> void:
	var factor: float = ZOOM_STEP if dir > 0 else 1.0 / ZOOM_STEP
	target_magnification = clampf(target_magnification * factor, _zoom_min, _zoom_max)


## Seat with an explicit eye height (the tripod stands the player upright, #12).
func sit_custom(eye_world: Transform3D, exit_world: Vector3, yaw_limit_deg: float, pitch_limit_deg: float, kind: StringName, eye_h: float) -> bool:
	return _sit(eye_world, exit_world, yaw_limit_deg, pitch_limit_deg, kind, eye_h)


func _sit(eye_world: Transform3D, exit_world: Vector3, yaw_limit_deg: float, pitch_limit_deg: float, kind: StringName, eye_h: float = -1.0) -> bool:
	if active or player == null or player.is_seated:
		return false
	active = true
	seat_kind = kind
	_exit_world = exit_world
	_guard_sec = STAND_GUARD_SEC
	player.set_seated(true)
	# Seated eye height: the body rests one crouch-eye below the requested eye point.
	eye_height_m = eye_h if eye_h > 0.0 else player.movement_config.crouching_eye_height
	_body_world = eye_world.origin - Vector3(0.0, eye_height_m, 0.0)
	player.global_position = _body_world
	var fwd: Vector3 = -eye_world.basis.z
	var anchor_yaw: float = atan2(-fwd.x, -fwd.z)
	player.camera_rig.yaw_rad = anchor_yaw
	player.camera_rig.pitch_rad = 0.0
	player.camera_rig.set_look_anchor(anchor_yaw, deg_to_rad(yaw_limit_deg), deg_to_rad(pitch_limit_deg))
	player.camera_rig.current_eye_height = eye_height_m
	Signals.player_seat_changed.emit(true, kind)
	return true


func _on_seat_requested(eye_world: Transform3D, exit_world: Vector3, yaw_limit_deg: float, kind: StringName) -> void:
	if _sit(eye_world, exit_world, yaw_limit_deg, 70.0, kind):
		Signals.hud_toast_requested.emit("Seated · E to stand up")


func _on_optics_view_requested(
	p_scope_id: StringName, eye_world: Transform3D, pan_deg: float, tilt_deg: float, zoom_min: float, zoom_max: float
) -> void:
	var exit_world: Vector3 = player.global_position if player != null else eye_world.origin
	if not _sit(eye_world, exit_world, pan_deg, tilt_deg, SCOPE_KIND):
		return
	scope_id = p_scope_id
	_zoom_min = maxf(zoom_min, 1.0)
	_zoom_max = maxf(zoom_max, _zoom_min)
	magnification = _zoom_min
	target_magnification = _zoom_min
	player.camera_rig.fov_override_deg = _fov_for_magnification(magnification)
	Signals.optics_view_changed.emit(true, scope_id, magnification)
	Signals.hud_toast_requested.emit("Telescope · mouse wheel to zoom · E to step back")


func _tick_zoom(delta: float) -> void:
	var t: float = clampf(ZOOM_SMOOTH_PER_SEC * delta, 0.0, 1.0)
	# Interpolate in log space so every zoom step feels the same.
	magnification = exp(lerpf(log(magnification), log(target_magnification), t))
	player.camera_rig.fov_override_deg = _fov_for_magnification(magnification)
	_mag_emit_accum += delta
	if _mag_emit_accum >= 0.1:
		_mag_emit_accum = 0.0
		Signals.optics_view_changed.emit(true, scope_id, magnification)


## True optical magnification: tan(fov/2) shrinks by the magnification factor.
static func _fov_for_magnification(mag: float) -> float:
	var base_half: float = deg_to_rad(AppConfig.base_fov_deg) * 0.5
	return rad_to_deg(2.0 * atan(tan(base_half) / maxf(mag, 1.0)))
