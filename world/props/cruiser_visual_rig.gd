class_name CruiserVisualRig
extends RefCounted
## Drives the Safari Cruiser skeleton from the driving state (playtest #18): wheels roll
## with ground speed, the front knuckles and the steering wheel follow the steering input,
## and the body leans a little into turns. It replaces the looping `Drive_Forward` /
## `Suspension_Travel` clips, which spun the wheels at a fixed rate and bobbed a parked
## car. Bone axes are the GLB's (vehicle faces +Z there; the script rotates the model).

const WHEEL_RADIUS_M: float = 0.57
const WHEEL_BONES: Array[String] = ["Wheel_FL", "Wheel_FR", "Wheel_RL", "Wheel_RR"]
const KNUCKLE_BONES: Array[String] = ["Steering_FL", "Steering_FR"]
const STEERING_WHEEL_RATIO: float = 2.6

var skeleton: Skeleton3D
var wheel_spin_rad: float = 0.0

var _wheel_idx: Array[int] = []
var _knuckle_idx: Array[int] = []
var _steer_wheel_idx: int = -1
var _chassis_idx: int = -1
var _rest: Dictionary = {}
var _lean_rad: float = 0.0


func setup(model_root: Node3D, anim_player: AnimationPlayer) -> bool:
	if anim_player != null:
		anim_player.stop()
	skeleton = _find_skeleton(model_root)
	if skeleton == null:
		return false
	for n: String in WHEEL_BONES:
		_wheel_idx.append(_bone(n))
	for n: String in KNUCKLE_BONES:
		_knuckle_idx.append(_bone(n))
	_steer_wheel_idx = _bone("Steering_Wheel")
	_chassis_idx = _bone("Chassis_Control")
	return true


## `steer_angle_rad` is the road-wheel angle, + = right.
func tick(delta: float, speed_mps: float, steer_angle_rad: float, yaw_rate: float) -> void:
	if skeleton == null:
		return
	wheel_spin_rad = wrapf(wheel_spin_rad + speed_mps / WHEEL_RADIUS_M * delta, -TAU, TAU)
	var spin := Quaternion(Vector3.RIGHT, wheel_spin_rad)
	for i: int in _wheel_idx:
		_pose(i, spin)
	# Facing +Z, a right turn points the wheels toward -X: negative yaw about +Y.
	var knuckle := Quaternion(Vector3.UP, -steer_angle_rad)
	for i: int in _knuckle_idx:
		_pose(i, knuckle)
	_pose(_steer_wheel_idx, Quaternion(Vector3.BACK, steer_angle_rad * STEERING_WHEEL_RATIO * 2.0))
	# Lean outward: a left turn (+yaw rate) rolls the body to the right (+Z roll in GLB space).
	var lean_target: float = clampf(yaw_rate * absf(speed_mps) * 0.012, -0.05, 0.05)
	_lean_rad = lerpf(_lean_rad, lean_target, clampf(4.0 * delta, 0.0, 1.0))
	_pose(_chassis_idx, Quaternion(Vector3.BACK, _lean_rad))


func _pose(idx: int, delta_rot: Quaternion) -> void:
	if idx < 0:
		return
	var rest: Quaternion = _rest.get(idx, Quaternion.IDENTITY) as Quaternion
	skeleton.set_bone_pose_rotation(idx, rest * delta_rot)


func _bone(bone_name: String) -> int:
	var idx: int = skeleton.find_bone(bone_name)
	if idx >= 0:
		_rest[idx] = skeleton.get_bone_rest(idx).basis.get_rotation_quaternion()
	return idx


static func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for ch: Node in node.get_children():
		var found: Skeleton3D = _find_skeleton(ch)
		if found != null:
			return found
	return null
