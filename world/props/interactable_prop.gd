class_name InteractableProp
extends StaticBody3D
## World-space interactable field prop (`LAYER_INTERACTABLE`) for trail boards,
## camp stations, observation telescopes, and blinds (PLAN.md §3.2, §18).

@export var interact_id: StringName = &"trail_board"
@export var interact_kind: StringName = &"info_board"
@export var prompt_label: String = "Read trail board"

var times_interacted: int = 0
var last_interactor: Node3D = null


func _ready() -> void:
	collision_layer = AppConfig.LAYER_INTERACTABLE | AppConfig.LAYER_ENVIRONMENT_STATIC
	collision_mask = 0
	set_meta(&"interact_id", interact_id)
	set_meta(&"interact_kind", interact_kind)
	set_meta(&"interact_prompt", prompt_label)


func get_interaction_prompt() -> String:
	return prompt_label


func on_player_interact(actor: Node3D) -> void:
	times_interacted += 1
	last_interactor = actor
