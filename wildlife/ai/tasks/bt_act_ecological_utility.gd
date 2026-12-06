class_name BTActEcologicalUtility
extends BTAction
## LimboAI utility-scored calm behavior selector (`graze`/`stalk_forage`,
## `drink`/`fish_stalk`, `rest`, `herd`/`flock`, `roam`). Modulated by circadian
## phase (`GameClock`), physiological needs, social neighbors, seeded jitter,
## and anti-repetition penalties so animals NEVER fall into fixed A-B-A-B loops
## (`PLAN.md` §4.3, §13 Stage 3, §14, §23).

var _active_choice: StringName = &""
var _choice_remaining_sec: float = 0.0
var _recent_history: Array[StringName] = []


func _enter() -> void:
	_choice_remaining_sec = 0.0


func _tick(delta: float) -> int:
	if agent == null:
		return BT.FAILURE
	_choice_remaining_sec -= delta
	if _choice_remaining_sec <= 0.0 or _active_choice == &"":
		_pick_next_utility_behavior()
	agent.call(&"execute_ecological_behavior_step", delta, _active_choice)
	return BT.RUNNING


func _pick_next_utility_behavior() -> void:
	var scores: Dictionary = agent.call(&"compute_ecological_utility_scores", _recent_history) as Dictionary
	var best_id: StringName = &"roam"
	var best_score: float = -999.0
	for key: Variant in scores.keys():
		var cand: StringName = key as StringName
		var val: float = float(scores[cand])
		if val > best_score:
			best_score = val
			best_id = cand

	_active_choice = best_id
	_recent_history.append(best_id)
	if _recent_history.size() > 4:
		_recent_history.pop_front()

	_choice_remaining_sec = float(agent.call(&"begin_ecological_behavior", best_id))
