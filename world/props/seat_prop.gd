class_name SeatProp
extends InteractableProp
## Sit-down spot: bench, porch chair, blind viewing port or pop-up blind interior.
## `[E]` asks the player (via `Signals.seat_requested`) to place the eye at `eye_local`
## facing the prop's local -Z (rotated by `eye_yaw_deg`), with the head free to turn
## `yaw_limit_deg` either side. `[E]` again stands the player up at `exit_local`.

@export var seat_kind: StringName = &"bench"
## Eye position in prop-local space (seated eye ~1.0-1.2 m above the floor).
@export var eye_local: Vector3 = Vector3(0.0, 1.15, 0.0)
@export var eye_yaw_deg: float = 0.0
@export var exit_local: Vector3 = Vector3(0.0, 0.05, 0.9)
@export var yaw_limit_deg: float = 100.0

var occupied: bool = false
var _pending: bool = false


func _ready() -> void:
	if interact_kind == &"info_board":
		interact_kind = &"seat"
	super._ready()
	Signals.player_seat_changed.connect(_on_player_seat_changed)


func _exit_tree() -> void:
	if Signals.player_seat_changed.is_connected(_on_player_seat_changed):
		Signals.player_seat_changed.disconnect(_on_player_seat_changed)


func can_interact() -> bool:
	return not occupied


func on_player_interact(actor: Node3D) -> void:
	times_interacted += 1
	last_interactor = actor
	Signals.ui_feedback_requested.emit(&"strap")
	_pending = true
	Signals.seat_requested.emit(get_eye_world_transform(), get_exit_world_position(), yaw_limit_deg, seat_kind)
	_pending = false


func get_eye_world_transform() -> Transform3D:
	var local := Transform3D(Basis(Vector3.UP, deg_to_rad(eye_yaw_deg)), eye_local)
	return global_transform * local


func get_exit_world_position() -> Vector3:
	return global_transform * exit_local


func _on_player_seat_changed(is_seated: bool, _kind: StringName) -> void:
	# Signals are synchronous: the seat controller answers inside `seat_requested.emit`.
	occupied = is_seated and _pending
