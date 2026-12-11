class_name InteractableProp
extends StaticBody3D
## World-space interactable field prop (`LAYER_INTERACTABLE`) for trail boards,
## camp stations, observation telescopes, and blinds (PLAN.md §3.2, §18).
## Every `[E]` press gives feedback: a UI tick plus a toast for the plain inspect kinds
## (field stations, trail boards) so the key never feels dead. Subclasses add behaviour.

@export var interact_id: StringName = &"trail_board"
@export var interact_kind: StringName = &"info_board"
@export var prompt_label: String = "Read trail board"
## Optional text shown when the prop is inspected (field-station blurbs, trail boards).
@export var inspect_text: String = ""
## When false the body is only on `LAYER_INTERACTABLE` (no movement blocking).
@export var blocks_movement: bool = true

var times_interacted: int = 0
var last_interactor: Node3D = null


func _ready() -> void:
	collision_layer = AppConfig.LAYER_INTERACTABLE
	if blocks_movement:
		collision_layer |= AppConfig.LAYER_ENVIRONMENT_STATIC
	collision_mask = 0
	set_meta(&"interact_id", interact_id)
	set_meta(&"interact_kind", interact_kind)
	set_meta(&"interact_prompt", prompt_label)


func get_interaction_prompt() -> String:
	return prompt_label


## Changes the prompt live (doors: Open/Close); the interactor re-reads it on refresh.
func set_prompt(text: String) -> void:
	prompt_label = text
	set_meta(&"interact_prompt", text)


func on_player_interact(actor: Node3D) -> void:
	times_interacted += 1
	last_interactor = actor
	_default_feedback()


func _default_feedback() -> void:
	match interact_kind:
		&"inspect_poi":
			Signals.poi_inspected.emit(interact_id, global_position)
			var blurb: String = inspect_text if not inspect_text.is_empty() else prompt_label.trim_prefix("Inspect ")
			Signals.hud_toast_requested.emit("Field station · %s" % blurb)
			Signals.ui_feedback_requested.emit(&"page")
		&"info_board":
			var text: String = inspect_text if not inspect_text.is_empty() else prompt_label
			Signals.hud_toast_requested.emit(text)
			Signals.ui_feedback_requested.emit(&"page")
		_:
			Signals.ui_feedback_requested.emit(&"tick")
