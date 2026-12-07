class_name PhotoEvaluator
extends RefCounted
## Analyzes a post-processed `Image` + `PhotoRecord` optical & ecological context
## to compute real pixel metrics (`mean_luminance`, `clip_ratio`, `subject_edge_sharpness`,
## `bg_edge_sharpness`, `sky_noise_stddev`), a `0–100` score, `1–5` star rating,
## medal tier (`bronze`/`silver`/`gold`/`diamond`), and specific teaching tips
## (`res://photography/evaluation/`, PLAN.md §5.4 & §21.3).


static func evaluate_photo(record: PhotoRecord, scene_kelvin: int = 5500) -> void:
	if record == null or record.captured_image == null:
		return

	var img: Image = record.captured_image
	var subj: PhotoSubjectInfo = record.subject
	_measure_image_statistics(img, subj, record)

	if subj == null or not subj.has_subject or subj.is_occluded:
		_score_landscape_or_occluded(record, subj)
		return

	record.focus_score = _compute_focus_score(record)
	record.sharpness_score = _compute_sharpness_score(record)
	record.exposure_score = _compute_exposure_score(record, scene_kelvin)
	record.composition_score = _compute_composition_score(subj)
	record.subject_score = _compute_subject_score(record, subj)
	record.disturbance_penalty = _compute_disturbance_penalty(subj)

	var raw_total: float = (
		record.focus_score
		+ record.sharpness_score
		+ record.exposure_score
		+ record.composition_score
		+ record.subject_score
		- record.disturbance_penalty
	)
	record.total_score = clampf(raw_total, 0.0, 100.0)
	record.star_rating = _stars_for_score(record.total_score)
	record.badge_tier = _badge_for_score(record.total_score)
	record.tips = _generate_teaching_tips(record, subj, scene_kelvin)


static func compute_luma_histogram_64(img: Image) -> PackedFloat32Array:
	var bins := PackedFloat32Array()
	bins.resize(64)
	if img == null or img.is_empty():
		return bins
	var w: int = img.get_width()
	var h: int = img.get_height()
	var step_x: int = maxi(1, w / 80)
	var step_y: int = maxi(1, h / 45)
	var max_bin: float = 1.0
	for y: int in range(0, h, step_y):
		for x: int in range(0, w, step_x):
			var c: Color = img.get_pixel(x, y)
			var luma: float = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
			var b_idx: int = clampi(int(luma * 63.99), 0, 63)
			bins[b_idx] += 1.0
			if bins[b_idx] > max_bin:
				max_bin = bins[b_idx]
	for i: int in range(64):
		bins[i] /= max_bin
	return bins


static func _measure_image_statistics(
	img: Image,
	subj: PhotoSubjectInfo,
	record: PhotoRecord
) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var total_px: float = float(maxi(w * h, 1))
	var sum_luma: float = 0.0
	var clipped: int = 0
	var sky_vals := PackedFloat32Array()
	var sky_y_max: int = maxi(2, int(float(h) * 0.14))

	for y: int in range(h):
		for x: int in range(w):
			var c: Color = img.get_pixel(x, y)
			var luma: float = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
			sum_luma += luma
			if luma >= 0.975 or luma <= 0.020:
				clipped += 1
			if y < sky_y_max and x >= w / 4 and x < (w * 3) / 4:
				sky_vals.append(luma)

	record.mean_luminance = sum_luma / total_px
	record.clip_ratio = float(clipped) / total_px
	record.sky_noise_stddev = _compute_patch_highpass_stddev(img, w / 4, 1, (w * 3) / 4 - 1, sky_y_max - 1)

	var has_bb: bool = subj != null and subj.has_subject and subj.bbox_norm.size.x > 0.01
	var bb: Rect2 = subj.bbox_norm if has_bb else Rect2(0.35, 0.35, 0.30, 0.30)
	record.subject_edge_sharpness = _compute_region_gradient(img, bb, false)
	record.bg_edge_sharpness = _compute_region_gradient(img, bb, true)


static func _compute_patch_highpass_stddev(img: Image, x0: int, y0: int, x1: int, y1: int) -> float:
	# Measures local pixel-to-neighbor high-frequency noise (immune to smooth vignette/sky gradients)
	var sum_sq: float = 0.0
	var n: int = 0
	for y: int in range(maxi(1, y0), mini(img.get_height() - 1, y1)):
		for x: int in range(maxi(1, x0), mini(img.get_width() - 1, x1)):
			var c: Color = img.get_pixel(x, y)
			var cr: Color = img.get_pixel(x + 1, y)
			var l0: float = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
			var l1: float = 0.2126 * cr.r + 0.7152 * cr.g + 0.0722 * cr.b
			var diff: float = (l0 - l1) * 0.707107
			sum_sq += diff * diff
			n += 1
	return sqrt(sum_sq / float(maxi(n, 1)))


static func _compute_region_gradient(img: Image, norm_bb: Rect2, invert_region: bool) -> float:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var x0: int = clampi(int(norm_bb.position.x * float(w)), 1, w - 2)
	var y0: int = clampi(int(norm_bb.position.y * float(h)), 1, h - 2)
	var x1: int = clampi(int(norm_bb.end.x * float(w)), x0 + 1, w - 1)
	var y1: int = clampi(int(norm_bb.end.y * float(h)), y0 + 1, h - 1)

	var grad_sum: float = 0.0
	var count: int = 0
	var y_start: int = int(float(h) * 0.30) if invert_region else y0
	var y_end: int = int(float(h) * 0.75) if invert_region else y1
	var x_start: int = 1 if invert_region else x0
	var x_end: int = (w - 1) if invert_region else x1

	for y: int in range(maxi(1, y_start), mini(h - 1, y_end)):
		for x: int in range(maxi(1, x_start), mini(w - 1, x_end)):
			if invert_region and x >= x0 and x <= x1 and y >= y0 and y <= y1:
				continue
			var c: Color = img.get_pixel(x, y)
			var cx: Color = img.get_pixel(x + 1, y)
			var cy: Color = img.get_pixel(x, y + 1)
			var l0: float = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
			var lx: float = 0.2126 * cx.r + 0.7152 * cx.g + 0.0722 * cx.b
			var ly: float = 0.2126 * cy.r + 0.7152 * cy.g + 0.0722 * cy.b
			grad_sum += Vector2(lx - l0, ly - l0).length()
			count += 1
	return grad_sum / float(maxi(count, 1))


static func _compute_focus_score(record: PhotoRecord) -> float:
	# Full 20 pts when CoC <= 0.045 mm; falls off smoothly as misfocus CoC grows
	var coc: float = record.coc_mm
	var base: float = 20.0 * clampf(1.0 - maxf(coc - 0.04, 0.0) / 0.85, 0.0, 1.0)
	if coc <= 0.06 and record.subject_edge_sharpness > record.bg_edge_sharpness * 1.12:
		base = minf(20.0, base + 1.5)
	return base


static func _compute_sharpness_score(record: PhotoRecord) -> float:
	var edge_factor: float = clampf(record.subject_edge_sharpness / 0.011, 0.15, 1.0)
	var defocus_pen: float = clampf((record.coc_mm - 0.08) * 18.0, 0.0, 11.0)
	var motion_pen: float = clampf((record.motion_blur_px - 1.2) * 2.2, 0.0, 16.0)
	var shake_pen: float = clampf((record.shake_blur_px - 0.8) * 2.4, 0.0, 14.0)
	var grain_pen: float = clampf((record.sky_noise_stddev - 0.028) * 120.0, 0.0, 7.5)
	return clampf(25.0 * edge_factor - defocus_pen - motion_pen - shake_pen - grain_pen, 0.0, 25.0)


static func _compute_exposure_score(record: PhotoRecord, scene_kelvin: int) -> float:
	# Target mean luminance [0.30, 0.68], minimal clipping, accurate WB
	var luma: float = record.mean_luminance
	var dist_band: float = 0.0
	if luma < 0.30:
		dist_band = (0.30 - luma) / 0.30
	elif luma > 0.68:
		dist_band = (luma - 0.68) / 0.32
	var clip_pen: float = clampf((record.clip_ratio - 0.04) * 28.0, 0.0, 10.0)
	var wb_pen: float = 0.0
	if record.wb_kelvin > 0:
		wb_pen = clampf((absf(float(record.wb_kelvin - scene_kelvin)) - 900.0) / 2200.0 * 3.5, 0.0, 3.5)
	return clampf(15.0 * (1.0 - dist_band * 0.85) - clip_pen - wb_pen, 0.0, 15.0)


static func _compute_composition_score(subj: PhotoSubjectInfo) -> float:
	# Rule-of-thirds intersections + ideal subject frame fill (3%..38%) + eye-level bonus
	var thirds: Array[Vector2] = [
		Vector2(0.333, 0.333), Vector2(0.667, 0.333),
		Vector2(0.333, 0.667), Vector2(0.667, 0.667),
	]
	var min_d: float = 9.0
	for pt: Vector2 in thirds:
		min_d = minf(min_d, subj.centroid_norm.distance_to(pt))
	var thirds_pts: float = 9.0 * clampf(1.0 - min_d / 0.38, 0.25, 1.0)

	var area: float = subj.bbox_norm.size.x * subj.bbox_norm.size.y
	var size_pts: float = 7.0
	if area < 0.025:
		size_pts = 7.0 * clampf(area / 0.025, 0.15, 1.0)
	elif area > 0.48:
		size_pts = 7.0 * clampf(1.0 - (area - 0.48) / 0.45, 0.25, 1.0)

	var border_clip: bool = (
		subj.bbox_norm.position.x < 0.01 or subj.bbox_norm.position.y < 0.01
		or subj.bbox_norm.end.x > 0.99 or subj.bbox_norm.end.y > 0.99
	)
	if border_clip:
		size_pts *= 0.65

	var angle_pts: float = 4.0 * clampf(subj.eye_level_score, 0.0, 1.0)
	return clampf(thirds_pts + size_pts + angle_pts, 0.0, 20.0)


static func _compute_subject_score(record: PhotoRecord, subj: PhotoSubjectInfo) -> float:
	var beh_pts: float = 8.0
	match subj.behavior_tag:
		&"fish_stalk", &"stalk_forage", &"flock":
			beh_pts = 12.0
		&"herd", &"investigate", &"drink":
			beh_pts = 10.5
		&"graze", &"roam", &"vigilance":
			beh_pts = 9.0
		&"rest":
			beh_pts = 7.5
		&"flee":
			beh_pts = 11.0 if not subj.was_spooked else 6.5

	var rarity_pts: float = clampf((1.15 - subj.rarity_weight) * 5.0 + 2.5, 2.0, 5.0)
	var golden_pts: float = 3.0 if (record.day_phase == &"dawn" or record.day_phase == &"dusk") else 1.2
	if record.weather_id == &"fog" or record.weather_id == &"storm" or record.weather_id == &"rain":
		golden_pts = minf(3.4, golden_pts + 0.8)
	return clampf(beh_pts + rarity_pts + golden_pts, 0.0, 20.0)


static func _compute_disturbance_penalty(subj: PhotoSubjectInfo) -> float:
	var pen: float = 0.0
	if subj.was_spooked:
		pen += 14.0
	if subj.distance_m > 0.1 and subj.distance_m < subj.comfort_distance_m * 0.55:
		pen += 6.0
	return pen


static func _score_landscape_or_occluded(record: PhotoRecord, subj: PhotoSubjectInfo) -> void:
	record.focus_score = 8.0
	record.sharpness_score = clampf(12.0 - record.shake_blur_px * 1.5, 2.0, 12.0)
	record.exposure_score = _compute_exposure_score(record, 5500)
	record.composition_score = 6.0
	record.subject_score = 0.0
	record.disturbance_penalty = 0.0
	record.total_score = clampf(record.focus_score + record.sharpness_score + record.exposure_score + record.composition_score, 0.0, 42.0)
	record.star_rating = _stars_for_score(record.total_score)
	record.badge_tier = &"none"
	var tips := PackedStringArray()
	if subj != null and subj.is_occluded:
		tips.append("Subject occluded by terrain or foliage — lean [Q/Z] or reposition for a clear sightline.")
	else:
		tips.append("No wildlife framed — scout with binoculars [B] and center AF brackets on a subject.")
	record.tips = tips


static func _generate_teaching_tips(
	record: PhotoRecord,
	subj: PhotoSubjectInfo,
	scene_kelvin: int
) -> PackedStringArray:
	var tips := PackedStringArray()
	if record.coc_mm > 0.14:
		tips.append("Subject out of focus — refocus near %.1f m ([F] AF lock) or stop down aperture." % subj.distance_m)
	if record.motion_blur_px > 1.8:
		tips.append("Subject motion blur — use 1/1000 s or faster shutter speed for moving wildlife.")
	if record.shake_blur_px > 1.4:
		tips.append("Handheld lens shake at %.0f mm — hold breath [Alt], enable IS, or plant tripod [T]." % record.focal_mm)
	if record.mean_luminance > 0.70 or (record.clip_ratio > 0.08 and record.mean_luminance > 0.52):
		tips.append("Highlights clipped (overexposed) — faster shutter, narrower f-stop, lower ISO, or negative EV.")
	elif record.mean_luminance < 0.28:
		tips.append("Underexposed shadows — open aperture, slow shutter safely, or raise ISO.")
	if record.sky_noise_stddev > 0.035:
		tips.append("High ISO sensor grain (ISO %d) — open aperture or shoot in brighter light to lower ISO." % record.iso)
	if record.wb_kelvin > 0 and absf(float(record.wb_kelvin - scene_kelvin)) > 1500.0:
		tips.append("Color cast from White Balance (%d K) — match WB preset to current sky light." % record.wb_kelvin)
	if subj.bbox_norm.size.x * subj.bbox_norm.size.y < 0.022:
		tips.append("Subject small in frame — zoom closer, switch to 600 mm [L], or stalk closer downwind.")
	if record.disturbance_penalty > 0.0:
		tips.append("Wildlife spooked (disturbance penalty) — crouch [C] and approach downwind outside comfort range.")
	if tips.is_empty():
		tips.append("Crisp optical technique — tack-sharp focus, balanced exposure, and respectful fieldcraft.")
	return tips


static func _stars_for_score(score: float) -> int:
	if score >= 88.0:
		return 5
	if score >= 74.0:
		return 4
	if score >= 58.0:
		return 3
	if score >= 40.0:
		return 2
	return 1


static func _badge_for_score(score: float) -> StringName:
	if score >= 88.0:
		return &"diamond"
	if score >= 75.0:
		return &"gold"
	if score >= 60.0:
		return &"silver"
	if score >= 45.0:
		return &"bronze"
	return &"none"
