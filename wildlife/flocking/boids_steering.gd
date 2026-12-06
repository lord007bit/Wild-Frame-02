class_name BoidsSteering
extends RefCounted
## Reynolds 3-rule Boids steering (`separation`, `alignment`, `cohesion`) for
## terrestrial herds (Roe Deer) and avian flocks (Grey Heron) (`wildlife/flocking/`,
## PLAN.md §4.3, §13 Stage 3, §23).

const DEFAULT_SEPARATION_RADIUS_M: float = 3.2
const DEFAULT_NEIGHBOR_RADIUS_M: float = 24.0


static func compute_boids_vector_xz(
	self_pos: Vector3,
	self_vel_xz: Vector2,
	neighbor_positions: PackedVector3Array,
	neighbor_velocities_xz: PackedVector2Array,
	separation_radius_m: float = DEFAULT_SEPARATION_RADIUS_M,
	neighbor_radius_m: float = DEFAULT_NEIGHBOR_RADIUS_M,
	w_sep: float = 1.65,
	w_align: float = 0.85,
	w_coh: float = 0.75
) -> Vector2:
	var count: int = mini(neighbor_positions.size(), neighbor_velocities_xz.size())
	if count == 0:
		return Vector2.ZERO

	var sep := Vector2.ZERO
	var align := Vector2.ZERO
	var center_sum := Vector2.ZERO
	var valid_neighbors: int = 0
	var self_xz := Vector2(self_pos.x, self_pos.z)

	for idx: int in range(count):
		var np: Vector3 = neighbor_positions[idx]
		var n_xz := Vector2(np.x, np.z)
		var diff: Vector2 = self_xz - n_xz
		var dist: float = diff.length()
		if dist < 0.001 or dist > neighbor_radius_m:
			continue
		valid_neighbors += 1
		center_sum += n_xz
		align += neighbor_velocities_xz[idx]
		if dist < separation_radius_m:
			var push_strength: float = 1.0 - (dist / separation_radius_m)
			sep += (diff / dist) * push_strength

	if valid_neighbors == 0:
		return Vector2.ZERO

	var inv_n: float = 1.0 / float(valid_neighbors)
	var avg_center: Vector2 = center_sum * inv_n
	var to_center: Vector2 = avg_center - self_xz
	if to_center.length() > 0.001:
		to_center = to_center.normalized()

	var avg_vel: Vector2 = align * inv_n
	var align_steer: Vector2 = avg_vel - self_vel_xz
	if align_steer.length() > 1.0:
		align_steer = align_steer.normalized()

	var combined: Vector2 = sep * w_sep + align_steer * w_align + to_center * w_coh
	if combined.length() > 1.5:
		combined = combined.normalized() * 1.5
	return combined
