class_name ReserveWaterSystem
extends Node3D
## Constructs Mirror Lake (NE), the meandering East River channel, Southwest
## Marsh pools, and `LAYER_WATER` shallow wading sensors across the 4 km x 4 km
## reserve (PLAN.md §4, §13 Stage 2, §22).

const SHADER_PATH: String = "res://world/water/reserve_water.gdshader"

var lake_mesh: MeshInstance3D
var river_mesh: MeshInstance3D
var marsh_mesh: MeshInstance3D
var wading_zones: Array[Area3D] = []


func build_water_bodies() -> void:
	var shader: Shader = load(SHADER_PATH) as Shader

	lake_mesh = _create_plane_water(
		"MirrorLakeSurface",
		Vector3(ReserveLayout.LAKE_CENTER_XZ.x, ReserveLayout.WATER_LEVEL_Y, ReserveLayout.LAKE_CENTER_XZ.y),
		Vector2(820.0, 820.0),
		shader,
		Vector2(0.06, 0.05),
		0.14,
		4.4
	)
	add_child(lake_mesh)

	marsh_mesh = _create_plane_water(
		"SouthwestMarshSurface",
		Vector3(ReserveLayout.MARSH_CENTER_XZ.x, ReserveLayout.WATER_LEVEL_Y, ReserveLayout.MARSH_CENTER_XZ.y),
		Vector2(900.0, 900.0),
		shader,
		Vector2(0.04, -0.03),
		0.09,
		1.8
	)
	add_child(marsh_mesh)

	river_mesh = _create_river_ribbon(shader)
	add_child(river_mesh)

	_create_wading_sensors()


func _create_plane_water(
	node_name: String,
	world_pos: Vector3,
	size_xz: Vector2,
	shader: Shader,
	flow_dir: Vector2,
	speed: float,
	absorption_m: float
) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	inst.name = node_name
	var plane := PlaneMesh.new()
	plane.size = size_xz
	plane.subdivide_width = 32
	plane.subdivide_depth = 32
	inst.mesh = plane
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.position = world_pos
	inst.material_override = _make_water_material(shader, flow_dir, speed, absorption_m)
	return inst


func _create_river_ribbon(shader: Shader) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z_start: float = -1060.0
	var z_end: float = 1980.0
	var step_z: float = 24.0
	var half_w: float = 34.0
	var wy: float = ReserveLayout.WATER_LEVEL_Y

	var z: float = z_start
	while z < z_end:
		var zn: float = minf(z + step_z, z_end)
		var cx0: float = ReserveLayout.get_river_center_x(z)
		var cx1: float = ReserveLayout.get_river_center_x(zn)
		var p00 := Vector3(cx0 - half_w, wy, z)
		var p10 := Vector3(cx0 + half_w, wy, z)
		var p01 := Vector3(cx1 - half_w, wy, zn)
		var p11 := Vector3(cx1 + half_w, wy, zn)

		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.0, (z - z_start) * 0.05))
		st.add_vertex(p00)
		st.set_uv(Vector2(1.0, (z - z_start) * 0.05))
		st.add_vertex(p10)
		st.set_uv(Vector2(1.0, (zn - z_start) * 0.05))
		st.add_vertex(p11)

		st.set_uv(Vector2(0.0, (z - z_start) * 0.05))
		st.add_vertex(p00)
		st.set_uv(Vector2(1.0, (zn - z_start) * 0.05))
		st.add_vertex(p11)
		st.set_uv(Vector2(0.0, (zn - z_start) * 0.05))
		st.add_vertex(p01)
		z = zn

	var inst := MeshInstance3D.new()
	inst.name = "EastRiverRibbon"
	inst.mesh = st.commit()
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.material_override = _make_water_material(shader, Vector2(0.05, 1.0), 0.52, 2.6)
	return inst


func _make_water_material(
	shader: Shader,
	flow_dir: Vector2,
	speed: float,
	absorption_m: float
) -> Material:
	if shader == null:
		var fallback := StandardMaterial3D.new()
		fallback.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fallback.albedo_color = Color(0.08, 0.22, 0.24, 0.82)
		fallback.roughness = 0.08
		return fallback
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("flow_direction", flow_dir)
	mat.set_shader_parameter("flow_speed", speed)
	mat.set_shader_parameter("absorption_depth_m", absorption_m)
	return mat


func _create_wading_sensors() -> void:
	var ford_x: float = ReserveLayout.get_river_center_x(120.0)
	_add_wading_box(
		"RiverFordWadingZone",
		Vector3(ford_x, ReserveLayout.WATER_LEVEL_Y - 0.15, 120.0),
		Vector3(62.0, 0.95, 96.0)
	)
	_add_wading_box(
		"MirrorLakeWestShoreZone",
		Vector3(822.0, ReserveLayout.WATER_LEVEL_Y - 0.15, -980.0),
		Vector3(44.0, 0.95, 120.0)
	)
	_add_wading_box(
		"SouthwestMarshWadingZone",
		Vector3(-1095.0, ReserveLayout.WATER_LEVEL_Y - 0.15, 1085.0),
		Vector3(140.0, 0.95, 140.0)
	)


func _add_wading_box(zone_name: String, center: Vector3, extents: Vector3) -> void:
	var area := Area3D.new()
	area.name = zone_name
	area.collision_layer = AppConfig.LAYER_WATER
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = true
	area.position = center

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = extents
	col.shape = shape
	area.add_child(col)

	add_child(area)
	wading_zones.append(area)
