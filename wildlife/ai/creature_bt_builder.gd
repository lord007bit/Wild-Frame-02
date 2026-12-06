class_name CreatureBtBuilder
extends RefCounted
## Constructs the `LimboAI` `BehaviorTree` combining reactive alert preemption
## (`Flee` > `Alert Vigilance` > `Curious/Suspicious Investigate`) with the
## utility-scored ecological need selector (`wildlife/ai/`, PLAN.md §4.1, §4.3).


static func build_species_behavior_tree() -> BehaviorTree:
	var root := BTDynamicSelector.new()
	root.custom_name = "WildlifeReactiveUtilityRoot"

	var flee_seq := BTSequence.new()
	flee_seq.custom_name = "FleeBranch"
	flee_seq.add_child(BTCondAlertState.new().configure([&"flee"]))
	flee_seq.add_child(BTActFleeThreat.new())
	root.add_child(flee_seq)

	var alert_seq := BTSequence.new()
	alert_seq.custom_name = "AlertVigilanceBranch"
	alert_seq.add_child(BTCondAlertState.new().configure([&"alert"]))
	alert_seq.add_child(BTActVigilanceScan.new())
	root.add_child(alert_seq)

	var invest_seq := BTSequence.new()
	invest_seq.custom_name = "InvestigateBranch"
	invest_seq.add_child(BTCondAlertState.new().configure([&"curious", &"suspicious"]))
	invest_seq.add_child(BTActInvestigate.new())
	root.add_child(invest_seq)

	var calm_utility := BTActEcologicalUtility.new()
	calm_utility.custom_name = "EcologicalUtilityBrain"
	root.add_child(calm_utility)

	var tree := BehaviorTree.new()
	tree.description = "WILD FRAME Stage 3 LimboAI Reactive + Utility Behavior Tree"
	tree.root_task = root
	return tree
