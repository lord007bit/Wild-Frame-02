class_name PlayerInteractor
extends Node3D
## Context-sensitive first-person interaction raycast (PLAN.md §3.2, §18).
## Detects field stations, trail boards, blinds, tower telescopes, and camp props
## on collision layer `interactable` without coupling to `world/` scripts.

const DEFAULT_REACH_M: float = 2.6

var focused_target: Object = null
var focused_target_id: StringName = &""
var focused_prompt: String = ""
var focused_kind: StringName = &"generic"
var interaction_count: int = 0

var _ray: RayCast3D


func _ready() -> void:
	_ray = RayCast3D.new()
	_ray.name = "InteractionRay"
	_ray.target_position = Vector3(0.0, 0.0, -DEFAULT_REACH_M)
	_ray.collision_mask = AppConfig.LAYER_INTERACTABLE
	_ray.collide_with_areas = true
	_ray.collide_with_bodies = true
	_ray.enabled = true
	add_child(_ray)


func update_focus() -> void:
	if _ray == null:
		return
	_ray.force_raycast_update()
	if not _ray.is_colliding():
		_set_focus(null, &"", "", &"generic")
		return

	var collider: Object = _ray.get_collider()
	if collider == null:
		_set_focus(null, &"", "", &"generic")
		return

	var target_id: StringName = _extract_meta_string_name(collider, &"interact_id", &"prop")
	var kind: StringName = _extract_meta_string_name(collider, &"interact_kind", &"inspect")
	var prompt: String = "Inspect"
	if collider.has_method("get_interaction_prompt"):
		prompt = str(collider.call("get_interaction_prompt"))
	elif collider.has_meta(&"interact_prompt"):
		prompt = str(collider.get_meta(&"interact_prompt"))

	_set_focus(collider, target_id, prompt, kind)


func try_interact(actor: Node3D) -> bool:
	update_focus()
	if focused_target == null or focused_target_id == &"":
		return false

	var hit_pos: Vector3 = _ray.get_collision_point() if _ray != null and _ray.is_colliding() else global_position
	if focused_target.has_method("on_player_interact"):
		focused_target.call("on_player_interact", actor)

	interaction_count += 1
	Signals.interaction_performed.emit(focused_target_id, focused_kind, hit_pos)
	Signals.noise_emitted.emit(hit_pos, 0.06, &"interact_touch")
	return true


func _set_focus(target: Object, target_id: StringName, prompt: String, kind: StringName) -> void:
	if target == focused_target and prompt == focused_prompt:
		return
	focused_target = target
	focused_target_id = target_id
	focused_prompt = prompt
	focused_kind = kind
	var has_target: bool = focused_target != null and focused_target_id != &""
	Signals.interaction_prompt_changed.emit(focused_prompt, focused_target_id, has_target)


func _extract_meta_string_name(obj: Object, key: StringName, fallback: StringName) -> StringName:
	if obj.has_meta(key):
		return StringName(str(obj.get_meta(key)))
	return fallback
