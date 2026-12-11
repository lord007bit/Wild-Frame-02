class_name CameraViewfinderHud
extends Control
## Quiet-chrome optical camera viewfinder HUD (`res://ui/camera/`, PLAN.md §5.2, §9, §23).
## Uses user-provided `hud_*.svg` line icons + `badge_*.svg` medals, rule-of-thirds
## hairline frame, AF lock reticle, live histogram bar widget, tabular EXIF bar,
## and post-capture review toast. Zero direct dependencies on `photography/`.

const COLOR_TEXT_PRIMARY: Color = Color(0.902, 0.918, 0.906, 1.0)
const COLOR_TEXT_SECONDARY: Color = Color(0.616, 0.655, 0.627, 1.0)
const COLOR_TEXT_MUTED: Color = Color(0.420, 0.455, 0.431, 1.0)
const COLOR_ACCENT_AMBER: Color = Color(0.839, 0.604, 0.263, 1.0)
const COLOR_AF_LOCKED: Color = Color(0.490, 0.780, 0.545, 0.96)
const COLOR_GRID_HAIRLINE: Color = Color(0.902, 0.918, 0.906, 0.14)
const COLOR_SURFACE_HUD: Color = Color(0.055, 0.067, 0.060, 0.80)

var is_viewfinder_active: bool = false
var current_settings: Dictionary = {}
var last_evaluated_photo: PhotoRecord

var _vf_root: Control
var _af_icon: AfBracketReticle
var _evf_rect: ColorRect
var _evf_mat: ShaderMaterial
var _af_dist_label: Label
var _exif_strip_label: Label
var _lens_badge_label: Label
var _ev_meter_label: Label
var _battery_label: Label
var _shots_label: Label
var _hist_container: PanelContainer
var _hist_bars: Array[ColorRect] = []
var _shutter_flash: ColorRect
var _toast_panel: PanelContainer
var _toast_thumb: TextureRect
var _toast_badge: TextureRect
var _toast_title: Label
var _toast_tip: Label
var _toast_timer: float = 0.0
var _flash_alpha: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if theme == null:
		theme = load("res://ui/theme/wf_theme.tres") as Theme
	_build_viewfinder_ui()
	_build_capture_toast()
	_connect_signals()


func _exit_tree() -> void:
	_disconnect_signals()


func _process(delta: float) -> void:
	if _flash_alpha > 0.0 and _shutter_flash != null:
		_flash_alpha = maxf(0.0, _flash_alpha - delta * 6.5)
		_shutter_flash.color = Color(0.04, 0.05, 0.04, _flash_alpha)
		_shutter_flash.visible = _flash_alpha > 0.01

	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _toast_panel != null:
			_toast_panel.visible = false


func get_displayed_exif_text() -> String:
	return _exif_strip_label.text if _exif_strip_label != null else ""


func _build_viewfinder_ui() -> void:
	_vf_root = Control.new()
	_vf_root.name = "ViewfinderRoot"
	_vf_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vf_root.visible = false
	_vf_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_vf_root)

	_build_evf_preview(_vf_root)
	_build_thirds_grid(_vf_root)
	_build_af_reticle(_vf_root)
	_build_top_right_histogram(_vf_root)
	_build_bottom_exif_bar(_vf_root)

	_shutter_flash = ColorRect.new()
	_shutter_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shutter_flash.color = Color(0.04, 0.05, 0.04, 0.0)
	_shutter_flash.visible = false
	_shutter_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shutter_flash)


## Exposure / white-balance simulation under the viewfinder overlays (#14).
func _build_evf_preview(parent: Control) -> void:
	var sh: Shader = load("res://ui/camera/evf_preview.gdshader") as Shader
	if sh == null:
		return
	_evf_mat = ShaderMaterial.new()
	_evf_mat.shader = sh
	_evf_rect = ColorRect.new()
	_evf_rect.name = "EvfExposurePreview"
	_evf_rect.material = _evf_mat
	_evf_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_evf_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(_evf_rect)


func _build_thirds_grid(parent: Control) -> void:
	for frac: float in [0.3333, 0.6667]:
		var v_line := ColorRect.new()
		v_line.anchor_left = frac
		v_line.anchor_right = frac
		v_line.anchor_top = 0.08
		v_line.anchor_bottom = 0.88
		v_line.offset_right = 1.0
		v_line.color = COLOR_GRID_HAIRLINE
		v_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(v_line)

		var h_line := ColorRect.new()
		h_line.anchor_left = 0.08
		h_line.anchor_right = 0.92
		h_line.anchor_top = frac * 0.80 + 0.08
		h_line.anchor_bottom = frac * 0.80 + 0.08
		h_line.offset_bottom = 1.0
		h_line.color = COLOR_GRID_HAIRLINE
		h_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(h_line)


func _build_af_reticle(parent: Control) -> void:
	_af_icon = AfBracketReticle.new()
	_af_icon.custom_minimum_size = Vector2(44.0, 44.0)
	_af_icon.set_anchors_preset(Control.PRESET_CENTER)
	_af_icon.offset_left = -22.0
	_af_icon.offset_top = -22.0
	_af_icon.offset_right = 22.0
	_af_icon.offset_bottom = 22.0
	_af_icon.core_color = COLOR_ACCENT_AMBER
	parent.add_child(_af_icon)

	_af_dist_label = Label.new()
	_af_dist_label.theme_type_variation = &"MonoLabel"
	_af_dist_label.text = "AF-S · 25.0 m"
	_af_dist_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_af_dist_label.set_anchors_preset(Control.PRESET_CENTER)
	_af_dist_label.offset_left = -90.0
	_af_dist_label.offset_top = 28.0
	_af_dist_label.offset_right = 90.0
	_af_dist_label.offset_bottom = 48.0
	_af_dist_label.add_theme_color_override("font_color", COLOR_TEXT_SECONDARY)
	_af_dist_label.add_theme_font_size_override("font_size", 12)
	parent.add_child(_af_dist_label)


func _build_top_right_histogram(parent: Control) -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	margin.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(margin)

	_hist_container = PanelContainer.new()
	_hist_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(_hist_container)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	_hist_container.add_child(vbox)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	vbox.add_child(hdr)

	var h_icon := TextureRect.new()
	h_icon.texture = load("res://ui/icons/camera/hud_histogram.svg") as Texture2D
	h_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	h_icon.custom_minimum_size = Vector2(14.0, 14.0)
	h_icon.modulate = COLOR_TEXT_SECONDARY
	hdr.add_child(h_icon)

	var h_lbl := Label.new()
	h_lbl.text = "Luminance [H]"
	h_lbl.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
	h_lbl.add_theme_font_size_override("font_size", 11)
	hdr.add_child(h_lbl)

	var bars_row := HBoxContainer.new()
	bars_row.custom_minimum_size = Vector2(128.0, 36.0)
	bars_row.add_theme_constant_override("separation", 1)
	bars_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(bars_row)

	for _i: int in range(32):
		var col_holder := Control.new()
		col_holder.custom_minimum_size = Vector2(3.0, 36.0)
		bars_row.add_child(col_holder)
		var bar := ColorRect.new()
		bar.anchor_left = 0.0
		bar.anchor_right = 1.0
		bar.anchor_top = 0.7
		bar.anchor_bottom = 1.0
		bar.color = Color(0.82, 0.85, 0.83, 0.78)
		col_holder.add_child(bar)
		_hist_bars.append(bar)


func _build_bottom_exif_bar(parent: Control) -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	margin.grow_vertical = Control.GROW_DIRECTION_BEGIN
	margin.add_theme_constant_override("margin_bottom", 24)
	margin.add_theme_constant_override("margin_left", 64)
	margin.add_theme_constant_override("margin_right", 64)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(margin)

	var center := HBoxContainer.new()
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(center)

	var bar_panel := PanelContainer.new()
	bar_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(bar_panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	bar_panel.add_child(row)

	_lens_badge_label = Label.new()
	_lens_badge_label.text = "100-400 mm"
	_lens_badge_label.add_theme_color_override("font_color", COLOR_ACCENT_AMBER)
	_lens_badge_label.add_theme_font_size_override("font_size", 12)
	row.add_child(_lens_badge_label)

	_exif_strip_label = Label.new()
	_exif_strip_label.theme_type_variation = &"MonoLabel"
	_exif_strip_label.text = "200 mm · f/5.6 · 1/1000 s · ISO 400 · 5500 K"
	_exif_strip_label.add_theme_color_override("font_color", COLOR_TEXT_PRIMARY)
	_exif_strip_label.add_theme_font_size_override("font_size", 13)
	row.add_child(_exif_strip_label)

	var m_icon := _make_hud_icon("res://ui/icons/camera/hud_metering_mode.svg")
	row.add_child(m_icon)

	_ev_meter_label = Label.new()
	_ev_meter_label.theme_type_variation = &"MonoLabel"
	_ev_meter_label.text = "+0.0 EV"
	_ev_meter_label.add_theme_color_override("font_color", COLOR_TEXT_SECONDARY)
	_ev_meter_label.add_theme_font_size_override("font_size", 12)
	row.add_child(_ev_meter_label)

	row.add_child(_make_hud_icon("res://ui/icons/camera/hud_sd_card.svg"))
	_shots_label = Label.new()
	_shots_label.theme_type_variation = &"MonoLabel"
	_shots_label.text = "250"
	_shots_label.add_theme_color_override("font_color", COLOR_TEXT_SECONDARY)
	_shots_label.add_theme_font_size_override("font_size", 12)
	row.add_child(_shots_label)

	row.add_child(_make_hud_icon("res://ui/icons/camera/hud_battery.svg"))
	_battery_label = Label.new()
	_battery_label.theme_type_variation = &"MonoLabel"
	_battery_label.text = "96%"
	_battery_label.add_theme_color_override("font_color", COLOR_TEXT_SECONDARY)
	_battery_label.add_theme_font_size_override("font_size", 12)
	row.add_child(_battery_label)


func _build_capture_toast() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	margin.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	margin.grow_vertical = Control.GROW_DIRECTION_BEGIN
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_bottom", 84)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)

	_toast_panel = PanelContainer.new()
	_toast_panel.visible = false
	_toast_panel.custom_minimum_size = Vector2(340.0, 0.0)
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(_toast_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	_toast_panel.add_child(hbox)

	_toast_thumb = TextureRect.new()
	_toast_thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_toast_thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_toast_thumb.custom_minimum_size = Vector2(96.0, 54.0)
	hbox.add_child(_toast_thumb)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 4)
	hbox.add_child(vbox)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 6)
	vbox.add_child(title_row)

	_toast_badge = TextureRect.new()
	_toast_badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_toast_badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_toast_badge.custom_minimum_size = Vector2(20.0, 20.0)
	title_row.add_child(_toast_badge)

	_toast_title = Label.new()
	_toast_title.text = "Roe Deer · 84 / 100"
	_toast_title.add_theme_color_override("font_color", COLOR_TEXT_PRIMARY)
	_toast_title.add_theme_font_size_override("font_size", 13)
	title_row.add_child(_toast_title)

	_toast_tip = Label.new()
	_toast_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_tip.text = "Press [G] to open gallery"
	_toast_tip.add_theme_color_override("font_color", COLOR_TEXT_SECONDARY)
	_toast_tip.add_theme_font_size_override("font_size", 11)
	vbox.add_child(_toast_tip)


func _make_hud_icon(res_path: String) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = load(res_path) as Texture2D
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(15.0, 15.0)
	tr.modulate = COLOR_TEXT_SECONDARY
	return tr


func _on_equipment_changed(equip_id: StringName, is_raised: bool) -> void:
	is_viewfinder_active = is_raised and equip_id == &"camera"
	if _vf_root != null:
		_vf_root.visible = is_viewfinder_active


func _on_camera_settings_changed(snap: Dictionary) -> void:
	current_settings = snap
	if _lens_badge_label != null:
		var drive_tag: String = "BURST" if bool(snap.get("burst_enabled", false)) else "SGL"
		var is_tag: String = "IS" if bool(snap.get("is_enabled", true)) else "IS OFF"
		_lens_badge_label.text = "%s · %s" % [drive_tag, is_tag]
	if _exif_strip_label != null:
		_exif_strip_label.text = "%d mm · f/%.1f · %s · ISO %d · %d K" % [
			int(roundf(float(snap.get("focal_mm", 200.0)))),
			float(snap.get("aperture_f", 5.6)),
			str(snap.get("shutter_label", "1/1000 s")),
			int(snap.get("iso", 400)),
			int(snap.get("wb_kelvin", 5500)),
		]
	if _ev_meter_label != null:
		var ev: float = float(snap.get("ev_comp", 0.0))
		_ev_meter_label.text = "%+.1f EV" % ev
		_ev_meter_label.add_theme_color_override(
			"font_color", COLOR_ACCENT_AMBER if absf(ev) > 0.05 else COLOR_TEXT_SECONDARY
		)
	if _shots_label != null:
		_shots_label.text = str(int(snap.get("remaining_shots", 250)))
	if _battery_label != null:
		_battery_label.text = "%d%%" % int(snap.get("battery_pct", 96))
	if _hist_container != null:
		_hist_container.visible = bool(snap.get("histogram_visible", true))
	_refresh_af_display(
		bool(snap.get("af_locked", false)),
		float(snap.get("focus_dist_m", 25.0)),
		snap.get("af_mode", &"af_s") as StringName,
		snap.get("subject_species", &"") as StringName
	)
	_refresh_synthetic_histogram(float(snap.get("exposure_gain", 1.0)))
	if _evf_mat != null:
		# EVFs limit their simulation range so the scene never goes fully black (±5 EV).
		_evf_mat.set_shader_parameter(&"exposure_gain", clampf(float(snap.get("exposure_gain", 1.0)), 1.0 / 32.0, 32.0))
		_evf_mat.set_shader_parameter(&"wb_gains", snap.get("wb_gains", Vector3.ONE) as Vector3)


func _on_camera_af_updated(locked: bool, dist_m: float, _pt: Vector2, sp_id: StringName) -> void:
	var mode: StringName = current_settings.get("af_mode", &"af_s") as StringName
	_refresh_af_display(locked, dist_m, mode, sp_id)


func _refresh_af_display(locked: bool, dist_m: float, mode: StringName, sp_id: StringName) -> void:
	if _af_icon != null:
		_af_icon.core_color = COLOR_AF_LOCKED if locked else (Color(0.92, 0.93, 0.9) if mode == &"mf" else COLOR_ACCENT_AMBER)
		_af_icon.locked = locked
	if _af_dist_label != null:
		var mode_txt: String = String(mode).to_upper().replace("_", "-")
		var sp_txt: String = (" · " + String(sp_id).replace("_", " ").capitalize()) if sp_id != &"" else ""
		_af_dist_label.text = "%s · %.1f m%s" % [mode_txt, dist_m, sp_txt]


func _on_shutter_fired(_is_burst: bool, _shutter_s: float, _focal_mm: float) -> void:
	_flash_alpha = 0.55 if AppConfig.shutter_flash_enabled else 0.0


func _on_photo_evaluated(photo_res: Resource) -> void:
	var rec: PhotoRecord = photo_res as PhotoRecord
	if rec == null:
		return
	last_evaluated_photo = rec
	if rec.captured_image != null:
		_update_histogram_from_image(rec.captured_image)
	if _toast_panel == null:
		return
	if rec.thumbnail_image != null:
		_toast_thumb.texture = ImageTexture.create_from_image(rec.thumbnail_image)
	elif rec.captured_image != null:
		_toast_thumb.texture = ImageTexture.create_from_image(rec.captured_image)

	_toast_badge.texture = _badge_texture_for_tier(rec.badge_tier)
	_toast_badge.visible = (_toast_badge.texture != null)
	var subj_lbl: String = rec.subject.common_name if (rec.subject != null and rec.subject.has_subject) else "Landscape"
	_toast_title.text = "%s · %d / 100  [G]" % [subj_lbl, int(roundf(rec.total_score))]
	_toast_tip.text = rec.tips[0] if rec.tips.size() > 0 else "Saved to gallery"
	_toast_panel.visible = true
	_toast_timer = 4.2


func _badge_texture_for_tier(tier: StringName) -> Texture2D:
	match tier:
		&"diamond":
			return load("res://ui/icons/camera/badge_diamond.svg") as Texture2D
		&"gold":
			return load("res://ui/icons/camera/badge_gold.svg") as Texture2D
		&"silver":
			return load("res://ui/icons/camera/badge_silver.svg") as Texture2D
		&"bronze":
			return load("res://ui/icons/camera/badge_bronze.svg") as Texture2D
		_:
			return null


func _refresh_synthetic_histogram(exp_gain: float) -> void:
	var center_bin: float = clampf(0.46 * pow(clampf(exp_gain, 0.05, 8.0), 0.45), 0.05, 0.96)
	for i: int in range(_hist_bars.size()):
		var x: float = float(i) / float(maxi(_hist_bars.size() - 1, 1))
		var h_val: float = clampf(exp(-pow((x - center_bin) / 0.22, 2.0)), 0.06, 1.0)
		_hist_bars[i].anchor_top = 1.0 - h_val


func _update_histogram_from_image(img: Image) -> void:
	var bins := PackedFloat32Array()
	bins.resize(32)
	var w: int = img.get_width()
	var h: int = img.get_height()
	var peak: float = 1.0
	for y: int in range(0, h, maxi(1, h / 30)):
		for x: int in range(0, w, maxi(1, w / 48)):
			var c: Color = img.get_pixel(x, y)
			var luma: float = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
			var bi: int = clampi(int(luma * 31.99), 0, 31)
			bins[bi] += 1.0
			peak = maxf(peak, bins[bi])
	for i: int in range(mini(32, _hist_bars.size())):
		_hist_bars[i].anchor_top = 1.0 - clampf(bins[i] / peak, 0.05, 1.0)


func _connect_signals() -> void:
	Signals.equipment_changed.connect(_on_equipment_changed)
	Signals.camera_settings_changed.connect(_on_camera_settings_changed)
	Signals.camera_af_updated.connect(_on_camera_af_updated)
	Signals.camera_shutter_fired.connect(_on_shutter_fired)
	Signals.photo_evaluated.connect(_on_photo_evaluated)


func _disconnect_signals() -> void:
	if Signals.equipment_changed.is_connected(_on_equipment_changed):
		Signals.equipment_changed.disconnect(_on_equipment_changed)
	if Signals.camera_settings_changed.is_connected(_on_camera_settings_changed):
		Signals.camera_settings_changed.disconnect(_on_camera_settings_changed)
	if Signals.camera_af_updated.is_connected(_on_camera_af_updated):
		Signals.camera_af_updated.disconnect(_on_camera_af_updated)
	if Signals.camera_shutter_fired.is_connected(_on_shutter_fired):
		Signals.camera_shutter_fired.disconnect(_on_shutter_fired)
	if Signals.photo_evaluated.is_connected(_on_photo_evaluated):
		Signals.photo_evaluated.disconnect(_on_photo_evaluated)
