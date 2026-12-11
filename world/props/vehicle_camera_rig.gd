class_name VehicleCameraRig
extends Node3D
## Driving camera views (playtest #18), cycled with `C` while at the wheel:
## - Cabin: the player's own first-person camera in the driver's seat (default);
## - Chase: behind and above the cruiser, smoothed, pulled in when terrain or a wall
##   would block the view;
## - Trackside: a fixed camera placed ahead beside the route that watches the cruiser
##   pass, then leapfrogs ahead again.
## The rig never owns the player camera: it makes its own Camera3D current and hands
## control back (to whatever camera was current) in Cabin mode or when driving ends.

const VIEW_CABIN: StringName = &"cabin"
const VIEW_CHASE: StringName = &"chase"
const VIEW_TRACKSIDE: StringName = &"trackside"
const VIEWS: Array[StringName] = [VIEW_CABIN, VIEW_CHASE, VIEW_TRACKSIDE]
const CHASE_BACK_M: float = 7.5
const CHASE_UP_M: float = 2.9
const TRACKSIDE_LEAD_M: float = 42.0
const TRACKSIDE_SIDE_M: float = 9.0

var vehicle: Node3D
## The vehicle's own colliders, ignored by the chase-camera occlusion ray.
var exclude_rids: Array[RID] = []
var view: StringName = VIEW_CABIN
var camera: Camera3D

var _return_camera: Camera3D
var _chase_pos: Vector3 = Vector3.ZERO
var _trackside_pos: Vector3 = Vector3.ZERO
var _trackside_side: float = 1.0


func _ready() -> void:
	top_level = true
	camera = Camera3D.new()
	camera.name = "VehicleViewCamera"
	camera.near = 0.1
	camera.far = 4500.0
	camera.fov = 70.0
	add_child(camera)
	set_process(false)


func cycle_view() -> StringName:
	var idx: int = (VIEWS.find(view) + 1) % VIEWS.size()
	set_view(VIEWS[idx])
	return view


func set_view(new_view: StringName) -> void:
	if not VIEWS.has(new_view) or vehicle == null:
		return
	if view == VIEW_CABIN and new_view != VIEW_CABIN:
		var vp: Viewport = get_viewport()
		_return_camera = vp.get_camera_3d() if vp != null else null
	view = new_view
	# Only the chase/trackside views need a per-frame update.
	set_process(view != VIEW_CABIN)
	if view == VIEW_CABIN:
		if _return_camera != null and is_instance_valid(_return_camera):
			_return_camera.make_current()
		camera.current = false
		return
	var fwd: Vector3 = -vehicle.global_transform.basis.z
	_chase_pos = vehicle.global_position - fwd * CHASE_BACK_M + Vector3.UP * CHASE_UP_M
	_place_trackside(fwd)
	camera.make_current()
	tick(0.0)


func reset_to_cabin() -> void:
	if view != VIEW_CABIN:
		set_view(VIEW_CABIN)


func _process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	if vehicle == null or view == VIEW_CABIN:
		return
	var target: Vector3 = vehicle.global_position + Vector3.UP * 1.4
	var fwd: Vector3 = -vehicle.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 1e-4 else Vector3.FORWARD
	var eye: Vector3
	if view == VIEW_CHASE:
		var desired: Vector3 = vehicle.global_position - fwd * CHASE_BACK_M + Vector3.UP * CHASE_UP_M
		var t: float = 1.0 if delta <= 0.0 else clampf(5.0 * delta, 0.0, 1.0)
		_chase_pos = _chase_pos.lerp(desired, t)
		eye = _unblocked(target, _chase_pos)
	else:
		if _trackside_pos.distance_to(vehicle.global_position) > TRACKSIDE_LEAD_M * 1.4:
			_place_trackside(fwd)
		eye = _trackside_pos
	camera.global_position = eye
	if eye.distance_squared_to(target) > 0.01:
		camera.look_at(target, Vector3.UP)


func _place_trackside(fwd: Vector3) -> void:
	_trackside_side = -_trackside_side
	var right: Vector3 = fwd.cross(Vector3.UP).normalized()
	_trackside_pos = vehicle.global_position + fwd * TRACKSIDE_LEAD_M + right * TRACKSIDE_SIDE_M * _trackside_side
	_trackside_pos.y = vehicle.global_position.y + 1.7
	var hit: Dictionary = _ray(_trackside_pos + Vector3.UP * 60.0, _trackside_pos + Vector3.DOWN * 80.0, AppConfig.LAYER_TERRAIN)
	if not hit.is_empty():
		_trackside_pos.y = (hit["position"] as Vector3).y + 1.7


## Pulls the chase camera in front of terrain or walls between it and the cruiser.
func _unblocked(target: Vector3, desired: Vector3) -> Vector3:
	var hit: Dictionary = _ray(target, desired, AppConfig.LAYER_TERRAIN | AppConfig.LAYER_ENVIRONMENT_STATIC)
	if hit.is_empty():
		return desired
	var p: Vector3 = hit["position"] as Vector3
	return p + (target - p).normalized() * 0.4


func _ray(from: Vector3, to: Vector3, mask: int) -> Dictionary:
	if not is_inside_tree():
		return {}
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if space == null:
		return {}
	var q := PhysicsRayQueryParameters3D.create(from, to, mask)
	q.exclude = exclude_rids
	return space.intersect_ray(q)
