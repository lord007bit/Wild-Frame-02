class_name SceneFrameSynthesizer
extends RefCounted
## Generates per-pixel depth (`PackedFloat32Array`) and subject mask (`PackedByteArray`)
## buffers from the live 3D camera frustum, and synthesizes a deterministic base
## optical scene `Image` when running under Godot's headless `Dummy` renderer
## (`res://photography/pipeline/`, PLAN.md §5.3, §13 Stage 4, §21.2).


static func build_frame_buffers(
	width: int,
	height: int,
	gpu_image: Image,
	subject: PhotoSubjectInfo,
	hour_24: float,
	weather_id: StringName,
	camera_pitch_rad: float
) -> Dictionary:
	var count: int = width * height
	var depth_buf := PackedFloat32Array()
	depth_buf.resize(count)
	var mask_buf := PackedByteArray()
	mask_buf.resize(count)

	var use_synth_image: bool = (
		gpu_image == null
		or gpu_image.is_empty()
		or gpu_image.get_width() < 8
		or _is_uniform_dummy_image(gpu_image)
	)
	var base_img: Image = gpu_image
	if not use_synth_image and (base_img.get_width() != width or base_img.get_height() != height):
		base_img = gpu_image.duplicate() as Image
		base_img.resize(width, height, Image.INTERPOLATE_BILINEAR)
	elif use_synth_image:
		base_img = Image.create(width, height, false, Image.FORMAT_RGB8)

	var horizon_v: float = clampf(0.50 + sin(camera_pitch_rad) * 0.42, 0.12, 0.88)
	# Base albedo represents 0-EV metered scene reflectance; absolute time/weather EV100 is applied in exposure_gain
	var lit_scale: float = 0.98
	if weather_id == &"rain" or weather_id == &"storm" or weather_id == &"fog":
		lit_scale = 0.90

	var has_subj: bool = subject != null and subject.has_subject and not subject.is_occluded
	var bb: Rect2 = subject.bbox_norm if has_subj else Rect2(0.0, 0.0, 0.0, 0.0)
	var subj_dist: float = subject.distance_m if has_subj else 35.0

	for y: int in range(height):
		var v: float = (float(y) + 0.5) / float(height)
		var is_sky: bool = v < horizon_v
		var bg_depth: float = 420.0 if is_sky else lerpf(160.0, 8.0, clampf((v - horizon_v) / maxf(1.0 - horizon_v, 0.05), 0.0, 1.0))

		for x: int in range(width):
			var u: float = (float(x) + 0.5) / float(width)
			var idx: int = y * width + x
			var inside_subj: bool = has_subj and bb.has_point(Vector2(u, v))

			if inside_subj and _is_inside_animal_silhouette(u, v, bb):
				depth_buf[idx] = subj_dist
				mask_buf[idx] = 1
				if use_synth_image:
					base_img.set_pixel(x, y, _sample_subject_albedo(u, v, bb, subject, lit_scale))
			else:
				depth_buf[idx] = bg_depth
				mask_buf[idx] = 0
				if use_synth_image:
					base_img.set_pixel(x, y, _sample_landscape_albedo(u, v, horizon_v, is_sky, lit_scale))

	return {
		"image": base_img,
		"depth": depth_buf,
		"subject_mask": mask_buf,
	}


static func _is_inside_animal_silhouette(u: float, v: float, bb: Rect2) -> bool:
	var lx: float = (u - bb.position.x) / maxf(bb.size.x, 0.001)
	var ly: float = (v - bb.position.y) / maxf(bb.size.y, 0.001)
	# Torso ellipse + raised head/neck ellipse + legs for crisp internal & boundary edges
	var torso_d: float = pow((lx - 0.46) / 0.38, 2.0) + pow((ly - 0.56) / 0.24, 2.0)
	var neck_d: float = pow((lx - 0.76) / 0.14, 2.0) + pow((ly - 0.34) / 0.24, 2.0)
	var head_d: float = pow((lx - 0.84) / 0.13, 2.0) + pow((ly - 0.20) / 0.12, 2.0)
	var leg_f: bool = ly > 0.62 and ly < 0.98 and (absf(lx - 0.26) < 0.055 or absf(lx - 0.68) < 0.055)
	return torso_d <= 1.0 or neck_d <= 1.0 or head_d <= 1.0 or leg_f


static func _sample_subject_albedo(
	u: float,
	v: float,
	bb: Rect2,
	subject: PhotoSubjectInfo,
	lit_scale: float
) -> Color:
	var lx: float = (u - bb.position.x) / maxf(bb.size.x, 0.001)
	var ly: float = (v - bb.position.y) / maxf(bb.size.y, 0.001)
	# High-frequency anatomical markings (eye highlight, muzzle, countershaded belly, fur bands)
	var eye_d: float = Vector2(lx - 0.86, ly - 0.18).length()
	if eye_d < 0.028:
		return Color(0.06, 0.06, 0.07, 1.0)
	if eye_d < 0.044:
		return Color(0.92, 0.88, 0.78, 1.0) * lit_scale
	var fur_stripe: float = 0.86 + 0.14 * sin(lx * 46.0 + ly * 22.0)
	var belly_mix: float = smoothstep(0.58, 0.78, ly)
	var base_c: Color = subject.coat_color.lerp(subject.secondary_color, belly_mix * 0.75)
	return Color(
		clampf(base_c.r * fur_stripe * lit_scale, 0.0, 1.0),
		clampf(base_c.g * fur_stripe * lit_scale, 0.0, 1.0),
		clampf(base_c.b * fur_stripe * lit_scale, 0.0, 1.0),
		1.0
	)


static func _sample_landscape_albedo(
	u: float,
	v: float,
	horizon_v: float,
	is_sky: bool,
	lit_scale: float
) -> Color:
	if is_sky:
		# Smooth upper sky (top 22% used for clean ISO noise measurement) + treeline silhouettes near horizon
		var sky_t: float = clampf(v / maxf(horizon_v, 0.05), 0.0, 1.0)
		var sky_col: Color = Color(0.36, 0.49, 0.68).lerp(Color(0.64, 0.72, 0.78), sky_t)
		var tree_h: float = horizon_v - (0.045 + 0.035 * absf(sin(u * 37.0) * cos(u * 19.0)))
		if v > tree_h:
			var bark_tex: float = 0.82 + 0.18 * sin(u * 140.0 + v * 90.0)
			return Color(0.14 * bark_tex * lit_scale, 0.22 * bark_tex * lit_scale, 0.13 * bark_tex * lit_scale, 1.0)
		return Color(sky_col.r * lit_scale, sky_col.g * lit_scale, sky_col.b * lit_scale, 1.0)

	var grd_t: float = clampf((v - horizon_v) / maxf(1.0 - horizon_v, 0.05), 0.0, 1.0)
	var blade: float = 0.85 + 0.15 * sin(u * 110.0 + v * 75.0)
	var meadow: Color = Color(0.22, 0.31, 0.16).lerp(Color(0.28, 0.36, 0.19), grd_t)
	return Color(
		clampf(meadow.r * blade * lit_scale, 0.0, 1.0),
		clampf(meadow.g * blade * lit_scale, 0.0, 1.0),
		clampf(meadow.b * blade * lit_scale, 0.0, 1.0),
		1.0
	)


static func _is_uniform_dummy_image(img: Image) -> bool:
	var c0: Color = img.get_pixel(0, 0)
	var w: int = img.get_width()
	var h: int = img.get_height()
	var c1: Color = img.get_pixel(w / 2, h / 2)
	var c2: Color = img.get_pixel(w - 1, h - 1)
	return c0.is_equal_approx(c1) and c1.is_equal_approx(c2)
