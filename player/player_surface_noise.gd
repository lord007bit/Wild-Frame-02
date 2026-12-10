class_name PlayerSurfaceNoise
extends Node3D
## Detects ground / wading surface beneath the player, drives stride-based
## footstep triggers, emits wildlife-consumable acoustic events (`Signals.noise_emitted`),
## and places pooled subtle footprint imprints on soft substrates (PLAN.md §3.1, §3.2).

const DECAL_POOL_SIZE: int = 16

var current_surface_id: StringName = SurfaceCatalog.SURFACE_GRASS
var current_ambient_loudness: float = 0.02
var step_count: int = 0

var _ground_ray: RayCast3D
var _water_detector: Area3D
var _water_overlap_count: int = 0
var _step_distance_accum_m: float = 0.0
var _left_foot_next: bool = true
var _decal_pool: Array[MeshInstance3D] = []
var _decal_cursor: int = 0
var _decal_container: Node3D
var _last_ground_normal: Vector3 = Vector3.UP


func _ready() -> void:
	_setup_detectors()
	_setup_decal_pool()


func update_surface_and_steps(
	delta: float,
	world_feet_pos: Vector3,
	forward_dir: Vector3,
	is_grounded: bool,
	horizontal_speed: float,
	state_id: StringName,
	is_crouched: bool,
	state_machine: PlayerStateMachine,
	config: PlayerMovementConfig
) -> float:
	current_surface_id = _detect_surface()
	var profile: SurfaceAcousticProfile = SurfaceCatalog.get_profile(current_surface_id)

	if not is_grounded or horizontal_speed < 0.15:
		_step_distance_accum_m = minf(_step_distance_accum_m, 0.35)
		var idle_loudness: float = config.noise_idle if not is_crouched else config.noise_idle * 0.5
		_update_ambient_noise(delta, idle_loudness, state_id)
		return profile.speed_multiplier

	var gait_id: StringName = state_machine.gait_id_for_step(state_id, is_crouched)
	var base_loudness: float = state_machine.base_step_loudness(state_id, is_crouched, config)
	var surf_mult: float = profile.noise_multiplier_for_gait(gait_id)
	var continuous_loudness: float = clampf(base_loudness * surf_mult, 0.0, 1.25)
	_update_ambient_noise(delta, continuous_loudness, state_id)

	var stride_m: float = state_machine.stride_meters_for_state(state_id, is_crouched, config)
	_step_distance_accum_m += horizontal_speed * delta
	if _step_distance_accum_m >= stride_m:
		_step_distance_accum_m = fmod(_step_distance_accum_m, stride_m)
		_trigger_step(world_feet_pos, forward_dir, gait_id, continuous_loudness, profile)

	return profile.speed_multiplier


func emit_landing_impact(
	fall_speed_mps: float,
	world_feet_pos: Vector3,
	forward_dir: Vector3,
	config: PlayerMovementConfig
) -> float:
	if fall_speed_mps < 1.8:
		return 0.0
	current_surface_id = _detect_surface()
	var profile: SurfaceAcousticProfile = SurfaceCatalog.get_profile(current_surface_id)
	var impact_ratio: float = clampf((fall_speed_mps - 1.5) / 7.5, 0.15, 1.2)
	var loudness: float = clampf(
		impact_ratio * config.noise_landing_scale * profile.sprint_noise_multiplier,
		0.10,
		1.35
	)
	step_count += 1
	Signals.footstep_triggered.emit(world_feet_pos, current_surface_id, &"land", loudness)
	Signals.noise_emitted.emit(world_feet_pos, loudness, StringName("land_" + String(current_surface_id)))
	current_ambient_loudness = maxf(current_ambient_loudness, loudness)
	Signals.player_noise_level_changed.emit(current_ambient_loudness, &"land", current_surface_id)
	if profile.leaves_footprint_decal:
		_place_footprint_decal(world_feet_pos, forward_dir, profile.decal_tint)
	return loudness


func force_detect_surface() -> StringName:
	if _ground_ray != null:
		_ground_ray.force_raycast_update()
	current_surface_id = _detect_surface()
	return current_surface_id


func get_active_decal_count() -> int:
	var active: int = 0
	for mesh_inst: MeshInstance3D in _decal_pool:
		if mesh_inst.visible:
			active += 1
	return active


func _trigger_step(
	world_feet_pos: Vector3,
	forward_dir: Vector3,
	gait_id: StringName,
	loudness: float,
	profile: SurfaceAcousticProfile
) -> void:
	step_count += 1
	var right_dir: Vector3 = forward_dir.cross(Vector3.UP).normalized()
	var side_sign: float = -1.0 if _left_foot_next else 1.0
	_left_foot_next = not _left_foot_next
	var foot_pos: Vector3 = world_feet_pos + right_dir * (0.14 * side_sign)

	Signals.footstep_triggered.emit(foot_pos, current_surface_id, gait_id, loudness)
	Signals.noise_emitted.emit(foot_pos, loudness, StringName("footstep_" + String(current_surface_id)))
	if profile.leaves_footprint_decal:
		_place_footprint_decal(foot_pos, forward_dir, profile.decal_tint)


func _update_ambient_noise(delta: float, target_loudness: float, stance_id: StringName) -> void:
	var rate: float = 12.0 if target_loudness > current_ambient_loudness else 5.5
	current_ambient_loudness = lerpf(current_ambient_loudness, target_loudness, clampf(rate * delta, 0.0, 1.0))
	Signals.player_noise_level_changed.emit(current_ambient_loudness, stance_id, current_surface_id)


func _detect_surface() -> StringName:
	if _water_overlap_count > 0:
		return SurfaceCatalog.SURFACE_WATER_SHALLOW
	if _ground_ray == null or not _ground_ray.is_colliding():
		return current_surface_id
	_last_ground_normal = _ground_ray.get_collision_normal()
	var hit_point: Vector3 = _ground_ray.get_collision_point()
	var collider: Object = _ground_ray.get_collider()
	if collider != null:
		if collider.has_meta(&"surface_id"):
			return StringName(str(collider.get_meta(&"surface_id")))
		if collider is Node and (collider as Node).get_parent() != null:
			var parent_node: Node = (collider as Node).get_parent()
			if parent_node.has_meta(&"surface_id"):
				return StringName(str(parent_node.get_meta(&"surface_id")))
		var direct_splat: StringName = _sample_terrain_object_splat(collider, hit_point)
		if direct_splat != &"":
			return direct_splat
	if is_inside_tree():
		var terrain_provider: Node = get_tree().get_first_node_in_group(&"terrain_3d_provider")
		if terrain_provider != null:
			var group_splat: StringName = _sample_terrain_object_splat(terrain_provider, hit_point)
			if group_splat != &"":
				return group_splat
	return SurfaceCatalog.SURFACE_GRASS


func _sample_terrain_object_splat(candidate: Object, world_pos: Vector3) -> StringName:
	var target: Object = candidate
	if target.get_class() != "Terrain3D" and target is Node and (target as Node).get_parent() != null:
		target = (target as Node).get_parent()
	if target == null or target.get_class() != "Terrain3D":
		return &""
	var t_data: Variant = target.get("data")
	if t_data == null or not (t_data is Object):
		return &""
	var data_obj: Object = t_data as Object
	if not data_obj.has_method(&"get_texture_id"):
		return &""
	var tex_info: Variant = data_obj.call(&"get_texture_id", world_pos)
	if not (tex_info is Vector3):
		return &""
	var tv: Vector3 = tex_info
	if is_nan(tv.x) or is_nan(tv.y):
		return &""
	var dominant_id: int = int(roundf(tv.y)) if tv.z >= 0.48 else int(roundf(tv.x))
	return _map_terrain_texture_to_surface(dominant_id)


func _map_terrain_texture_to_surface(tex_id: int) -> StringName:
	match tex_id:
		ReserveLayout.TEX_FOREST_LITTER:
			return SurfaceCatalog.SURFACE_LEAVES
		ReserveLayout.TEX_ALPINE_ROCK:
			return SurfaceCatalog.SURFACE_ROCK
		ReserveLayout.TEX_WETLAND_MUD:
			return SurfaceCatalog.SURFACE_MUD
		ReserveLayout.TEX_GRAVEL_TRAIL:
			return SurfaceCatalog.SURFACE_GRAVEL
		ReserveLayout.TEX_FOREST_MOSS:
			# Deep moss is soft and quiet underfoot, like grass.
			return SurfaceCatalog.SURFACE_GRASS
		_:
			return SurfaceCatalog.SURFACE_GRASS


func _setup_detectors() -> void:
	_ground_ray = RayCast3D.new()
	_ground_ray.name = "GroundSurfaceRay"
	_ground_ray.position = Vector3(0.0, 0.35, 0.0)
	_ground_ray.target_position = Vector3(0.0, -0.95, 0.0)
	_ground_ray.collision_mask = AppConfig.LAYER_TERRAIN | AppConfig.LAYER_ENVIRONMENT_STATIC
	_ground_ray.enabled = true
	add_child(_ground_ray)

	_water_detector = Area3D.new()
	_water_detector.name = "ShallowWaterSensor"
	_water_detector.collision_layer = 0
	_water_detector.collision_mask = AppConfig.LAYER_WATER
	_water_detector.monitorable = false
	var sphere_col: CollisionShape3D = CollisionShape3D.new()
	var sphere: SphereShape3D = SphereShape3D.new()
	sphere.radius = 0.25
	sphere_col.shape = sphere
	sphere_col.position = Vector3(0.0, 0.22, 0.0)
	_water_detector.add_child(sphere_col)
	_water_detector.area_entered.connect(_on_water_entered)
	_water_detector.body_entered.connect(_on_water_body_entered)
	_water_detector.area_exited.connect(_on_water_exited)
	_water_detector.body_exited.connect(_on_water_body_exited)
	add_child(_water_detector)


func _setup_decal_pool() -> void:
	_decal_container = Node3D.new()
	_decal_container.name = "FootprintDecalPool"
	_decal_container.top_level = true
	add_child(_decal_container)

	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.14, 0.26)
	quad.orientation = PlaneMesh.FACE_Y

	for i: int in range(DECAL_POOL_SIZE):
		var inst: MeshInstance3D = MeshInstance3D.new()
		inst.mesh = quad
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.1, 0.1, 0.1, 0.32)
		mat.roughness = 0.95
		inst.material_override = mat
		inst.visible = false
		_decal_container.add_child(inst)
		_decal_pool.append(inst)


func _place_footprint_decal(world_pos: Vector3, forward_dir: Vector3, tint: Color) -> void:
	if _decal_pool.is_empty() or not _decal_container.is_inside_tree():
		return
	var inst: MeshInstance3D = _decal_pool[_decal_cursor]
	_decal_cursor = (_decal_cursor + 1) % DECAL_POOL_SIZE
	var mat: StandardMaterial3D = inst.material_override as StandardMaterial3D
	if mat != null:
		mat.albedo_color = tint
	inst.visible = true
	var up_n: Vector3 = _last_ground_normal.normalized() if _last_ground_normal.length_squared() > 0.2 else Vector3.UP
	var flat_fwd: Vector3 = (forward_dir - up_n * forward_dir.dot(up_n)).normalized()
	if flat_fwd.length_squared() < 0.01:
		flat_fwd = Vector3.FORWARD
	var right_v: Vector3 = flat_fwd.cross(up_n).normalized()
	inst.global_transform = Transform3D(Basis(right_v, up_n, -flat_fwd), world_pos + up_n * 0.016)


func _on_water_entered(_area: Area3D) -> void:
	_water_overlap_count += 1


func _on_water_body_entered(_body: Node3D) -> void:
	_water_overlap_count += 1


func _on_water_exited(_area: Area3D) -> void:
	_water_overlap_count = maxi(0, _water_overlap_count - 1)


func _on_water_body_exited(_body: Node3D) -> void:
	_water_overlap_count = maxi(0, _water_overlap_count - 1)
