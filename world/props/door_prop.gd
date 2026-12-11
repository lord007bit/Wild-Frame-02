class_name DoorProp
extends InteractableProp
## Hinged door: the body sits on the hinge axis and swings `open_angle_deg` about +Y.
## Its collision box (the leaf) swings with it, so the doorway is blocked when shut and
## clear when open. `adopt_leaf_surfaces()` moves the door-leaf surfaces of an imported
## GLB mesh (everything except the frame/trim material) onto the hinge so the visible
## leaf turns too; the frame stays put.

@export var door_id: StringName = &"door"
## Leaf width along local +X from the hinge, height, thickness (m).
@export var leaf_size: Vector3 = Vector3(1.0, 2.0, 0.06)
@export var leaf_bottom_y: float = 0.0
@export var open_angle_deg: float = 95.0
@export var swing_speed_deg: float = 220.0

var is_open: bool = false
var current_angle_deg: float = 0.0


func _ready() -> void:
	interact_kind = &"door"
	super._ready()
	if get_child_count() == 0 or _find_shape() == null:
		var cs := CollisionShape3D.new()
		cs.name = "LeafShape"
		var box := BoxShape3D.new()
		box.size = leaf_size
		cs.shape = box
		cs.position = Vector3(leaf_size.x * 0.5, leaf_bottom_y + leaf_size.y * 0.5, 0.0)
		add_child(cs)
	_refresh_prompt()
	set_process(false)


func on_player_interact(actor: Node3D) -> void:
	times_interacted += 1
	last_interactor = actor
	is_open = not is_open
	_refresh_prompt()
	set_process(true)
	Signals.door_toggled.emit(door_id, is_open, global_position)
	Signals.ui_feedback_requested.emit(&"tick")
	Signals.noise_emitted.emit(global_position, 0.12, &"door")


func _process(delta: float) -> void:
	var target: float = open_angle_deg if is_open else 0.0
	current_angle_deg = move_toward(current_angle_deg, target, swing_speed_deg * delta)
	rotation.y = deg_to_rad(current_angle_deg)
	if is_equal_approx(current_angle_deg, target):
		set_process(false)


## Splits `source` (an imported multi-surface door MeshInstance3D) so every surface whose
## material name is not in `keep_material_names` is re-parented under this hinge.
func adopt_leaf_surfaces(source: MeshInstance3D, keep_material_names: PackedStringArray) -> bool:
	if source == null or not (source.mesh is ArrayMesh):
		return false
	var src: ArrayMesh = source.mesh as ArrayMesh
	var keep := ArrayMesh.new()
	var leaf := ArrayMesh.new()
	for i: int in range(src.get_surface_count()):
		var mat: Material = source.get_active_material(i)
		var mat_name: String = mat.resource_name if mat != null else ""
		var dst: ArrayMesh = keep if keep_material_names.has(mat_name) else leaf
		dst.add_surface_from_arrays(src.surface_get_primitive_type(i), src.surface_get_arrays(i))
		dst.surface_set_material(dst.get_surface_count() - 1, mat)
	if leaf.get_surface_count() == 0:
		return false
	var leaf_mi := MeshInstance3D.new()
	leaf_mi.name = "DoorLeafVisual"
	leaf_mi.mesh = leaf
	add_child(leaf_mi)
	# Keep the leaf exactly where it was in the model: express the source's transform
	# relative to this hinge body (both live under the same POI root).
	if source.is_inside_tree() and is_inside_tree():
		leaf_mi.global_transform = source.global_transform
	else:
		leaf_mi.transform = transform.affine_inverse() * _transform_in_common_parent(source)
	source.mesh = keep
	return true


## Re-parents whole leaf nodes (separate GLB meshes such as door, glass, handle) under
## the hinge, keeping their current placement.
func adopt_nodes(nodes: Array[Node3D]) -> void:
	for n: Node3D in nodes:
		var xf: Transform3D = transform.affine_inverse() * _transform_in_common_parent(n)
		n.get_parent().remove_child(n)
		add_child(n)
		n.transform = xf


func _transform_in_common_parent(node: Node3D) -> Transform3D:
	var xf: Transform3D = node.transform
	var cur: Node = node.get_parent()
	while cur != null and cur != get_parent() and cur is Node3D:
		xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _refresh_prompt() -> void:
	set_prompt("Close door" if is_open else "Open door")


func _find_shape() -> CollisionShape3D:
	for ch: Node in get_children():
		if ch is CollisionShape3D:
			return ch as CollisionShape3D
	return null
