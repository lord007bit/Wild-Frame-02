class_name TrackingClueProp
extends InteractableProp
## Interactive 3D wildlife sign (footprint track, scat/droppings, or antler rub)
## placed along biome game trails (`res://world/props/`, PLAN.md §7.3, §13 Stage 5, §23).
## Emits `Signals.tracking_clue_inspected` when examined with `[E]`.

@export var species_id: StringName = &"roe_deer"
@export var clue_kind: StringName = &"tracks"
@export var age_minutes: float = 12.0
@export var heading_xz: Vector2 = Vector2(0.0, -1.0)


func _ready() -> void:
	# Keep on LAYER_INTERACTABLE only so player foot capsules walk smoothly over ground prints
	collision_layer = AppConfig.LAYER_INTERACTABLE
	collision_mask = 0
	set_meta(&"interact_id", interact_id)
	set_meta(&"interact_kind", interact_kind)
	set_meta(&"interact_prompt", prompt_label)


func on_player_interact(actor: Node3D) -> void:
	super.on_player_interact(actor)
	Signals.tracking_clue_inspected.emit(
		interact_id,
		species_id,
		clue_kind,
		age_minutes,
		heading_xz
	)
