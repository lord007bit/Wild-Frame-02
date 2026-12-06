class_name BTActFleeThreat
extends BTAction
## LimboAI reactive action driving species-specific flight away from threat:
## zig-zag bolt evasion for European Hare, airborne takeoff for Grey Heron,
## and alarm-bounding flight for Roe Deer & Red Fox (`PLAN.md` §4.3, §8.3).

var _flee_elapsed: float = 0.0


func _enter() -> void:
	_flee_elapsed = 0.0
	if agent != null and agent.has_method(&"on_enter_flee"):
		agent.call(&"on_enter_flee")


func _tick(delta: float) -> int:
	if agent == null or blackboard == null:
		return BT.FAILURE
	_flee_elapsed += delta
	var threat_pos: Vector3 = blackboard.get_var(&"stimulus_pos", Vector3.ZERO, false) as Vector3
	agent.call(&"steer_flee_step", delta, threat_pos, _flee_elapsed)
	return BT.RUNNING
