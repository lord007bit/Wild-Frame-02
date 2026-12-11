class_name SpottingScopeProp
extends InteractableProp
## Fixed tower/overlook spotting telescope (`res://world/props/`, PLAN.md §6, §13 Stage 7).
## `[E]` puts the player's eye to the eyepiece (`Signals.optics_view_requested`): a
## circular field stop, 4–24× zoom on the mouse wheel / + -, pan/tilt clamped to the
## mount's travel, `[E]` to step back. Looking through it also performs the long-range
## stationary sweep (`Signals.spotting_scope_used`) so `WildlifeSpawnManager` logs the
## nearest individual of each species in range, exactly like a binocular sighting.

const SCAN_RADIUS_M: float = 320.0
const SCOPE_EYE_HEIGHT_M: float = 1.36
## Eyepiece in model space: the objective faces local -Z, the eyepiece is at +Z.
const EYEPIECE_LOCAL: Vector3 = Vector3(0.0, 1.40, 0.46)
const PAN_LIMIT_DEG: float = 75.0
const TILT_LIMIT_DEG: float = 28.0
const ZOOM_MIN: float = 4.0
const ZOOM_MAX: float = 24.0

var scans_performed: int = 0
var in_use: bool = false


func _ready() -> void:
	super._ready()
	Signals.optics_view_changed.connect(_on_optics_view_changed)


func _exit_tree() -> void:
	if Signals.optics_view_changed.is_connected(_on_optics_view_changed):
		Signals.optics_view_changed.disconnect(_on_optics_view_changed)


func can_interact() -> bool:
	return not in_use


func on_player_interact(actor: Node3D) -> void:
	times_interacted += 1
	last_interactor = actor
	scans_performed += 1
	Signals.ui_feedback_requested.emit(&"focus")
	var eye_xf: Transform3D = global_transform * Transform3D(Basis.IDENTITY, EYEPIECE_LOCAL)
	# Keep the view level even if the POI sits on a slope.
	var fwd: Vector3 = -eye_xf.basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 1e-4:
		fwd = Vector3.FORWARD
	eye_xf.basis = Basis.looking_at(fwd.normalized(), Vector3.UP)
	Signals.optics_view_requested.emit(interact_id, eye_xf, PAN_LIMIT_DEG, TILT_LIMIT_DEG, ZOOM_MIN, ZOOM_MAX)
	var eye: Vector3 = global_position + Vector3(0.0, SCOPE_EYE_HEIGHT_M, 0.0)
	Signals.spotting_scope_used.emit(interact_id, eye, SCAN_RADIUS_M)


func _on_optics_view_changed(is_active: bool, scope_id: StringName, _mag: float) -> void:
	if scope_id != interact_id or in_use == is_active:
		return
	in_use = is_active
	# The tube sits right in front of the eye: hide the model while looking through it.
	for ch: Node in get_children():
		if ch is Node3D and not (ch is CollisionShape3D):
			(ch as Node3D).visible = not is_active
