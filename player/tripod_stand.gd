class_name TripodStand
extends StaticBody3D
## Interactable collider for the planted tripod (#12): `E` on it mounts the camera.
## Only on the interactable layer, so the player never bumps into it.

var mount: TripodMount

var _shape: CollisionShape3D


func _ready() -> void:
	collision_layer = AppConfig.LAYER_INTERACTABLE
	collision_mask = 0
	set_meta(&"interact_id", &"planted_tripod")
	set_meta(&"interact_kind", &"tripod")
	_shape = CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.32
	cyl.height = 1.5
	_shape.shape = cyl
	_shape.position = Vector3(0.0, 0.75, 0.0)
	add_child(_shape)


func set_collision_enabled(on: bool) -> void:
	if _shape != null:
		_shape.disabled = not on


func can_interact() -> bool:
	return mount != null and mount.is_standing and not mount.is_mounted()


func get_interaction_prompt() -> String:
	return "Mount camera on tripod"


func on_player_interact(_actor: Node3D) -> void:
	if mount != null:
		mount.mount()
