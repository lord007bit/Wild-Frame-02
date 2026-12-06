class_name CreatureRigBuilder
extends RefCounted
## Builds articulated stylized-realistic PBR anatomical testbed rigs for the
## 4 flagship Stage 3 species (`roe_deer`, `red_fox`, `european_hare`, `grey_heron`)
## and drives procedural gait, head/neck posture, and wing-beat motion (`PLAN.md` §8.3).


static func build_visual_rig(species: SpeciesResource) -> Dictionary:
	var root := Node3D.new()
	root.name = "VisualRig"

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
	is_airborne_bird: bool
) -> void:
	if rig.is_empty():
		return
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
