class_name HorizonRidgeBuilder
extends RefCounted
## Continuous procedural horizon around the 4x4 km reserve (playtest #19). It replaces the
## eight flat grey `PrismMesh` wedges with:
## - a low forest apron from the terrain edge out to the hills;
## - a near forested ridge (seamless ring noise) with a conifer tree-line crest band;
## - a paler far range behind it.
## Everything sits inside the player camera's far plane (4.5 km) and below its horizon,
## and Godot's distance fog / aerial perspective fade it into the sky colour.

const SHADER_PATH: String = "res://world/horizon/horizon_ridge.gdshader"
const SEGMENTS: int = 384
## Apron: dark lowland forest from inside the terrain edge out to the near ridge.
const APRON_INNER_R: float = 2000.0
const APRON_Y: float = 8.0
## Near ridge (r = base -> crest) and far range.
const NEAR_BASE_R: float = 2960.0
const NEAR_CREST_R: float = 3420.0
const NEAR_CREST_MIN_Y: float = 150.0
const NEAR_CREST_MAX_Y: float = 380.0
const NEAR_TREE_BAND_M: float = 24.0
const FAR_BASE_R: float = 3650.0
const FAR_CREST_R: float = 4200.0
const FAR_CREST_MIN_Y: float = 300.0
const FAR_CREST_MAX_Y: float = 640.0


static func build(parent: Node3D, seed_val: int) -> Node3D:
	var root := Node3D.new()
	root.name = "DistantHorizonRing"
	parent.add_child(root)
	var shader: Shader = load(SHADER_PATH) as Shader if ResourceLoader.exists(SHADER_PATH) else null

	var near_noise := _make_noise(seed_val + 101, 0.0019)
	var far_noise := _make_noise(seed_val + 202, 0.0011)
	var near_mat: Material = _make_material(shader, Color(0.10, 0.14, 0.10), Color(0.29, 0.31, 0.31))
	var far_mat: Material = _make_material(shader, Color(0.17, 0.21, 0.20), Color(0.36, 0.39, 0.41))

	_add_layer(root, "HorizonApron", _build_apron_mesh(near_noise), near_mat)
	_add_layer(root, "HorizonRidgeNear", _build_ridge_mesh(
		near_noise, NEAR_BASE_R, APRON_Y - 2.0, NEAR_CREST_R, NEAR_CREST_MIN_Y, NEAR_CREST_MAX_Y, NEAR_TREE_BAND_M
	), near_mat)
	_add_layer(root, "HorizonRidgeFar", _build_ridge_mesh(
		far_noise, FAR_BASE_R, APRON_Y - 30.0, FAR_CREST_R, FAR_CREST_MIN_Y, FAR_CREST_MAX_Y, 0.0
	), far_mat)
	return root


## Seamless 0..1 ridge profile: 2D noise sampled around a circle, so 0 and TAU match.
static func crest_height(noise: FastNoiseLite, angle: float, min_y: float, max_y: float) -> float:
	var r: float = 900.0
	var n: float = noise.get_noise_2d(cos(angle) * r, sin(angle) * r)
	var detail: float = noise.get_noise_2d(cos(angle) * r * 3.1 + 517.0, sin(angle) * r * 3.1 - 211.0)
	var t: float = clampf(0.5 + n * 0.75 + detail * 0.18, 0.0, 1.0)
	return lerpf(min_y, max_y, t)


static func _make_noise(seed_val: int, freq: float) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 4
	noise.frequency = freq
	return noise


static func _make_material(shader: Shader, forest: Color, rock: Color) -> Material:
	if shader != null:
		var sm := ShaderMaterial.new()
		sm.shader = shader
		sm.set_shader_parameter(&"forest_color", forest)
		sm.set_shader_parameter(&"rock_color", rock)
		return sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = forest.lerp(rock, 0.5)
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func _add_layer(root: Node3D, layer_name: String, mesh: Mesh, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = layer_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	# The ring surrounds the camera: never frustum-cull or distance-cull it.
	mi.extra_cull_margin = 16384.0
	root.add_child(mi)


static func _ring_point(angle: float, r: float, y: float) -> Vector3:
	return Vector3(cos(angle) * r, y, sin(angle) * r)


## Inward-facing normal tilted up so the sun lights the slopes that face it.
static func _ring_normal(angle: float, up_weight: float) -> Vector3:
	return Vector3(-cos(angle) * (1.0 - up_weight), up_weight, -sin(angle) * (1.0 - up_weight)).normalized()


static func _quad(st: SurfaceTool, v: Array, n: Array, uv: Array, uv2: Array) -> void:
	# v: [a_bottom, a_top, b_bottom, b_top]
	for idx: int in [0, 1, 2, 2, 1, 3]:
		st.set_normal(n[idx])
		st.set_uv(uv[idx])
		st.set_uv2(uv2[idx])
		st.add_vertex(v[idx])


static func _build_apron_mesh(noise: FastNoiseLite) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(SEGMENTS):
		var a0: float = TAU * float(i) / float(SEGMENTS)
		var a1: float = TAU * float(i + 1) / float(SEGMENTS)
		var y0: float = APRON_Y + noise.get_noise_2d(cos(a0) * 400.0, sin(a0) * 400.0) * 3.0
		var y1: float = APRON_Y + noise.get_noise_2d(cos(a1) * 400.0, sin(a1) * 400.0) * 3.0
		var up := Vector3.UP
		_quad(st,
			[_ring_point(a0, APRON_INNER_R, APRON_Y), _ring_point(a0, NEAR_BASE_R, y0),
			_ring_point(a1, APRON_INNER_R, APRON_Y), _ring_point(a1, NEAR_BASE_R, y1)],
			[up, up, up, up],
			[Vector2(float(i) / SEGMENTS, 0.0), Vector2(float(i) / SEGMENTS, 0.05),
			Vector2(float(i + 1) / SEGMENTS, 0.0), Vector2(float(i + 1) / SEGMENTS, 0.05)],
			[Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	return st.commit()


static func _build_ridge_mesh(
	noise: FastNoiseLite, base_r: float, base_y: float, crest_r: float, min_y: float, max_y: float, band_m: float
) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(SEGMENTS):
		var a0: float = TAU * float(i) / float(SEGMENTS)
		var a1: float = TAU * float(i + 1) / float(SEGMENTS)
		var h0: float = crest_height(noise, a0, min_y, max_y)
		var h1: float = crest_height(noise, a1, min_y, max_y)
		var u0: float = float(i) / float(SEGMENTS)
		var u1: float = float(i + 1) / float(SEGMENTS)
		var nb0: Vector3 = _ring_normal(a0, 0.45)
		var nb1: Vector3 = _ring_normal(a1, 0.45)
		_quad(st,
			[_ring_point(a0, base_r, base_y), _ring_point(a0, crest_r, h0),
			_ring_point(a1, base_r, base_y), _ring_point(a1, crest_r, h1)],
			[nb0, nb0, nb1, nb1],
			[Vector2(u0, 0.0), Vector2(u0, 1.0), Vector2(u1, 0.0), Vector2(u1, 1.0)],
			[Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
		if band_m > 0.0:
			var nt0: Vector3 = _ring_normal(a0, 0.25)
			var nt1: Vector3 = _ring_normal(a1, 0.25)
			_quad(st,
				[_ring_point(a0, crest_r, h0 - 1.0), _ring_point(a0, crest_r, h0 + band_m),
				_ring_point(a1, crest_r, h1 - 1.0), _ring_point(a1, crest_r, h1 + band_m)],
				[nt0, nt0, nt1, nt1],
				[Vector2(u0, 1.0), Vector2(u0, 1.0), Vector2(u1, 1.0), Vector2(u1, 1.0)],
				[Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0)])
	return st.commit()
