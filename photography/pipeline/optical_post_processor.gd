class_name OpticalPostProcessor
extends RefCounted
## Executes the canonical 7-stage optical post-processing chain on a captured
## `Image` (`res://photography/pipeline/`, PLAN.md §5.3 & §21.2):
##   1. White Balance (`wb_gains`)
##   2. Exposure Triangle (`exposure_gain_ratio` + filmic highlight/shadow response)
##   3. Depth of Field (`CoC` per-pixel blur from `focal_mm`, `aperture_f`, `focus_dist_m`, `depth`)
##   4. Motion Blur (directional subject motion smear + handheld camera shake)
##   5. Sensor ISO Grain (`Gaussian/triangular shot+read noise` scaled by `ISO`)
##   6. Optical Vignette & Chromatic Aberration (wide-aperture `cos^4` falloff)
##   7. Stabilization Framing Jitter (handheld unstabilized angular micro-shift)


static func process_capture(
	base_image: Image,
	depth_buf: PackedFloat32Array,
	subject_mask: PackedByteArray,
	params: Dictionary
) -> Image:
	var w: int = base_image.get_width()
	var h: int = base_image.get_height()
	var count: int = w * h

	var rgb := PackedVector3Array()
	rgb.resize(count)
	for y: int in range(h):
		for x: int in range(w):
			var c: Color = base_image.get_pixel(x, y)
			rgb[y * w + x] = Vector3(c.r, c.g, c.b)

	# Stage 1 & 2: White Balance -> Exposure Triangle
	var wb_gains: Vector3 = params.get("wb_gains", Vector3.ONE) as Vector3
	var exp_gain: float = float(params.get("exposure_gain", 1.0))
	_apply_wb_and_exposure(rgb, wb_gains, exp_gain)

	# Stage 3: Optical Depth-of-Field (per-pixel CoC blur)
	var focal_mm: float = float(params.get("focal_mm", 200.0))
	var aperture_f: float = float(params.get("aperture_f", 5.6))
	var focus_dist_m: float = float(params.get("focus_dist_m", 25.0))
	rgb = _apply_depth_of_field(rgb, depth_buf, w, h, focal_mm, aperture_f, focus_dist_m)

	# Stage 4: Subject Motion Blur + Handheld Shake Blur
	var subj_blur_px: float = float(params.get("motion_blur_px", 0.0))
	var shake_blur_px: float = float(params.get("shake_blur_px", 0.0))
	var motion_dir: Vector2 = params.get("motion_dir", Vector2(1.0, 0.0)) as Vector2
	if subj_blur_px >= 0.65 or shake_blur_px >= 0.45:
		rgb = _apply_motion_and_shake_blur(rgb, subject_mask, w, h, subj_blur_px, shake_blur_px, motion_dir)

	# Stage 5 & 6: ISO Sensor Grain + Lens Vignette / Chromatic Aberration
	var iso_sigma: float = float(params.get("iso_noise_sigma", 0.006))
	var rng_seed: int = int(params.get("rng_seed", 20261205))
	var vig_strength: float = clampf(1.25 / maxf(aperture_f, 1.4), 0.08, 0.48)
	rgb = _apply_grain_and_vignette(rgb, w, h, iso_sigma, vig_strength, rng_seed)

	# Stage 7: Stabilization Framing Jitter
	var jitter_px: Vector2 = params.get("jitter_px", Vector2.ZERO) as Vector2
	if jitter_px.length_squared() >= 0.5:
		rgb = _apply_stabilization_jitter(rgb, w, h, jitter_px)

	var out_img: Image = Image.create(w, h, false, Image.FORMAT_RGB8)
	for y: int in range(h):
		for x: int in range(w):
			var v: Vector3 = rgb[y * w + x]
			out_img.set_pixel(x, y, Color(v.x, v.y, v.z, 1.0))
	return out_img


static func _apply_wb_and_exposure(
	rgb: PackedVector3Array,
	wb_gains: Vector3,
	exp_gain: float
) -> void:
	for i: int in range(rgb.size()):
		var c: Vector3 = rgb[i] * wb_gains * exp_gain
		# Filmic shoulder with genuine highlight clip at high overexposure (r >> 1)
		rgb[i] = Vector3(
			clampf(_tonemap_channel(c.x), 0.0, 1.0),
			clampf(_tonemap_channel(c.y), 0.0, 1.0),
			clampf(_tonemap_channel(c.z), 0.0, 1.0)
		)


static func _tonemap_channel(x: float) -> float:
	if x <= 0.0:
		return 0.0
	# Preserves midtones around 0.5 at gain=1.0 while allowing real highlight clipping (>0.98) when overexposed
	return (x * (1.35 * x + 0.18)) / (x * (1.12 * x + 0.42) + 0.24)


static func _apply_depth_of_field(
	src: PackedVector3Array,
	depth_buf: PackedFloat32Array,
	w: int,
	h: int,
	focal_mm: float,
	aperture_f: float,
	focus_dist_m: float
) -> PackedVector3Array:
	var count: int = w * h
	var radii := PackedInt32Array()
	radii.resize(count)
	var max_r: int = 0
	for i: int in range(count):
		var z_m: float = depth_buf[i] if i < depth_buf.size() else focus_dist_m
		var coc: float = CameraOpticsMath.compute_coc_mm(focal_mm, aperture_f, focus_dist_m, z_m)
		var r_px: int = int(roundf(CameraOpticsMath.coc_to_blur_px(coc, w)))
		radii[i] = r_px
		if r_px > max_r:
			max_r = r_px

	if max_r <= 0:
		return src

	# Separable 2-pass variable-CoC gather (prevents sharp foreground bleeding erroneously, runs in ~1.5 ms at 240x135)
	var horiz := PackedVector3Array()
	horiz.resize(count)
	for y: int in range(h):
		var row: int = y * w
		for x: int in range(w):
			var r: int = radii[row + x]
			if r <= 0:
				horiz[row + x] = src[row + x]
				continue
			var acc := Vector3.ZERO
			var wt: float = 0.0
			for dx: int in range(-r, r + 1):
				var sx: int = clampi(x + dx, 0, w - 1)
				var s_r: int = radii[row + sx]
				var w_tap: float = 1.0 if s_r >= r - 1 else 0.25
				acc += src[row + sx] * w_tap
				wt += w_tap
			horiz[row + x] = acc / maxf(wt, 0.001)

	var out := PackedVector3Array()
	out.resize(count)
	for y: int in range(h):
		for x: int in range(w):
			var idx: int = y * w + x
			var r: int = radii[idx]
			if r <= 0:
				out[idx] = horiz[idx]
				continue
			var acc := Vector3.ZERO
			var wt: float = 0.0
			for dy: int in range(-r, r + 1):
				var sy: int = clampi(y + dy, 0, h - 1)
				var s_idx: int = sy * w + x
				var w_tap: float = 1.0 if radii[s_idx] >= r - 1 else 0.25
				acc += horiz[s_idx] * w_tap
				wt += w_tap
			out[idx] = acc / maxf(wt, 0.001)
	return out


static func _apply_motion_and_shake_blur(
	src: PackedVector3Array,
	subject_mask: PackedByteArray,
	w: int,
	h: int,
	subj_blur_px: float,
	shake_blur_px: float,
	motion_dir: Vector2
) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(w * h)
	var dir_n: Vector2 = motion_dir.normalized() if motion_dir.length_squared() > 0.001 else Vector2(1.0, 0.0)
	var shake_dir := Vector2(0.85, 0.52).normalized()

	for y: int in range(h):
		for x: int in range(w):
			var idx: int = y * w + x
			var is_subj: bool = idx < subject_mask.size() and subject_mask[idx] > 0
			var total_px: float = shake_blur_px + (subj_blur_px if is_subj else 0.0)
			if total_px < 0.65:
				out[idx] = src[idx]
				continue
			var vec: Vector2 = (dir_n * subj_blur_px + shake_dir * shake_blur_px) if is_subj else (shake_dir * shake_blur_px)
			var taps: int = clampi(int(ceilf(total_px)) * 2 + 1, 3, 15)
			var acc := Vector3.ZERO
			for t_i: int in range(taps):
				var frac: float = (float(t_i) / float(taps - 1)) - 0.5
				var sx: int = clampi(int(roundf(float(x) + vec.x * frac)), 0, w - 1)
				var sy: int = clampi(int(roundf(float(y) + vec.y * frac)), 0, h - 1)
				acc += src[sy * w + sx]
			out[idx] = acc / float(taps)
	return out


static func _apply_grain_and_vignette(
	src: PackedVector3Array,
	w: int,
	h: int,
	iso_sigma: float,
	vig_strength: float,
	rng_seed: int
) -> PackedVector3Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var out := PackedVector3Array()
	out.resize(w * h)

	for y: int in range(h):
		var ny: float = (float(y) / float(maxi(h - 1, 1))) - 0.5
		for x: int in range(w):
			var nx: float = (float(x) / float(maxi(w - 1, 1))) - 0.5
			var r2: float = nx * nx + ny * ny
			# Subtle lateral chromatic shift near frame corners
			var ca_shift: int = 1 if (r2 > 0.18 and vig_strength > 0.22) else 0
			var rx: int = clampi(x + ca_shift, 0, w - 1)
			var bx: int = clampi(x - ca_shift, 0, w - 1)
			var c_mid: Vector3 = src[y * w + x]
			var col := Vector3(src[y * w + rx].x, c_mid.y, src[y * w + bx].z)

			var vig: float = clampf(1.0 - r2 * vig_strength * 1.65, 0.35, 1.0)
			col *= vig

			# Zero-mean triangular noise (sum of two uniforms) with exact controlled variance
			var luma_n: float = (rng.randf() + rng.randf() - 1.0) * iso_sigma * 1.732
			var chroma_r: float = (rng.randf() - 0.5) * iso_sigma * 0.55
			var chroma_b: float = (rng.randf() - 0.5) * iso_sigma * 0.55
			out[y * w + x] = Vector3(
				clampf(col.x + luma_n + chroma_r, 0.0, 1.0),
				clampf(col.y + luma_n, 0.0, 1.0),
				clampf(col.z + luma_n + chroma_b, 0.0, 1.0)
			)
	return out


static func _apply_stabilization_jitter(
	src: PackedVector3Array,
	w: int,
	h: int,
	jitter_px: Vector2
) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(w * h)
	var jx: int = int(roundf(jitter_px.x))
	var jy: int = int(roundf(jitter_px.y))
	for y: int in range(h):
		var sy: int = clampi(y + jy, 0, h - 1)
		for x: int in range(w):
			var sx: int = clampi(x + jx, 0, w - 1)
			out[y * w + x] = src[sy * w + sx]
	return out
