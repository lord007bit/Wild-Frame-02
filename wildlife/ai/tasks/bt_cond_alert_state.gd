class_name BTCondAlertState
extends BTCondition
## LimboAI condition succeeding when Blackboard `"alert_state"` matches one of
## `allowed_states` (`wildlife/ai/tasks/`).

@export var allowed_states: Array[StringName] = []


func configure(states: Array[StringName]) -> BTCondAlertState:
	allowed_states = states
	return self


func _tick(_delta: float) -> int:
	if blackboard == null:
		return BT.FAILURE
	var cur: StringName = blackboard.get_var(&"alert_state", &"calm", false) as StringName
	return BT.SUCCESS if allowed_states.has(cur) else BT.FAILURE
