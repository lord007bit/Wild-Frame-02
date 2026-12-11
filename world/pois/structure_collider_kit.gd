class_name StructureColliderKit
extends RefCounted
## Small builders for walkable landmark collision: boxes, stair ramps and rails, all on
## `LAYER_ENVIRONMENT_STATIC` and tagged with a footstep `surface_id`. Ramp bodies carry
## `is_stairs` meta so `PlayerController` can climb authored flights steeper than the
## terrain slope limit without letting the player scale real hillsides.

const STAIRS_META: StringName = &"is_stairs"


## Axis-aligned box given its min/max corners in `parent` space.
static func add_box_minmax(
	parent: Node3D, body_name: String, min_c: Vector3, max_c: Vector3, surface_id: StringName
) -> StaticBody3D:
	var size: Vector3 = (max_c - min_c).abs()
	var center: Vector3 = (min_c + max_c) * 0.5
	return add_box(parent, body_name, center, size, surface_id)


static func add_box(
	parent: Node3D, body_name: String, center: Vector3, size: Vector3, surface_id: StringName
) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = body_name
	body.collision_layer = AppConfig.LAYER_ENVIRONMENT_STATIC
	body.collision_mask = 0
	body.position = center
	body.set_meta(&"surface_id", surface_id)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(maxf(size.x, 0.02), maxf(size.y, 0.02), maxf(size.z, 0.02))
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body)
	return body


## A straight stair flight as a smooth ramp slab: `bottom`/`top` are the walking-surface
## centre points of the first and last tread (parent space), `width` across the flight.
static func add_ramp(
	parent: Node3D, body_name: String, bottom: Vector3, top: Vector3, width: float, surface_id: StringName
) -> StaticBody3D:
	var run: Vector3 = top - bottom
	var length: float = run.length()
	if length < 0.05:
		return null
	var thickness: float = 0.16
	var fwd: Vector3 = run / length
	var side: Vector3 = fwd.cross(Vector3.UP)
	if side.length_squared() < 1e-6:
		side = Vector3.RIGHT
	side = side.normalized()
	# Right-handed basis: x = side, y = surface normal, z = -fwd.
	var up: Vector3 = (-fwd).cross(side).normalized()
	var body := StaticBody3D.new()
	body.name = body_name
	body.collision_layer = AppConfig.LAYER_ENVIRONMENT_STATIC
	body.collision_mask = 0
	body.set_meta(&"surface_id", surface_id)
	body.set_meta(STAIRS_META, true)
	# Slab centre sits half a thickness below the walking line.
	var origin: Vector3 = (bottom + top) * 0.5 - up * (thickness * 0.5)
	body.transform = Transform3D(Basis(side, up, -fwd), origin)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, thickness, length)
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body)
	return body


## Invisible guard rail (thin wall) from `a` to `b` at floor height, `height` tall.
static func add_rail(parent: Node3D, body_name: String, a: Vector3, b: Vector3, height: float) -> StaticBody3D:
	var span: Vector3 = b - a
	var length: float = span.length()
	if length < 0.05:
		return null
	var body := StaticBody3D.new()
	body.name = body_name
	body.collision_layer = AppConfig.LAYER_ENVIRONMENT_STATIC
	body.collision_mask = 0
	body.set_meta(&"surface_id", SurfaceCatalog.SURFACE_WOOD)
	var fwd: Vector3 = span / length
	var side: Vector3 = fwd.cross(Vector3.UP)
	side = side.normalized() if side.length_squared() > 1e-6 else Vector3.RIGHT
	var up: Vector3 = (-fwd).cross(side).normalized()
	var center: Vector3 = (a + b) * 0.5 + up * (height * 0.5)
	body.transform = Transform3D(Basis(side, up, -fwd), center)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.08, height, length)
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body)
	return body
