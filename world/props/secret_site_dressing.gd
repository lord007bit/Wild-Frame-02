class_name SecretSiteDressing
extends Node3D
## Stage 8 physical dressing for the reserve secrets (`res://world/props/`, PLAN.md §13
## Stage 8), built from the Stage 8 CC0 optional textures (cc0materials.com):
## - standing dead **birch snags** and fallen **birch logs** (Birch Bark PBR)
## - **moss-covered boulders** (Poly Haven boulder + triplanar Forest Moss overlay)
## Each site keeps a 4 m clear core so the discovery spot stays walkable. Everything is
## static, grounded on the terrain, collidable (ENV_STATIC) and fades out at 420 m.

const BIRCH_ALBEDO: String = "res://world/props/textures/birch_bark_albedo.jpg"
const BIRCH_NORMAL: String = "res://world/props/textures/birch_bark_normal.png"
const BIRCH_ORM: String = "res://world/props/textures/birch_bark_orm.png"
const MOSS_ALBEDO: String = "res://world/props/textures/forest_moss_albedo.jpg"
const MOSS_ORM: String = "res://world/props/textures/forest_moss_orm.png"
const MOSS_SHADER: String = "res://world/props/shaders/moss_cover.gdshader"
const BOULDER_GLB: String = "res://world/foliage/boulder_namaqualand_a.glb"
const CLEAR_CORE_M: float = 4.0
const VISIBILITY_END_M: float = 420.0

## Per-secret recipe: counts of snags / logs / boulders and the scatter radius (m).
const RECIPES: Dictionary = {
	&"secret_glade_spring": {"snags": 7, "logs": 3, "boulders": 4, "radius": 14.0},
	&"secret_ancient_sett": {"snags": 2, "logs": 2, "boulders": 3, "radius": 11.0},
	&"secret_thousand_year_oak": {"snags": 0, "logs": 2, "boulders": 0, "radius": 13.0},
	&"secret_heron_rookery": {"snags": 4, "logs": 1, "boulders": 0, "radius": 12.0},
	&"secret_rangers_cache": {"snags": 3, "logs": 1, "boulders": 1, "radius": 8.0},
	&"secret_feather_ledge": {"snags": 0, "logs": 0, "boulders": 5, "radius": 9.0},
	&"secret_moss_boulder_field": {"snags": 2, "logs": 2, "boulders": 11, "radius": 22.0},
}

var birch_material: StandardMaterial3D
var moss_overlay: ShaderMaterial
var piece_count: int = 0
var _height_sampler: Callable = Callable()
var _boulder_scene: PackedScene


func build_all(height_sampler: Callable) -> void:
	_height_sampler = height_sampler
	_make_materials()
	if ResourceLoader.exists(BOULDER_GLB):
		_boulder_scene = load(BOULDER_GLB) as PackedScene
	for sid: StringName in SecretCatalog.ORDERED_IDS:
		var def: Dictionary = SecretCatalog.get_definition(sid)
		if RECIPES.has(sid):
			_build_site(sid, def["xz"] as Vector2, RECIPES[sid] as Dictionary)


func _exit_tree() -> void:
	_height_sampler = Callable()


func _make_materials() -> void:
	birch_material = StandardMaterial3D.new()
	birch_material.albedo_texture = load(BIRCH_ALBEDO) as Texture2D
	birch_material.normal_enabled = true
	birch_material.normal_texture = load(BIRCH_NORMAL) as Texture2D
	var orm: Texture2D = load(BIRCH_ORM) as Texture2D
	birch_material.ao_enabled = true
	birch_material.ao_texture = orm
	birch_material.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	birch_material.roughness_texture = orm
	birch_material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	birch_material.uv1_scale = Vector3(1.0, 3.0, 1.0)
	moss_overlay = ShaderMaterial.new()
	moss_overlay.shader = load(MOSS_SHADER) as Shader
	moss_overlay.set_shader_parameter(&"moss_albedo", load(MOSS_ALBEDO) as Texture2D)
	moss_overlay.set_shader_parameter(&"moss_orm", load(MOSS_ORM) as Texture2D)


func _build_site(sid: StringName, center: Vector2, recipe: Dictionary) -> void:
	var site := Node3D.new()
	site.name = String(sid).to_pascal_case()
	add_child(site)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(sid))
	var radius: float = float(recipe["radius"])
	for i: int in range(int(recipe["snags"])):
		_add_snag(site, _scatter(center, radius, rng), rng)
	for i: int in range(int(recipe["logs"])):
		_add_log(site, _scatter(center, radius, rng), rng)
	for i: int in range(int(recipe["boulders"])):
		_add_boulder(site, _scatter(center, radius, rng), rng)


## Random point in the ring [CLEAR_CORE_M, radius] around `center` (pure given rng).
static func scatter_point(center: Vector2, radius: float, rng: RandomNumberGenerator) -> Vector2:
	var r: float = rng.randf_range(CLEAR_CORE_M, maxf(CLEAR_CORE_M + 0.5, radius))
	var a: float = rng.randf_range(0.0, TAU)
	return center + Vector2(cos(a), sin(a)) * r


func _scatter(center: Vector2, radius: float, rng: RandomNumberGenerator) -> Vector3:
	var p: Vector2 = scatter_point(center, radius, rng)
	return Vector3(p.x, _ground_y(p.x, p.y), p.y)


func _add_snag(site: Node3D, pos: Vector3, rng: RandomNumberGenerator) -> void:
	var h: float = rng.randf_range(4.5, 9.0)
	var r: float = rng.randf_range(0.14, 0.24)
	var mesh := CylinderMesh.new()
	mesh.height = h
	mesh.bottom_radius = r
	mesh.top_radius = r * 0.55
	mesh.radial_segments = 14
	mesh.rings = 1
	var mi: MeshInstance3D = _mesh_instance(mesh, birch_material)
	mi.position = Vector3(0.0, h * 0.5 - 0.2, 0.0)
	var body: StaticBody3D = _static_body(site, pos, rng.randf_range(0.0, TAU))
	body.rotate_object_local(Vector3.FORWARD, rng.randf_range(-0.06, 0.06))
	body.add_child(mi)
	var shape := CylinderShape3D.new()
	shape.height = h
	shape.radius = r
	_add_shape(body, shape, mi.position)


func _add_log(site: Node3D, pos: Vector3, rng: RandomNumberGenerator) -> void:
	var length: float = rng.randf_range(3.0, 6.5)
	var r: float = rng.randf_range(0.18, 0.32)
	var mesh := CylinderMesh.new()
	mesh.height = length
	mesh.bottom_radius = r
	mesh.top_radius = r * 0.8
	mesh.radial_segments = 14
	mesh.rings = 1
	var mi: MeshInstance3D = _mesh_instance(mesh, birch_material)
	mi.material_overlay = moss_overlay
	mi.rotation = Vector3(0.0, 0.0, PI * 0.5)
	mi.position = Vector3(0.0, r * 0.8, 0.0)
	var body: StaticBody3D = _static_body(site, pos, rng.randf_range(0.0, TAU))
	body.add_child(mi)
	var shape := CylinderShape3D.new()
	shape.height = length
	shape.radius = r
	_add_shape(body, shape, mi.position, mi.rotation)


func _add_boulder(site: Node3D, pos: Vector3, rng: RandomNumberGenerator) -> void:
	var s: float = rng.randf_range(0.8, 1.8)
	var body: StaticBody3D = _static_body(site, pos, rng.randf_range(0.0, TAU))
	if _boulder_scene != null:
		var inst: Node3D = _boulder_scene.instantiate() as Node3D
		inst.scale = Vector3.ONE * s
		inst.position = Vector3(0.0, -0.15 * s, 0.0)
		body.add_child(inst)
		_apply_overlay_recursive(inst)
	var shape := SphereShape3D.new()
	shape.radius = 0.75 * s
	_add_shape(body, shape, Vector3(0.0, 0.25 * s, 0.0))


func _static_body(site: Node3D, pos: Vector3, yaw: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = AppConfig.LAYER_ENVIRONMENT_STATIC
	body.collision_mask = 0
	body.position = pos
	body.rotation.y = yaw
	site.add_child(body)
	piece_count += 1
	return body


func _mesh_instance(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.visibility_range_end = VISIBILITY_END_M
	mi.visibility_range_end_margin = 30.0
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	return mi


func _apply_overlay_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		mi.material_overlay = moss_overlay
		mi.visibility_range_end = VISIBILITY_END_M
	for ch: Node in node.get_children():
		_apply_overlay_recursive(ch)


static func _add_shape(body: StaticBody3D, shape: Shape3D, at: Vector3, rot: Vector3 = Vector3.ZERO) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = at
	cs.rotation = rot
	body.add_child(cs)


func _ground_y(wx: float, wz: float) -> float:
	if _height_sampler.is_valid():
		var h: Variant = _height_sampler.call(wx, wz)
		if h is float and not is_nan(float(h)):
			return float(h)
	return ReserveLayout.WATER_LEVEL_Y + 1.0
