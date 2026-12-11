class_name TripodMount
extends Node
## Real tripod mount (playtest #12, X7). `T` plants the tripod just ahead of the player
## and mounts the camera on its head: the body is locked behind it, the head pans/tilts
## within the head's limits and handheld sway and wind buffeting go to zero. Moving, `E`
## or jumping steps off and leaves the tripod standing (with a prompt); `E` on it mounts
## again and `T` near it packs it up. It is only packed automatically when the player has
## walked far away, and that is announced.

const SEAT_KIND: StringName = &"tripod"
const STAND_AHEAD_M: float = 0.42
const PACK_REACH_M: float = 3.0
const AUTO_RECOVER_M: float = 80.0
const PAN_LIMIT_DEG: float = 150.0
const TILT_LIMIT_DEG: float = 50.0

var player: PlayerController
var is_standing: bool = false
var stand_position: Vector3 = Vector3.ZERO
var stand_yaw_rad: float = 0.0

var _stand: TripodStand
var _quiet_dismount: bool = false


func _ready() -> void:
	Signals.player_seat_changed.connect(_on_player_seat_changed)


func _exit_tree() -> void:
	if Signals.player_seat_changed.is_connected(_on_player_seat_changed):
		Signals.player_seat_changed.disconnect(_on_player_seat_changed)
	if _stand != null and is_instance_valid(_stand):
		_stand.queue_free()


func is_mounted() -> bool:
	return (
		player != null and player.seat_controller != null and player.seat_controller.active
		and player.seat_controller.seat_kind == SEAT_KIND
	)


## `T`: mounted -> step off and pack; standing nearby -> pack; otherwise plant and mount.
func on_tripod_key() -> void:
	if player == null:
		return
	if is_mounted():
		pack(true)
		return
	if is_standing and _flat_distance(player.global_position, stand_position) <= PACK_REACH_M:
		pack(true)
		return
	if is_standing:
		pack(false)
		Signals.hud_toast_requested.emit("Tripod moved to your position")
	deploy_and_mount()


func deploy_and_mount() -> bool:
	if player == null or not player.is_on_floor():
		Signals.hud_toast_requested.emit("Stand on firm ground to plant the tripod")
		return false
	stand_yaw_rad = player.camera_rig.yaw_rad
	stand_position = player.global_position + _forward(stand_yaw_rad) * STAND_AHEAD_M
	is_standing = true
	_ensure_stand()
	_stand.global_position = stand_position
	_stand.rotation = Vector3(0.0, stand_yaw_rad, 0.0)
	_stand.visible = true
	_stand.set_collision_enabled(true)
	player.camera_rig.equipment_rig.set_tripod_marker(true, stand_position, stand_yaw_rad)
	Signals.noise_emitted.emit(stand_position, 0.24, &"tripod_deploy")
	return mount()


## Mounts the camera on the planted tripod: the eye sits right behind the head.
func mount() -> bool:
	if player == null or not is_standing or is_mounted():
		return false
	var eye_h: float = player.movement_config.standing_eye_height
	var body: Vector3 = stand_position - _forward(stand_yaw_rad) * STAND_AHEAD_M
	var eye := Transform3D(Basis(Vector3.UP, stand_yaw_rad), body + Vector3(0.0, eye_h, 0.0))
	if not player.seat_controller.sit_custom(eye, body, PAN_LIMIT_DEG, TILT_LIMIT_DEG, SEAT_KIND, eye_h):
		return false
	var rig: PlayerEquipmentRig = player.camera_rig.equipment_rig
	rig.set_tripod_mounted(true, stand_position)
	if rig.active_equipment == PlayerEquipmentRig.EQUIP_NONE:
		rig.set_requested_equipment(PlayerEquipmentRig.EQUIP_CAMERA, body)
	Signals.hud_toast_requested.emit("Camera on the tripod · mouse pans the head · move or E to step off · T packs it")
	return true


func pack(announce: bool) -> void:
	if is_mounted():
		_quiet_dismount = true
		player.seat_controller.stand_up()
		_quiet_dismount = false
	if not is_standing:
		return
	is_standing = false
	if _stand != null:
		_stand.visible = false
		_stand.set_collision_enabled(false)
	if player != null:
		player.camera_rig.equipment_rig.set_tripod_marker(false, stand_position, stand_yaw_rad)
	Signals.noise_emitted.emit(stand_position, 0.16, &"tripod_pack")
	if announce:
		Signals.hud_toast_requested.emit("Tripod packed")


func tick(_delta: float) -> void:
	if not is_standing or player == null or is_mounted():
		return
	if _flat_distance(player.global_position, stand_position) > AUTO_RECOVER_M:
		pack(false)
		Signals.hud_toast_requested.emit("You left the tripod behind, so it was packed into your kit")


func _on_player_seat_changed(seated: bool, kind: StringName) -> void:
	if seated or kind != SEAT_KIND or player == null:
		return
	player.camera_rig.equipment_rig.set_tripod_mounted(false, stand_position)
	if not _quiet_dismount and is_standing:
		Signals.hud_toast_requested.emit("Tripod left standing · E on it to mount · T nearby packs it")


func _ensure_stand() -> void:
	if _stand != null and is_instance_valid(_stand):
		return
	_stand = TripodStand.new()
	_stand.name = "PlantedTripodStand"
	_stand.mount = self
	_stand.top_level = true
	add_child(_stand)


static func _forward(yaw: float) -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
