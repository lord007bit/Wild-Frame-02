class_name BTActInvestigate
extends BTAction
## LimboAI reactive action for `Curious` & `Suspicious` states: curious species
## (Red Fox) cautiously stalk partway toward a sound/stimulus to investigate,
## while wary prey crane & inspect from safe stand-off distance (`PLAN.md` §4.2, §4.3).


func _tick(delta: float) -> int:
	if agent == null or blackboard == null:
		return BT.FAILURE
	var stim: Vector3 = blackboard.get_var(&"stimulus_pos", Vector3.ZERO, false) as Vector3
	var alert_id: StringName = blackboard.get_var(&"alert_state", &"curious", false) as StringName
	agent.call(&"steer_investigate_step", delta, stim, alert_id)
	return BT.RUNNING
