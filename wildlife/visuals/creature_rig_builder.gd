class_name CreatureRigBuilder
extends RefCounted
## Builds visual creature rigs (`res://wildlife/visuals/`, PLAN.md §4.1, §8.3, §13 Stage 6):
## - Loads the repaired, canonical `-Z` grounded skeletal `.glb` models for all 18
##   rigged species (10 Stage 6 heroes + 8 Stage 7 additions: kingfisher, eagle-owl,
##   robin, red squirrel, otter, badger, common frog, great spotted woodpecker),
##   configures looping `AnimationPlayer` clips, and blends clips from AI state/speed.
## - Retains procedural articulated fallback rigs if a custom test species lacks a `.glb`.

const MODEL_PATHS: Dictionary = {
	&"roe_deer": "res://wildlife/models/roe_deer.glb",
	&"red_deer": "res://wildlife/models/red_deer.glb",
	&"red_fox": "res://wildlife/models/red_fox.glb",
	&"eurasian_lynx": "res://wildlife/models/eurasian_lynx.glb",
	&"eurasian_moose": "res://wildlife/models/eurasian_moose.glb",
	&"european_hare": "res://wildlife/models/european_hare.glb",
	&"grey_heron": "res://wildlife/models/grey_heron.glb",
	&"wild_boar": "res://wildlife/models/wild_boar.glb",
	&"mallard": "res://wildlife/models/mallard.glb",
	&"white_tailed_eagle": "res://wildlife/models/white_tailed_eagle.glb",
	&"common_kingfisher": "res://wildlife/models/common_kingfisher.glb",
	&"eurasian_eagle_owl": "res://wildlife/models/eurasian_eagle_owl.glb",
	&"european_robin": "res://wildlife/models/european_robin.glb",
	&"red_squirrel": "res://wildlife/models/red_squirrel.glb",
	&"eurasian_otter": "res://wildlife/models/eurasian_otter.glb",
	&"european_badger": "res://wildlife/models/european_badger.glb",
	&"common_frog": "res://wildlife/models/common_frog.glb",
	&"great_spotted_woodpecker": "res://wildlife/models/great_spotted_woodpecker.glb",
}

## Stage 8 (A3): the frog and woodpecker GLBs ship one clip each (frog: breathing
## idle; woodpecker: continuous wingbeat). Used for every behaviour, the frog slid while
## moving and the woodpecker flapped while perched, so both get procedural states.
const PROC_CLIP_PERCH: StringName = &"procedural_perch"
const PROC_CLIP_HOP: StringName = &"procedural_hop"
const WOODPECKER_HEAD_BONE: String = "Bone.003_6"
const FROG_THIGH_BONES: Array[String] = ["back leg up-l_7", "back leg up-r_10"]
const FROG_AIR_FRACTION: float = 0.55

const CLIP_MAPS: Dictionary = {
	&"roe_deer": {
		&"idle": "Standing idle",
		&"rest": "Standing idle",
		&"walk": "Walk",
		&"trot": "Trot",
		&"run": "Run",
		&"graze": "Graze",
		&"drink": "Drink",
		&"alert": "Alert",
	},
	&"red_deer": {
		&"idle": "01_Standing_Idle",
		&"rest": "00_Neutral_Standing_Pose",
		&"walk": "05_Walk_Cycle",
		&"trot": "06_Trot_Cycle",
		&"run": "08_Gallop_Full_Speed",
		&"graze": "10_Meadow_Grazing",
		&"drink": "11_Stream_Drinking",
		&"alert": "02_Alert_Posture",
	},
	&"red_fox": {
		&"idle": "Idle",
		&"rest": "Sit_Idle",
		&"walk": "Walk",
		&"trot": "Trot",
		&"run": "Run_Gallop",
		&"graze": "Sniff_Ground",
		&"drink": "Sniff_Ground",
		&"alert": "Look_Around",
	},
	&"eurasian_lynx": {
		&"idle": "Idle",
		&"rest": "Idle",
		&"walk": "Walk",
		&"trot": "Trot",
		&"run": "Run",
		&"graze": "Walk",
		&"drink": "Idle",
		&"alert": "Idle",
	},
	&"eurasian_moose": {
		&"idle": "Standing idle",
		&"rest": "Standing idle",
		&"walk": "Walk",
		&"trot": "Trot",
		&"run": "Gallop",
		&"graze": "Grazing",
		&"drink": "Drinking",
		&"alert": "Head turn",
	},
	&"european_hare": {
		&"idle": "01_Neutral_Standing",
		&"rest": "10_Sitting",
		&"walk": "06_Walking",
		&"trot": "07_Hopping",
		&"run": "09_Sprinting",
		&"graze": "03_Sniffing",
		&"drink": "03_Sniffing",
		&"alert": "02_Alert_Idle",
	},
	&"grey_heron": {
		&"idle": "Idle_Standing",
		&"rest": "Neutral_Standing_Folded",
		&"walk": "Walk_Cycle",
		&"trot": "Slow_Stalking",
		&"run": "Flight_Flapping",
		&"fly": "Flight_Flapping",
		&"graze": "Slow_Stalking",
		&"drink": "Neck_Extend_Strike",
		&"alert": "Head_Scan_Bill",
	},
	&"wild_boar": {
		&"idle": "Idle",
		&"rest": "Idle",
		&"walk": "Walk",
		&"trot": "Trot",
		&"run": "Run",
		&"graze": "Rooting",
		&"drink": "Sniff",
		&"alert": "LookAround",
	},
	&"mallard": {
		&"idle": "idle",
		&"rest": "preen",
		&"walk": "waddle",
		&"trot": "walk",
		&"run": "flight",
		&"fly": "flight",
		&"swim": "swim",
		&"graze": "bill",
		&"drink": "swim",
		&"alert": "look",
	},
	&"white_tailed_eagle": {
		&"idle": "Idle_Stand",
		&"rest": "Pose_Rest_Folded",
		&"walk": "Walk",
		&"trot": "Wing_Spread",
		&"run": "Flap_Powerful",
		&"fly": "Soar",
		&"graze": "Idle_Scan",
		&"drink": "Call",
		&"alert": "Idle_Scan",
	},
	&"common_kingfisher": {
		&"idle": "perch",
		&"rest": "idle",
		&"walk": "idle",
		&"trot": "hover",
		&"run": "takeoff",
		&"fly": "flap",
		&"graze": "dive",
		&"drink": "head-turn",
		&"alert": "head-turn",
	},
	&"eurasian_eagle_owl": {
		&"idle": "Idle",
		&"rest": "Blink",
		&"walk": "Walk",
		&"trot": "WingSpread",
		&"run": "Fly",
		&"fly": "Glide",
		&"graze": "HeadTurn",
		&"drink": "EarTufts",
		&"alert": "HeadTurn",
	},
	&"european_robin": {
		&"idle": "Robin_Standing_Idle",
		&"rest": "Robin_Preening",
		&"walk": "Robin_Short_Walk",
		&"trot": "Robin_Hopping",
		&"run": "Robin_Flapping",
		&"fly": "Robin_Flapping",
		&"graze": "Robin_Pecking",
		&"drink": "Robin_Pecking",
		&"alert": "Robin_Head_Turning",
	},
	&"red_squirrel": {
		&"idle": "Idle",
		&"rest": "Sit",
		&"walk": "Walk",
		&"trot": "Hop",
		&"run": "Run",
		&"graze": "Eat",
		&"drink": "Sniff",
		&"alert": "TailFlick",
	},
	&"eurasian_otter": {
		&"idle": "Standing Idle",
		&"rest": "Groom",
		&"walk": "Walk",
		&"trot": "Run",
		&"run": "Run",
		&"swim": "Swim",
		&"graze": "Sniff",
		&"drink": "Float",
		&"alert": "Head Turn",
	},
	&"european_badger": {
		&"idle": "Idle",
		&"rest": "Crouch",
		&"walk": "Walk",
		&"trot": "Trot",
		&"run": "Run",
		&"graze": "Root",
		&"drink": "Sniff",
		&"alert": "Head_Look",
	},
	&"common_frog": {
		&"idle": "Animation",
		&"rest": "Animation",
		&"walk": "Animation",
		&"trot": "Animation",
		&"run": "Animation",
		&"graze": "Animation",
		&"drink": "Animation",
		&"alert": "Animation",
	},
	&"great_spotted_woodpecker": {
		&"idle": "Animation",
		&"rest": "Animation",
		&"walk": "Animation",
		&"trot": "Animation",
		&"run": "Animation",
		&"fly": "Animation",
		&"graze": "Animation",
		&"drink": "Animation",
		&"alert": "Animation",
	},
}


static func build_visual_rig(species: SpeciesResource) -> Dictionary:
	var root := Node3D.new()
	root.name = "VisualRig"

	if species != null and MODEL_PATHS.has(species.species_id):
		var glb_path: String = str(MODEL_PATHS[species.species_id])
		if ResourceLoader.exists(glb_path):
			var packed: PackedScene = load(glb_path) as PackedScene
			if packed != null:
				var glb_inst: Node3D = packed.instantiate() as Node3D
				if glb_inst != null:
					glb_inst.name = "ModelInstance"
					root.add_child(glb_inst)
					var anim_player: AnimationPlayer = _find_animation_player(glb_inst)
					_configure_looping_clips(anim_player)
					var skel: Skeleton3D = _find_skeleton(glb_inst)
					return {
						"root": root,
						"is_glb_rig": true,
						"species_id": species.species_id,
						"model_instance": glb_inst,
						"anim_player": anim_player,
						"skeleton": skel,
						"active_clip": &"",
						"phase": 0.0,
						"sync_speeds": LocomotionTuning.sync_speeds(species),
						"gait": LocomotionTuning.GAIT_IDLE,
					}

	var pri_mat := StandardMaterial3D.new()
	pri_mat.albedo_color = species.primary_coat_color
	pri_mat.roughness = 0.84

	var sec_mat := StandardMaterial3D.new()
	sec_mat.albedo_color = species.secondary_coat_color
	sec_mat.roughness = 0.88

	if species.species_id == &"grey_heron":
		return _build_heron_rig(root, species, pri_mat, sec_mat)
	return _build_quadruped_rig(root, species, pri_mat, sec_mat)


static func animate_rig(
	rig: Dictionary,
	delta: float,
	speed_mps: float,
	behavior_tag: StringName,
	is_airborne_bird: bool,
	is_swimming: bool = false
) -> void:
	if rig.is_empty():
		return
	if bool(rig.get("is_glb_rig", false)):
		_animate_glb_rig(rig, delta, speed_mps, behavior_tag, is_airborne_bird, is_swimming)
		return
	_animate_procedural_rig(rig, delta, speed_mps, behavior_tag, is_airborne_bird)


static func _animate_glb_rig(
	rig: Dictionary,
	_delta: float,
	speed_mps: float,
	behavior_tag: StringName,
	is_airborne_bird: bool,
	is_swimming: bool
) -> void:
	var anim_player: AnimationPlayer = rig.get("anim_player") as AnimationPlayer
	if anim_player == null:
		return
	var sp_id: StringName = rig.get("species_id", &"roe_deer") as StringName
	if _apply_single_clip_override(rig, _delta, speed_mps, behavior_tag, is_airborne_bird):
		return
	var cmap: Dictionary = CLIP_MAPS.get(sp_id, {}) as Dictionary
	var sync: Vector3 = rig.get("sync_speeds", Vector3(1.65, 3.9, 9.2)) as Vector3
	var gait: StringName = LocomotionTuning.select_gait(rig.get("gait", LocomotionTuning.GAIT_IDLE) as StringName, speed_mps, sync)
	rig["gait"] = gait
	var desired_slot: StringName = _select_clip_slot(speed_mps, behavior_tag, is_airborne_bird, is_swimming, cmap, gait)
	var clip_str: String = str(cmap.get(desired_slot, cmap.get(&"idle", "")))
	if clip_str.is_empty() or not anim_player.has_animation(StringName(clip_str)):
		var list: PackedStringArray = anim_player.get_animation_list()
		if list.is_empty():
			return
		clip_str = list[0]

	var target_clip := StringName(clip_str)
	# Per-species sync speeds (#28). The rate goes on `speed_scale` only: passing it as
	# `custom_speed` to play() as well multiplied the two.
	var speed_scale: float = 1.0
	if desired_slot == &"walk" or desired_slot == &"trot" or desired_slot == &"run":
		speed_scale = LocomotionTuning.playback_rate(desired_slot, speed_mps, sync)

	var current_clip: StringName = rig.get("active_clip", &"") as StringName
	if current_clip != target_clip or not anim_player.is_playing():
		anim_player.play(target_clip, 0.3)
		rig["active_clip"] = target_clip
	anim_player.speed_scale = speed_scale


static func _select_clip_slot(
	speed_mps: float,
	behavior_tag: StringName,
	is_airborne_bird: bool,
	is_swimming: bool,
	cmap: Dictionary,
	gait: StringName = &""
) -> StringName:
	if is_airborne_bird and cmap.has(&"fly"):
		return &"run" if behavior_tag == &"flee" else &"fly"
	if is_swimming and cmap.has(&"swim"):
		return &"swim"
	if gait == &"":
		gait = LocomotionTuning.select_gait(LocomotionTuning.GAIT_IDLE, speed_mps, Vector3(1.65, 3.9, 9.2))
	if behavior_tag == &"flee" or gait == LocomotionTuning.GAIT_RUN:
		return &"run"
	if gait == LocomotionTuning.GAIT_TROT:
		return &"trot"
	if gait == LocomotionTuning.GAIT_WALK:
		if behavior_tag == &"graze" or behavior_tag == &"stalk_forage":
			return &"graze" if speed_mps < 0.75 else &"walk"
		return &"walk"
	match behavior_tag:
		&"graze", &"stalk_forage", &"fish_stalk":
			return &"graze"
		&"drink":
			return &"drink"
		&"vigilance", &"investigate":
			return &"alert"
		&"rest":
			return &"rest"
		_:
			return &"idle"


static func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for ch: Node in node.get_children():
		var found: AnimationPlayer = _find_animation_player(ch)
		if found != null:
			return found
	return null


static func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for ch: Node in node.get_children():
		var found: Skeleton3D = _find_skeleton(ch)
		if found != null:
			return found
	return null


static func _configure_looping_clips(anim_player: AnimationPlayer) -> void:
	if anim_player == null:
		return
	# Duplicate shared AnimationLibrary per instance if needed so setting loop_mode never mutates cached subresources weirdly, or set LINEAR loop cleanly on cyclic animations
	for anim_name: String in anim_player.get_animation_list():
		var anim: Animation = anim_player.get_animation(StringName(anim_name))
		if anim != null and anim.loop_mode == Animation.LOOP_NONE:
			anim.loop_mode = Animation.LOOP_LINEAR


static func _animate_procedural_rig(
	rig: Dictionary,
	delta: float,
	speed_mps: float,
	behavior_tag: StringName,
	is_airborne_bird: bool
) -> void:
	var phase: float = float(rig.get("phase", 0.0)) + delta * (2.2 + speed_mps * 2.8)
	rig["phase"] = phase

	var body_pivot: Node3D = rig.get("body_pivot") as Node3D
	var neck_pivot: Node3D = rig.get("neck_pivot") as Node3D
	var legs: Array = rig.get("legs", [])
	var wings: Array = rig.get("wings", [])

	var target_neck_pitch: float = 0.0
	var target_body_y: float = float(rig.get("base_body_y", 0.5))
	match behavior_tag:
		&"graze", &"drink", &"fish_stalk", &"stalk_forage":
			target_neck_pitch = 0.72
		&"rest":
			target_neck_pitch = 0.18
			target_body_y *= 0.48
		&"vigilance", &"investigate":
			target_neck_pitch = -0.28
		&"flee":
			target_neck_pitch = -0.12

	if is_airborne_bird:
		target_body_y += 1.35 + sin(phase * 2.0) * 0.14

	if body_pivot != null:
		body_pivot.position.y = lerpf(body_pivot.position.y, target_body_y, clampf(delta * 7.0, 0.0, 1.0))
	if neck_pivot != null:
		neck_pivot.rotation.x = lerpf(neck_pivot.rotation.x, target_neck_pitch, clampf(delta * 7.5, 0.0, 1.0))

	var stride_amp: float = clampf(speed_mps * 0.14, 0.0, 0.65)
	for i: int in range(legs.size()):
		var leg: Node3D = legs[i] as Node3D
		if leg != null:
			var sign_dir: float = 1.0 if (i % 2 == 0) else -1.0
			leg.rotation.x = sin(phase) * stride_amp * sign_dir

	for w_idx: int in range(wings.size()):
		var wing: Node3D = wings[w_idx] as Node3D
		if wing != null:
			var side: float = -1.0 if w_idx == 0 else 1.0
			if is_airborne_bird:
				wing.scale = Vector3(1.0, 1.0, 1.0)
				wing.rotation.z = side * (0.25 + sin(phase * 2.6) * 0.62)
			else:
				wing.scale = Vector3(0.28, 0.85, 0.9)
				wing.rotation.z = side * -0.18


static func _build_quadruped_rig(
	root: Node3D,
	sp: SpeciesResource,
	pri_mat: StandardMaterial3D,
	sec_mat: StandardMaterial3D
) -> Dictionary:
	var h: float = sp.shoulder_height_m
	var l: float = sp.body_length_m

	var body_pivot := Node3D.new()
	body_pivot.name = "BodyPivot"
	body_pivot.position = Vector3(0.0, h * 0.72, 0.0)
	root.add_child(body_pivot)

	var torso := _make_box("Torso", Vector3(h * 0.42, h * 0.40, l * 0.76), pri_mat)
	body_pivot.add_child(torso)

	var belly := _make_box("Underbelly", Vector3(h * 0.34, h * 0.12, l * 0.68), sec_mat)
	belly.position = Vector3(0.0, -h * 0.18, 0.0)
	body_pivot.add_child(belly)

	var neck_pivot := Node3D.new()
	neck_pivot.name = "NeckPivot"
	neck_pivot.position = Vector3(0.0, h * 0.12, -l * 0.34)
	body_pivot.add_child(neck_pivot)

	var neck := _make_box("Neck", Vector3(h * 0.20, h * 0.34, h * 0.22), pri_mat)
	neck.position = Vector3(0.0, h * 0.14, -h * 0.06)
	neck_pivot.add_child(neck)

	var head := _make_box("Head", Vector3(h * 0.22, h * 0.20, h * 0.34), pri_mat)
	head.position = Vector3(0.0, h * 0.28, -h * 0.18)
	neck_pivot.add_child(head)

	var ear_h: float = h * (0.48 if sp.species_id == &"european_hare" else 0.22)
	for s: float in [-1.0, 1.0]:
		var ear := _make_box("Ear", Vector3(h * 0.06, ear_h, h * 0.08), pri_mat)
		ear.position = Vector3(s * h * 0.09, h * 0.38 + ear_h * 0.4, -h * 0.12)
		neck_pivot.add_child(ear)

	var tail_len: float = l * (0.48 if sp.species_id == &"red_fox" else 0.14)
	var tail := _make_box("Tail", Vector3(h * 0.14, h * 0.14, tail_len), sec_mat if sp.species_id != &"red_fox" else pri_mat)
	tail.position = Vector3(0.0, h * 0.08, l * 0.38 + tail_len * 0.4)
	body_pivot.add_child(tail)

	var legs: Array[Node3D] = []
	var leg_h: float = h * 0.68
	var offsets: Array[Vector3] = [
		Vector3(-h * 0.15, -h * 0.12, -l * 0.26),
		Vector3(h * 0.15, -h * 0.12, -l * 0.26),
		Vector3(h * 0.15, -h * 0.12, l * 0.26),
		Vector3(-h * 0.15, -h * 0.12, l * 0.26),
	]
	for idx: int in range(4):
		var lp := Node3D.new()
		lp.name = "LegPivot_%d" % idx
		lp.position = offsets[idx]
		var limb := _make_box("Limb", Vector3(h * 0.09, leg_h, h * 0.09), pri_mat)
		limb.position = Vector3(0.0, -leg_h * 0.5, 0.0)
		lp.add_child(limb)
		body_pivot.add_child(lp)
		legs.append(lp)

	return {
		"root": root,
		"is_glb_rig": false,
		"body_pivot": body_pivot,
		"neck_pivot": neck_pivot,
		"legs": legs,
		"wings": [],
		"base_body_y": h * 0.72,
		"phase": 0.0,
	}


static func _build_heron_rig(
	root: Node3D,
	sp: SpeciesResource,
	pri_mat: StandardMaterial3D,
	sec_mat: StandardMaterial3D
) -> Dictionary:
	var h: float = sp.shoulder_height_m
	var body_pivot := Node3D.new()
	body_pivot.name = "BodyPivot"
	body_pivot.position = Vector3(0.0, h * 0.58, 0.0)
	root.add_child(body_pivot)

	var torso := _make_box("PlumageBody", Vector3(0.24, 0.26, 0.52), pri_mat)
	torso.rotation.x = -0.22
	body_pivot.add_child(torso)

	var neck_pivot := Node3D.new()
	neck_pivot.name = "NeckPivot"
	neck_pivot.position = Vector3(0.0, 0.12, -0.20)
	body_pivot.add_child(neck_pivot)

	var neck := _make_box("SCurvedNeck", Vector3(0.08, 0.42, 0.09), sec_mat)
	neck.position = Vector3(0.0, 0.20, -0.04)
	neck_pivot.add_child(neck)

	var beak_mat := StandardMaterial3D.new()
	beak_mat.albedo_color = Color(0.84, 0.68, 0.24, 1.0)
	var beak := _make_box("DaggerBill", Vector3(0.04, 0.04, 0.24), beak_mat)
	beak.position = Vector3(0.0, 0.38, -0.18)
	neck_pivot.add_child(beak)

	var legs: Array[Node3D] = []
	for s: float in [-1.0, 1.0]:
		var lp := Node3D.new()
		lp.position = Vector3(s * 0.08, -0.08, 0.02)
		var stilt := _make_box("WadingLeg", Vector3(0.035, h * 0.54, 0.035), beak_mat)
		stilt.position = Vector3(0.0, -h * 0.27, 0.0)
		lp.add_child(stilt)
		body_pivot.add_child(lp)
		legs.append(lp)

	var wings: Array[Node3D] = []
	for ws: float in [-1.0, 1.0]:
		var wp := Node3D.new()
		wp.position = Vector3(ws * 0.11, 0.06, -0.02)
		var blade := _make_box("WingSpan", Vector3(0.68, 0.03, 0.30), pri_mat)
		blade.position = Vector3(ws * 0.34, 0.0, 0.0)
		wp.add_child(blade)
		body_pivot.add_child(wp)
		wings.append(wp)

	return {
		"root": root,
		"is_glb_rig": false,
		"body_pivot": body_pivot,
		"neck_pivot": neck_pivot,
		"legs": legs,
		"wings": wings,
		"base_body_y": h * 0.58,
		"phase": 0.0,
	}


static func _make_box(node_name: String, extents: Vector3, mat: Material) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	inst.name = node_name
	var bm := BoxMesh.new()
	bm.size = extents
	inst.mesh = bm
	inst.material_override = mat
	return inst



# --- Stage 8 (A3): procedural states for single-clip species --------------------------

## Returns true when a procedural state handled this frame (the clip must not play).
static func _apply_single_clip_override(
	rig: Dictionary, delta: float, speed_mps: float, behavior_tag: StringName, is_airborne_bird: bool
) -> bool:
	var sp_id: StringName = rig.get("species_id", &"") as StringName
	var active: StringName = rig.get("active_clip", &"") as StringName
	if sp_id == &"great_spotted_woodpecker":
		if not is_airborne_bird:
			_animate_woodpecker_perch(rig, delta, speed_mps, behavior_tag)
			return true
		if active == PROC_CLIP_PERCH:
			_restore_procedural_pose(rig)
	elif sp_id == &"common_frog":
		if speed_mps >= 0.45 or behavior_tag == &"flee":
			_animate_frog_hop(rig, delta, speed_mps)
			return true
		if active == PROC_CLIP_HOP:
			_restore_procedural_pose(rig)
	return false


## Head pitch (rad, + = bill down) for a perched woodpecker at time `t` (pure).
static func woodpecker_head_pitch(t: float, behavior_tag: StringName) -> float:
	match behavior_tag:
		&"stalk_forage", &"graze":
			var cycle: float = fposmod(t, 2.4)
			if cycle < 0.9:
				return 0.18 + 0.32 * absf(sin(cycle * TAU * 11.0 * 0.5))
			return 0.12
		&"vigilance", &"investigate", &"flee":
			return -0.28
		_:
			var c2: float = fposmod(t, 3.1)
			return 0.3 * maxf(0.0, sin(c2 * PI / 0.35)) if c2 < 0.35 else 0.0


## Frog hop pose for cycle position `p` in [0, 1) and hop length (pure).
static func frog_hop_pose(p: float, hop_len_m: float) -> Dictionary:
	var u: float = fposmod(p, 1.0)
	if u >= FROG_AIR_FRACTION:
		return {"height": 0.0, "pitch": 0.0, "kick": 0.0, "airborne": false}
	var a: float = u / FROG_AIR_FRACTION
	return {
		"height": sin(a * PI) * hop_len_m * 0.35,
		"pitch": lerpf(-0.35, 0.3, a),
		"kick": sin(a * PI) * 0.9,
		"airborne": true,
	}


static func _animate_woodpecker_perch(rig: Dictionary, delta: float, speed_mps: float, behavior_tag: StringName) -> void:
	var anim_player: AnimationPlayer = rig.get("anim_player") as AnimationPlayer
	var skel: Skeleton3D = rig.get("skeleton") as Skeleton3D
	if rig.get("active_clip", &"") != PROC_CLIP_PERCH:
		if anim_player != null:
			anim_player.stop()
		if skel != null:
			skel.reset_bone_poses()
		_remember_model_rest(rig)
		rig["active_clip"] = PROC_CLIP_PERCH
	var t: float = float(rig.get("phase", 0.0)) + delta
	rig["phase"] = t
	if skel != null:
		var idx: int = find_bone_flexible(skel, WOODPECKER_HEAD_BONE)
		if idx >= 0:
			var rest_q: Quaternion = skel.get_bone_rest(idx).basis.get_rotation_quaternion()
			skel.set_bone_pose_rotation(idx, rest_q * Quaternion(Vector3.RIGHT, woodpecker_head_pitch(t, behavior_tag)))
	var model: Node3D = rig.get("model_instance") as Node3D
	if model != null:
		var rest: Transform3D = rig.get("model_rest", model.transform) as Transform3D
		var bob: float = absf(sin(t * 9.0)) * 0.03 if speed_mps > 0.1 else 0.0
		model.position = rest.origin + Vector3(0.0, bob, 0.0)


static func _animate_frog_hop(rig: Dictionary, delta: float, speed_mps: float) -> void:
	var anim_player: AnimationPlayer = rig.get("anim_player") as AnimationPlayer
	if rig.get("active_clip", &"") != PROC_CLIP_HOP:
		if anim_player != null and anim_player.is_playing():
			anim_player.pause()
		_remember_model_rest(rig)
		rig["active_clip"] = PROC_CLIP_HOP
	var hop_len: float = 0.36
	var freq: float = clampf(maxf(speed_mps, 0.6) / hop_len, 1.0, 5.0)
	var p: float = float(rig.get("phase", 0.0)) + delta * freq
	rig["phase"] = p
	var pose: Dictionary = frog_hop_pose(p, hop_len)
	var model: Node3D = rig.get("model_instance") as Node3D
	if model != null:
		var rest: Transform3D = rig.get("model_rest", model.transform) as Transform3D
		model.transform = Transform3D(
			rest.basis * Basis(Vector3.RIGHT, float(pose["pitch"])), rest.origin + Vector3(0.0, float(pose["height"]), 0.0)
		)
	var skel: Skeleton3D = rig.get("skeleton") as Skeleton3D
	if skel != null:
		for bone_name: String in FROG_THIGH_BONES:
			var idx: int = find_bone_flexible(skel, bone_name)
			if idx >= 0:
				var rest_q: Quaternion = skel.get_bone_rest(idx).basis.get_rotation_quaternion()
				skel.set_bone_pose_rotation(idx, rest_q * Quaternion(Vector3.RIGHT, -float(pose["kick"])))


static func _remember_model_rest(rig: Dictionary) -> void:
	var model: Node3D = rig.get("model_instance") as Node3D
	if model != null and not rig.has("model_rest"):
		rig["model_rest"] = model.transform


static func _restore_procedural_pose(rig: Dictionary) -> void:
	var model: Node3D = rig.get("model_instance") as Node3D
	if model != null and rig.has("model_rest"):
		model.transform = rig["model_rest"] as Transform3D
	var skel: Skeleton3D = rig.get("skeleton") as Skeleton3D
	if skel != null:
		skel.reset_bone_poses()
	rig["active_clip"] = &""


## Bone lookup tolerant of importer name sanitising ("." / " " → "_").
static func find_bone_flexible(skel: Skeleton3D, bone_name: String) -> int:
	var idx: int = skel.find_bone(bone_name)
	if idx < 0:
		idx = skel.find_bone(bone_name.replace(".", "_"))
	if idx < 0:
		idx = skel.find_bone(bone_name.replace(".", "_").replace(" ", "_"))
	return idx
