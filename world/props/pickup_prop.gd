class_name PickupProp
extends InteractableProp
## Collectable world item (the photographer's backpack at camp). `[E]` emits
## `Signals.item_picked_up`, plays the strap rustle, toasts and removes the prop.

@export var item_id: StringName = &"photographer_backpack"
@export var display_name: String = "Photographer's backpack"
@export var pickup_message: String = ""

var picked_up: bool = false


func can_interact() -> bool:
	return not picked_up


func on_player_interact(actor: Node3D) -> void:
	if picked_up:
		return
	times_interacted += 1
	last_interactor = actor
	picked_up = true
	Signals.item_picked_up.emit(item_id, display_name, global_position)
	Signals.ui_feedback_requested.emit(&"strap")
	var msg: String = pickup_message if not pickup_message.is_empty() else "Picked up: %s" % display_name
	Signals.hud_toast_requested.emit(msg)
	collision_layer = 0
	visible = false
	queue_free()
