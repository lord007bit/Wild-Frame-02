class_name ColorGradingLutLibrary
extends RefCounted
## Loads the 4 calibrated `256x16` (`16x16x16`) sRGB color-grading LUT strips in
## `res://world/grading/` and builds/updates an `ImageTexture3D` with smooth
## continuous cross-blending across time-of-day & weather moods
## (`res://world/atmosphere/`, PLAN.md §13 Stage 6, §23).
## Instance-owned (zero static Object caches) so headless shutdown never leaks.

const LUT_NEUTRAL_DAYLIGHT: StringName = &"neutral_daylight"
const LUT_MORNING_MIST: StringName = &"crisp_morning_mist"
const LUT_GOLDEN_HOUR: StringName = &"warm_golden_hour"
const LUT_COOL_TWILIGHT: StringName = &"cool_twilight"

const LUT_SIZE: int = 16

const LUT_PATHS: Dictionary = {
	LUT_NEUTRAL_DAYLIGHT: "res://world/grading/lut_neutral_daylight.png",
	LUT_MORNING_MIST: "res://world/grading/lut_crisp_morning_mist.png",
	LUT_GOLDEN_HOUR: "res://world/grading/lut_warm_golden_hour.png",
	LUT_COOL_TWILIGHT: "res://world/grading/lut_cool_twilight.png",
}

var active_primary_lut: StringName = LUT_NEUTRAL_DAYLIGHT
var active_secondary_lut: StringName = LUT_NEUTRAL_DAYLIGHT
var active_blend_weight: float = 0.0

var _strip_images: Dictionary = {}
var _lut_texture_3d: ImageTexture3D
var _last_signature: String = ""


func load_all_strips() -> int:
	_strip_images.clear()
	for lut_id: Variant in LUT_PATHS.keys():
		var key: StringName = lut_id as StringName
		var path: String = str(LUT_PATHS[key])
		var img: Image = _load_strip_image(path)
		if img != null and img.get_width() == LUT_SIZE * LUT_SIZE and img.get_height() == LUT_SIZE:
			_strip_images[key] = img
	return _strip_images.size()


func has_lut(lut_id: StringName) -> bool:
	return _strip_images.has(lut_id)


func clear() -> void:
	_strip_images.clear()
	_lut_texture_3d = null
	_last_signature = ""


func update_blended_lut_3d(
	primary_id: StringName,
	secondary_id: StringName,
	blend_weight: float
) -> ImageTexture3D:
	if _strip_images.is_empty():
		load_all_strips()
	var key_a: StringName = primary_id if _strip_images.has(primary_id) else LUT_NEUTRAL_DAYLIGHT
	var key_b: StringName = secondary_id if _strip_images.has(secondary_id) else key_a
	var w: float = clampf(snappedf(blend_weight, 0.02), 0.0, 1.0)
	if key_a == key_b or w <= 0.001:
		key_b = key_a
		w = 0.0

	var sig: String = "%s|%s|%.2f" % [String(key_a), String(key_b), w]
	if sig == _last_signature and _lut_texture_3d != null:
		return _lut_texture_3d

	active_primary_lut = key_a
	active_secondary_lut = key_b
	active_blend_weight = w
	_last_signature = sig

	var strip_a: Image = _strip_images.get(key_a) as Image
	var strip_b: Image = _strip_images.get(key_b) as Image
	if strip_a == null:
		return null

	var slices: Array[Image] = _slice_and_blend_strips(strip_a, strip_b, w)
	if _lut_texture_3d == null:
		_lut_texture_3d = ImageTexture3D.new()
		_lut_texture_3d.create(Image.FORMAT_RGB8, LUT_SIZE, LUT_SIZE, LUT_SIZE, false, slices)
	else:
		_lut_texture_3d.update(slices)
	return _lut_texture_3d


func sample_blended_color(norm_rgb: Color) -> Color:
	var strip_a: Image = _strip_images.get(active_primary_lut) as Image
	if strip_a == null:
		return norm_rgb
	var r_i: int = clampi(int(roundf(norm_rgb.r * float(LUT_SIZE - 1))), 0, LUT_SIZE - 1)
	var g_i: int = clampi(int(roundf(norm_rgb.g * float(LUT_SIZE - 1))), 0, LUT_SIZE - 1)
	var b_i: int = clampi(int(roundf(norm_rgb.b * float(LUT_SIZE - 1))), 0, LUT_SIZE - 1)
	var px_x: int = b_i * LUT_SIZE + r_i
	var ca: Color = strip_a.get_pixel(px_x, g_i)
	if active_blend_weight <= 0.001:
		return ca
	var strip_b: Image = _strip_images.get(active_secondary_lut) as Image
	if strip_b == null:
		return ca
	return ca.lerp(strip_b.get_pixel(px_x, g_i), active_blend_weight)


func _load_strip_image(res_path: String) -> Image:
	var img: Image = null
	if ResourceLoader.exists(res_path):
		var tex: Texture2D = load(res_path) as Texture2D
		if tex != null:
			img = tex.get_image()
	if img == null:
		var abs_path: String = ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_path):
			var raw := Image.new()
			if raw.load(abs_path) == OK:
				img = raw
	if img != null and img.get_format() != Image.FORMAT_RGB8:
		img = img.duplicate() as Image
		img.convert(Image.FORMAT_RGB8)
	return img


func _slice_and_blend_strips(
	strip_a: Image,
	strip_b: Image,
	weight: float
) -> Array[Image]:
	var blended_strip: Image = strip_a
	if weight > 0.001 and strip_b != null:
		var raw_a: PackedByteArray = strip_a.get_data()
		var raw_b: PackedByteArray = strip_b.get_data()
		var out_bytes := PackedByteArray()
		var count: int = mini(raw_a.size(), raw_b.size())
		out_bytes.resize(count)
		var inv_w: float = 1.0 - weight
		for i: int in range(count):
			out_bytes[i] = clampi(int(roundf(float(raw_a[i]) * inv_w + float(raw_b[i]) * weight)), 0, 255)
		blended_strip = Image.create_from_data(LUT_SIZE * LUT_SIZE, LUT_SIZE, false, Image.FORMAT_RGB8, out_bytes)

	var layers: Array[Image] = []
	for b_idx: int in range(LUT_SIZE):
		var rect := Rect2i(b_idx * LUT_SIZE, 0, LUT_SIZE, LUT_SIZE)
		layers.append(blended_strip.get_region(rect))
	return layers
