class_name ReserveTerrainGenerator
extends RefCounted
## Builds and configures the 4.096 km x 4.096 km Terrain3D heightmap, 6-layer PBR
## splat control map, biome color/wetness map, and physics collision from
## `ReserveLayout` + `PoiCatalog` (PLAN.md §2.1, §4, §13 Stage 2, §22).

const TEXTURE_SPECS: Array[Dictionary] = [
	{
		"id": ReserveLayout.TEX_MEADOW_GRASS,
		"name": "MeadowGrass",
		"albedo": "res://world/textures/0_meadow_grass_albedo_height.png",
		"normal": "res://world/textures/0_meadow_grass_normal_rough.png",
		"uv_scale": 0.16,
		"roughness": 0.05,
	},
	{
		"id": ReserveLayout.TEX_FOREST_LITTER,
		"name": "ForestLitter",
		"albedo": "res://world/textures/1_forest_litter_albedo_height.png",
		"normal": "res://world/textures/1_forest_litter_normal_rough.png",
		"uv_scale": 0.18,
		"roughness": 0.08,
	},
	{
		"id": ReserveLayout.TEX_ALPINE_ROCK,
		"name": "AlpineRock",
		"albedo": "res://world/textures/2_alpine_rock_albedo_height.png",
		"normal": "res://world/textures/2_alpine_rock_normal_rough.png",
		"uv_scale": 0.08,
		"roughness": 0.0,
	},
	{
		"id": ReserveLayout.TEX_WETLAND_MUD,
		"name": "WetlandMud",
		"albedo": "res://world/textures/3_wetland_mud_albedo_height.png",
		"normal": "res://world/textures/3_wetland_mud_normal_rough.png",
		"uv_scale": 0.18,
		"roughness": -0.18,
	},
	{
		"id": ReserveLayout.TEX_GRAVEL_TRAIL,
		"name": "GravelTrail",
		"albedo": "res://world/textures/4_gravel_trail_albedo_height.png",
		"normal": "res://world/textures/4_gravel_trail_normal_rough.png",
		"uv_scale": 0.22,
		"roughness": 0.04,
	},
	{
		"id": ReserveLayout.TEX_FOREST_MOSS,
		"name": "ForestMoss",
		"albedo": "res://world/textures/5_forest_moss_albedo_height.png",
		"normal": "res://world/textures/5_forest_moss_normal_rough.png",
		"uv_scale": 0.2,
		"roughness": 0.06,
	},
]


static func create_terrain_node(
	vertex_spacing_m: float = 8.0,
	region_px: int = 128
) -> Terrain3D:
	var terrain := Terrain3D.new()
	terrain.name = "ReserveTerrain3D"
	terrain.add_to_group(&"terrain_3d_provider")
	terrain.free_editor_textures = false
	terrain.set("region_size", region_px)
	terrain.vertex_spacing = vertex_spacing_m
	terrain.mesh_lods = 7
	terrain.mesh_size = 48
	terrain.tessellation_level = 3
	terrain.collision_layer = AppConfig.LAYER_TERRAIN
	terrain.collision_mask = 0
	terrain.collision_radius = 256.0
	terrain.set("collision_mode", 3)

	var mat := Terrain3DMaterial.new()
	mat.set("show_checkered", false)
	terrain.material = mat

	var assets := Terrain3DAssets.new()
	_populate_texture_assets(assets)
	terrain.assets = assets
	return terrain


static func populate_terrain_data(
	terrain: Terrain3D,
	seed_value: int,
	region_px: int = 128
) -> void:
	terrain.data.change_region_size(region_px)
	var spacing_m: float = terrain.vertex_spacing
	var grid_px: int = int(roundf(ReserveLayout.WORLD_SIZE_M / spacing_m))
	var maps: Array[Image] = _generate_terrain_images(seed_value, grid_px, spacing_m)
	var import_origin := Vector3(-ReserveLayout.WORLD_HALF_EXTENT_M, 0.0, -ReserveLayout.WORLD_HALF_EXTENT_M)
	terrain.data.import_images(maps, import_origin, 0.0, 1.0)
	terrain.data.calc_height_range(true)
	if terrain.collision != null:
		terrain.collision.build()


static func _populate_texture_assets(assets: Terrain3DAssets) -> void:
	for spec: Dictionary in TEXTURE_SPECS:
		var tex_asset := Terrain3DTextureAsset.new()
		var slot_id: int = int(spec["id"])
		tex_asset.name = str(spec["name"])
		tex_asset.id = slot_id
		var alb: Texture2D = load(str(spec["albedo"])) as Texture2D
		var nrm: Texture2D = load(str(spec["normal"])) as Texture2D
		if alb != null:
			tex_asset.albedo_texture = alb
		if nrm != null:
			tex_asset.normal_texture = nrm
		tex_asset.uv_scale = float(spec["uv_scale"])
		tex_asset.roughness = float(spec["roughness"])
		tex_asset.normal_depth = 1.1
		tex_asset.detiling_rotation = 0.18
		tex_asset.detiling_shift = 0.12
		assets.set_texture_asset(slot_id, tex_asset)


static func _generate_terrain_images(
	seed_value: int,
	grid_px: int,
	step_m: float
) -> Array[Image]:
	var noise: FastNoiseLite = ReserveLayout.make_terrain_noise(seed_value)
	var total: int = grid_px * grid_px
	var heights := PackedFloat32Array()
	heights.resize(total)

	var origin_xz: float = -ReserveLayout.WORLD_HALF_EXTENT_M
	for gz: int in range(grid_px):
		var wz: float = origin_xz + float(gz) * step_m
		var row_off: int = gz * grid_px
		for gx: int in range(grid_px):
			var wx: float = origin_xz + float(gx) * step_m
			heights[row_off + gx] = ReserveLayout.sample_height(wx, wz, noise)

	var base_lut := PackedInt32Array()
	var over_lut := PackedInt32Array()
	base_lut.resize(ReserveLayout.TEXTURE_LAYER_COUNT)
	over_lut.resize(ReserveLayout.TEXTURE_LAYER_COUNT)
	for tid: int in range(ReserveLayout.TEXTURE_LAYER_COUNT):
		base_lut[tid] = int(Terrain3DUtil.enc_base(tid))
		over_lut[tid] = int(Terrain3DUtil.enc_overlay(tid))

	var blend_lut := PackedInt32Array()
	blend_lut.resize(256)
	for bv: int in range(256):
		blend_lut[bv] = int(Terrain3DUtil.enc_blend(bv))

	var controls := PackedInt32Array()
	controls.resize(total)
	var colors := PackedByteArray()
	colors.resize(total * 4)

	_fill_control_and_color_buffers(
		grid_px, step_m, heights, base_lut, over_lut, blend_lut, controls, colors
	)

	var height_img: Image = Image.create_from_data(
		grid_px, grid_px, false, Image.FORMAT_RF, heights.to_byte_array()
	)
	var control_img: Image = Image.create_from_data(
		grid_px, grid_px, false, Image.FORMAT_RF, controls.to_byte_array()
	)
	var color_img: Image = Image.create_from_data(
		grid_px, grid_px, false, Image.FORMAT_RGBA8, colors
	)

	var result: Array[Image] = []
	result.resize(Terrain3DRegion.TYPE_MAX)
	result[Terrain3DRegion.TYPE_HEIGHT] = height_img
	result[Terrain3DRegion.TYPE_CONTROL] = control_img
	result[Terrain3DRegion.TYPE_COLOR] = color_img
	return result


static func _fill_control_and_color_buffers(
	grid_px: int,
	step_m: float,
	heights: PackedFloat32Array,
	base_lut: PackedInt32Array,
	over_lut: PackedInt32Array,
	blend_lut: PackedInt32Array,
	controls: PackedInt32Array,
	colors: PackedByteArray
) -> void:
	var origin_xz: float = -ReserveLayout.WORLD_HALF_EXTENT_M
	var two_step: float = step_m * 2.0
	for gz: int in range(grid_px):
		var wz: float = origin_xz + float(gz) * step_m
		var z_prev: int = maxi(0, gz - 1) * grid_px
		var z_next: int = mini(grid_px - 1, gz + 1) * grid_px
		var row_off: int = gz * grid_px
		for gx: int in range(grid_px):
			var wx: float = origin_xz + float(gx) * step_m
			var idx: int = row_off + gx
			var h: float = heights[idx]
			var dx: float = (heights[row_off + mini(grid_px - 1, gx + 1)] - heights[row_off + maxi(0, gx - 1)]) / two_step
			var dz: float = (heights[z_next + gx] - heights[z_prev + gx]) / two_step
			var slope_deg: float = rad_to_deg(atan(sqrt(dx * dx + dz * dz)))

			var splat: Vector3 = ReserveLayout.sample_splat(wx, wz, h, slope_deg)
			var b_id: int = clampi(int(splat.x), 0, ReserveLayout.TEXTURE_LAYER_COUNT - 1)
			var o_id: int = clampi(int(splat.y), 0, ReserveLayout.TEXTURE_LAYER_COUNT - 1)
			var bl_u8: int = clampi(int(roundf(splat.z * 255.0)), 0, 255)
			controls[idx] = base_lut[b_id] | over_lut[o_id] | blend_lut[bl_u8]

			var c_off: int = idx * 4
			var wet: bool = h <= ReserveLayout.WATER_LEVEL_Y + 0.85
			colors[c_off] = 198 if wet else 242
			colors[c_off + 1] = 204 if wet else 246
			colors[c_off + 2] = 196 if wet else 238
			colors[c_off + 3] = 64 if wet else 188
