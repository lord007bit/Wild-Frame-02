class_name BTActVigilanceScan
extends BTAction
## LimboAI reactive action for `Alert` state: freezes locomotion, turns head
## toward stimulus, and scans intently (`PLAN.md` §4.3).


func _tick(delta: float) -> int:
	if agent == null or blackboard == null:
		return BT.FAILURE
	var stim: Vector3 = blackboard.get_var(&"stimulus_pos", Vector3.ZERO, false) as Vector3
	agent.call(&"steer_vigilance_step", delta, stim)
	return BT.RUNNING
