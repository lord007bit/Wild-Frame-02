class_name FpArms
extends Node3D
## Procedural first-person arms (playtest #16): sleeved forearms and gloved hands that
## hold the camera (right hand on the grip, left hand cradling the lens) or the binoculars
## (both hands on the barrels). Lives in the equipment socket, so it follows the raise /
## lower spring and the sway with the gear. Built from capsules and spheres so it needs
## no asset and casts no shadow.

const POSE_NONE: StringName = &"none"
const POSE_CAMERA: StringName = &"camera"
const POSE_BINOCULARS: StringName = &"binoculars"

const SLEEVE_COLOR: Color = Color(0.25, 0.28, 0.21)
const CUFF_COLOR: Color = Color(0.17, 0.19, 0.15)
const GLOVE_COLOR: Color = Color(0.085, 0.082, 0.078)

## Socket space: hand, wrist (glove/cuff join), elbow; shoulders sit off-screen behind.
const POSES: Dictionary = {
	POSE_CAMERA: {
		"right": [Vector3(0.075, -0.025, 0.0), Vector3(0.105, -0.07, 0.07), Vector3(0.2, -0.24, 0.27)],
		"left": [Vector3(-0.005, -0.07, -0.13), Vector3(-0.06, -0.1, -0.06), Vector3(-0.19, -0.25, 0.16)],
	},
	POSE_BINOCULARS: {
		"right": [Vector3(0.062, -0.015, -0.04), Vector3(0.09, -0.06, 0.03), Vector3(0.2, -0.24, 0.24)],
		"left": [Vector3(-0.062, -0.015, -0.04), Vector3(-0.09, -0.06, 0.03), Vector3(-0.2, -0.24, 0.24)],
	},
}

var pose: StringName = POSE_NONE

var _sides: Dictionary = {}
var _sleeve_mat: StandardMaterial3D
var _cuff_mat: StandardMaterial3D
var _glove_mat: StandardMaterial3D


func _ready() -> void:
	_sleeve_mat = _make_mat(SLEEVE_COLOR, 0.92)
	_cuff_mat = _make_mat(CUFF_COLOR, 0.95)
	_glove_mat = _make_mat(GLOVE_COLOR, 0.7)
	for side: String in ["left", "right"]:
		var root := Node3D.new()
		root.name = "Arm_%s" % side
		add_child(root)
		_sides[side] = {
			"hand": _add_part(root, _glove_ellipsoid(), _glove_mat),
			"glove": _add_part(root, _capsule(0.032), _glove_mat),
			"cuff": _add_part(root, _capsule(0.041), _cuff_mat),
			"forearm": _add_part(root, _capsule(0.045), _sleeve_mat),
		}
	set_pose(POSE_NONE)


func set_pose(new_pose: StringName) -> void:
	pose = new_pose if POSES.has(new_pose) else POSE_NONE
	visible = pose != POSE_NONE
	if pose == POSE_NONE or _sides.is_empty():
		return
	var p: Dictionary = POSES[pose]
	for side: String in ["left", "right"]:
		var pts: Array = p[side]
		var parts: Dictionary = _sides[side]
		var hand: Vector3 = pts[0]
		var wrist: Vector3 = pts[1]
		var elbow: Vector3 = pts[2]
		(parts["hand"] as MeshInstance3D).transform = _orient(hand, hand + (hand - wrist).normalized() * 0.01, 1.0)
		_place_limb(parts["glove"] as MeshInstance3D, hand, wrist, 0.032)
		var cuff_end: Vector3 = wrist + (elbow - wrist).normalized() * 0.035
		_place_limb(parts["cuff"] as MeshInstance3D, wrist, cuff_end, 0.041)
		_place_limb(parts["forearm"] as MeshInstance3D, cuff_end, elbow + (elbow - wrist).normalized() * 0.25, 0.045)


func _place_limb(mi: MeshInstance3D, from: Vector3, to: Vector3, radius: float) -> void:
	var length: float = maxf(from.distance_to(to), 0.001)
	var cap: CapsuleMesh = mi.mesh as CapsuleMesh
	cap.radius = radius
	cap.height = length + radius * 2.0
	mi.transform = _orient((from + to) * 0.5, to, 1.0)


## Basis whose +Y points from `origin` toward `toward`.
static func _orient(origin: Vector3, toward: Vector3, scale_f: float) -> Transform3D:
	var y: Vector3 = (toward - origin).normalized()
	if y.length_squared() < 1e-6:
		y = Vector3.UP
	var ref: Vector3 = Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT
	var x: Vector3 = ref.cross(y).normalized()
	var z: Vector3 = x.cross(y).normalized()
	return Transform3D(Basis(x, y, z).scaled(Vector3.ONE * scale_f), origin)


static func _capsule(radius: float) -> CapsuleMesh:
	var cap := CapsuleMesh.new()
	cap.radius = radius
	cap.height = radius * 4.0
	cap.radial_segments = 12
	cap.rings = 4
	return cap


static func _glove_ellipsoid() -> SphereMesh:
	var sph := SphereMesh.new()
	sph.radius = 0.042
	sph.height = 0.07
	sph.radial_segments = 12
	sph.rings = 6
	return sph


static func _make_mat(c: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


static func _add_part(parent: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
