class_name ReserveLayout
extends RefCounted
## Deterministic 4.096 km x 4.096 km ecological & hydrological layout of the
## WILD FRAME nature reserve (PLAN.md §2.1 & §22). Shared across world generation,
## foliage scattering, streaming, and the fogged GPS map with zero coupling.

const WORLD_HALF_EXTENT_M: float = 2048.0
const WORLD_SIZE_M: float = 4096.0
const WATER_LEVEL_Y: float = 14.0

# Mirror Lake (NE sector) & East River hydrological geometry
const LAKE_CENTER_XZ: Vector2 = Vector2(1180.0, -1120.0)
const LAKE_RADIUS_M: float = 365.0
const MARSH_CENTER_XZ: Vector2 = Vector2(-1120.0, 1120.0)
const MARSH_RADIUS_M: float = 420.0
const OVERLOOK_CENTER_XZ: Vector2 = Vector2(520.0, 1180.0)
const AERIE_CENTER_XZ: Vector2 = Vector2(1520.0, 1520.0)

# Terrain3D Texture Asset IDs
const TEX_MEADOW_GRASS: int = 0
const TEX_FOREST_LITTER: int = 1
const TEX_ALPINE_ROCK: int = 2
const TEX_WETLAND_MUD: int = 3
const TEX_GRAVEL_TRAIL: int = 4
## Stage 8: CC0 forest moss (cc0materials.com) on old-forest floors and cliff feet.
const TEX_FOREST_MOSS: int = 5
const TEXTURE_LAYER_COUNT: int = 6

const BIOME_IDS: Array[StringName] = [
	&"mountain_cliff",
	&"dense_forest",
	&"wetland_lake",
	&"grassland",
	&"mixed_woodland",
	&"river_valley",
	&"marsh_reedbeds",
	&"rolling_hills",
	&"remote_cliff",
]

const BIOME_NAMES: Dictionary = {
	&"mountain_cliff": "Alpine Mountain & Cliff",
	&"dense_forest": "Northern Conifer & Oak Forest",
	&"wetland_lake": "Mirror Lake Wetland",
	&"grassland": "Western Sunlit Grassland",
	&"mixed_woodland": "Central Mixed Woodland",
	&"river_valley": "Eastern River Valley",
	&"marsh_reedbeds": "Southwest Marsh & Reedbeds",
	&"rolling_hills": "Southern Rolling Overlook",
	&"remote_cliff": "Remote Eagle Crag",
}

# Connected trail segments [ax, az, bx, bz] (Hidden Glade & Aerie remain off-trail)
const TRAIL_SEGMENTS: Array[Vector4] = [
	Vector4(0.0, 0.0, -980.0, 60.0),
	Vector4(0.0, 0.0, 80.0, -1480.0),
	Vector4(80.0, -1480.0, -1180.0, -1120.0),
	Vector4(0.0, 0.0, 790.0, -980.0),
	Vector4(0.0, 0.0, 1045.0, 120.0),
	Vector4(0.0, 0.0, 520.0, 1180.0),
	Vector4(0.0, 0.0, -1080.0, 1060.0),
]


static func make_terrain_noise(seed_value: int) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = seed_value
	noise.frequency = 0.00085
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 4
	noise.fractal_lacunarity = 2.05
	noise.fractal_gain = 0.48
	return noise


static func get_river_center_x(z: float) -> float:
	return 1120.0 + sin(z * 0.0036) * 125.0 + cos(z * 0.0015) * 45.0


static func is_in_river_corridor(x: float, z: float, half_width_m: float = 28.0) -> bool:
	if z < -980.0 or z > 1980.0:
		return false
	return absf(x - get_river_center_x(z)) <= half_width_m


static func sample_biome(x: float, z: float) -> StringName:
	var pos := Vector2(x, z)
	if pos.distance_to(AERIE_CENTER_XZ) < 520.0 and x > 980.0 and z > 980.0:
		return &"remote_cliff"
	if pos.distance_to(LAKE_CENTER_XZ) < LAKE_RADIUS_M + 190.0 or (x > 650.0 and z < -650.0):
		return &"wetland_lake"
	if x < -650.0 and z < -650.0:
		return &"mountain_cliff"
	if z < -650.0:
		return &"dense_forest"
	if x < -650.0 and z > 650.0:
		return &"marsh_reedbeds"
	if x < -650.0:
		return &"grassland"
	if x > 650.0 and z <= 820.0:
		return &"river_valley"
	if z > 650.0:
		return &"rolling_hills"
	return &"mixed_woodland"


static func get_biome_display_name(biome_id: StringName) -> String:
	return str(BIOME_NAMES.get(biome_id, "Reserve Wilderness"))


static func get_trail_distance(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var best_d: float = 99999.0
	for seg: Vector4 in TRAIL_SEGMENTS:
		var a := Vector2(seg.x, seg.y)
		var b := Vector2(seg.z, seg.w)
		var ab: Vector2 = b - a
		var denom: float = maxf(ab.length_squared(), 0.001)
		var t: float = clampf((p - a).dot(ab) / denom, 0.0, 1.0)
		var d: float = p.distance_to(a + ab * t)
		if d < best_d:
			best_d = d
	return best_d


static func sample_raw_elevation(x: float, z: float, noise: FastNoiseLite) -> float:
	var n_macro: float = noise.get_noise_2d(x, z)
	var n_detail: float = noise.get_noise_2d(x * 3.7 + 900.0, z * 3.7 - 600.0)
	var h: float = 22.0 + n_macro * 9.5 + n_detail * 2.4

	# NW Alpine Mountain Rise (+115 m to +182 m)
	var nw_dx: float = maxf(0.0, (-x - 420.0) / 1450.0)
	var nw_dz: float = maxf(0.0, (-z - 420.0) / 1450.0)
	var nw_mask: float = clampf(nw_dx * nw_dz * 1.45, 0.0, 1.0)
	if nw_mask > 0.0:
		var ridge: float = 1.0 - absf(noise.get_noise_2d(x * 1.9, z * 1.9))
		h += smoothstep(0.0, 1.0, nw_mask) * (96.0 + ridge * ridge * 64.0)

	# Northern Forest & Southern Overlook hills
	var n_band: float = clampf((-z - 520.0) / 1200.0, 0.0, 1.0) * (1.0 - nw_mask)
	h += smoothstep(0.0, 1.0, n_band) * (20.0 + (n_macro * 0.5 + 0.5) * 18.0)

	var pos := Vector2(x, z)
	var overlook_t: float = 1.0 - clampf(pos.distance_to(OVERLOOK_CENTER_XZ) / 560.0, 0.0, 1.0)
	h += smoothstep(0.0, 1.0, overlook_t) * 42.0

	var aerie_t: float = 1.0 - clampf(pos.distance_to(AERIE_CENTER_XZ) / 540.0, 0.0, 1.0)
	h += smoothstep(0.0, 1.0, aerie_t) * 116.0

	# NE Mirror Lake basin depression (lakebed ~6.2 m vs water 14.0 m)
	var lake_dist: float = pos.distance_to(LAKE_CENTER_XZ)
	if lake_dist < LAKE_RADIUS_M + 220.0:
		var lt: float = 1.0 - clampf(lake_dist / (LAKE_RADIUS_M + 220.0), 0.0, 1.0)
		var target_lake_h: float = lerpf(17.5, 6.2, clampf(1.0 - lake_dist / LAKE_RADIUS_M, 0.0, 1.0))
		h = lerpf(h, target_lake_h, smoothstep(0.0, 1.0, lt))

	# East River Valley channel + Shallow Gravel Ford around Z=120
	if z >= -1080.0 and z <= 2020.0:
		var rdist: float = absf(x - get_river_center_x(z))
		if rdist < 160.0:
			var valley_t: float = 1.0 - clampf(rdist / 160.0, 0.0, 1.0)
			h = lerpf(h, 16.4 + n_detail * 0.6, smoothstep(0.0, 1.0, valley_t) * 0.85)
		if rdist < 32.0:
			var chan_t: float = 1.0 - clampf(rdist / 32.0, 0.0, 1.0)
			var ford_t: float = 1.0 - clampf(absf(z - 120.0) / 48.0, 0.0, 1.0)
			var bed_y: float = lerpf(10.6, 13.64, smoothstep(0.0, 1.0, ford_t))
			h = lerpf(h, bed_y, smoothstep(0.0, 1.0, chan_t))

	# SW Marsh & Reedbeds shallow fen pools (~13.6 m to 15.4 m)
	var marsh_dist: float = pos.distance_to(MARSH_CENTER_XZ)
	if marsh_dist < MARSH_RADIUS_M + 240.0:
		var mt: float = 1.0 - clampf(marsh_dist / (MARSH_RADIUS_M + 240.0), 0.0, 1.0)
		var fen_h: float = 14.35 + n_detail * 1.15
		h = lerpf(h, fen_h, smoothstep(0.0, 1.0, mt))

	return h


static func sample_height(x: float, z: float, noise: FastNoiseLite) -> float:
	var h: float = sample_raw_elevation(x, z, noise)
	var p := Vector2(x, z)
	for poi_id: StringName in PoiCatalog.ALL_IDS:
		var def: Dictionary = PoiCatalog.DEFINITIONS[poi_id]
		var center: Vector2 = def["xz"]
		var pad_r: float = float(def["pad_radius_m"])
		var d: float = p.distance_to(center)
		if d < pad_r * 2.2:
			var pad_h: float = maxf(WATER_LEVEL_Y + 0.65, sample_raw_elevation(center.x, center.y, noise))
			if poi_id == &"river_ford":
				pad_h = 14.35
			elif poi_id == &"marsh_boardwalk":
				pad_h = 14.25
			var blend_t: float = 1.0 - smoothstep(pad_r * 0.65, pad_r * 2.2, d)
			h = lerpf(h, pad_h, blend_t)
	return h


static func sample_splat(x: float, z: float, height: float, slope_deg: float) -> Vector3:
	# Returns Vector3(base_tex_id, overlay_tex_id, blend_0_to_1)
	if slope_deg >= 31.0 or height >= 108.0:
		var rock_blend: float = clampf((slope_deg - 26.0) / 14.0, 0.35, 1.0)
		if height >= 118.0:
			return Vector3(TEX_ALPINE_ROCK, TEX_ALPINE_ROCK, 0.0)
		return Vector3(TEX_FOREST_LITTER, TEX_ALPINE_ROCK, rock_blend)

	var trail_d: float = get_trail_distance(x, z)
	if trail_d < 4.4 and height > WATER_LEVEL_Y - 0.5:
		var tb: float = 1.0 - clampf((trail_d - 1.8) / 2.6, 0.0, 1.0)
		return Vector3(TEX_MEADOW_GRASS, TEX_GRAVEL_TRAIL, tb)

	if height <= WATER_LEVEL_Y + 1.35:
		var mud_b: float = 1.0 - clampf((height - WATER_LEVEL_Y + 0.2) / 1.55, 0.0, 1.0)
		return Vector3(TEX_MEADOW_GRASS, TEX_WETLAND_MUD, clampf(mud_b, 0.25, 1.0))

	var biome: StringName = sample_biome(x, z)
	if biome == &"dense_forest":
		var moss: float = moss_patch_factor(x, z)
		if moss > 0.52:
			return Vector3(TEX_FOREST_LITTER, TEX_FOREST_MOSS, clampf((moss - 0.52) * 3.2, 0.35, 1.0))
		return Vector3(TEX_FOREST_LITTER, TEX_MEADOW_GRASS, 0.18)
	if biome == &"mixed_woodland":
		return Vector3(TEX_MEADOW_GRASS, TEX_FOREST_LITTER, 0.52)
	if biome == &"marsh_reedbeds":
		return Vector3(TEX_WETLAND_MUD, TEX_MEADOW_GRASS, 0.38)
	if biome == &"mountain_cliff" or biome == &"remote_cliff":
		if slope_deg >= 14.0 and moss_patch_factor(x, z) > 0.6:
			return Vector3(TEX_ALPINE_ROCK, TEX_FOREST_MOSS, 0.55)
		return Vector3(TEX_FOREST_LITTER, TEX_ALPINE_ROCK, 0.65)
	return Vector3(TEX_MEADOW_GRASS, TEX_FOREST_LITTER, 0.12)


## Stage 8: deterministic 0..1 moss patchiness (cheap domain-warped sines, no noise object).
static func moss_patch_factor(x: float, z: float) -> float:
	var a: float = sin(x * 0.031 + sin(z * 0.017) * 2.3)
	var b: float = cos(z * 0.027 + sin(x * 0.013) * 1.7)
	return clampf(0.5 + 0.5 * a * b, 0.0, 1.0)
