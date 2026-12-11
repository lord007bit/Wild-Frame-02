class_name PhotoGalleryPanel
extends Control
## Quiet-chrome Lightbox Gallery & Photo Review Inspector (`[G]`, `res://ui/gallery/`,
## PLAN.md §5.3, §5.4, §9, §23). Displays captured thumbnails, full-resolution image,
## EXIF optical metadata, `badge_*.svg` tier medal, `0–100` score breakdown bars,
## specific teaching tips, and favorite/delete actions. Zero coupling to `photography/`.

const COLOR_BACKDROP: Color = Color(0.043, 0.051, 0.047, 0.92)
const COLOR_TEXT_PRIMARY: Color = Color(0.902, 0.918, 0.906, 1.0)
const COLOR_TEXT_SECONDARY: Color = Color(0.616, 0.655, 0.627, 1.0)
const COLOR_TEXT_MUTED: Color = Color(0.420, 0.455, 0.431, 1.0)
const COLOR_ACCENT_AMBER: Color = Color(0.839, 0.604, 0.263, 1.0)

var photos: Array[PhotoRecord] = []
var selected_index: int = -1
var favorite_toggle_callback: Callable = Callable()
var delete_photo_callback: Callable = Callable()
var pin_to_guide_callback: Callable = Callable()

var _thumb_list_vbox: VBoxContainer
var _preview_rect: TextureRect
var _empty_label: Label
var _badge_icon: TextureRect
var _score_header_label: Label
var _exif_detail_label: Label
var _breakdown_label: Label
var _tips_label: Label
var _fav_button: Button
var _pin_button: Button
var _del_button: Button


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if theme == null:
		theme = load("res://ui/theme/wf_theme.tres") as Theme
	_build_gallery_layout()
	_connect_signals()


func _exit_tree() -> void:
	_disconnect_signals()
	favorite_toggle_callback = Callable()
	delete_photo_callback = Callable()
	pin_to_guide_callback = Callable()


func load_initial_records(initial_records: Array[PhotoRecord]) -> void:
	photos = initial_records.duplicate()
	selected_index = 0 if not photos.is_empty() else -1
	_rebuild_thumbnail_list()
	_refresh_inspector()


func select_photo_at(index: int) -> void:
	if index < 0 or index >= photos.size():
		selected_index = -1
	else:
		selected_index = index
	_refresh_inspector()


func _build_gallery_layout() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = COLOR_BACKDROP
	add_child(bg)

	var outer := MarginContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer.add_theme_constant_override("margin_left", 48)
	outer.add_theme_constant_override("margin_right", 48)
	outer.add_theme_constant_override("margin_top", 40)
	outer.add_theme_constant_override("margin_bottom", 40)
	add_child(outer)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 16)
	outer.add_child(root_vbox)

	# Header row
	var hdr := HBoxContainer.new()
	root_vbox.add_child(hdr)
	var title := Label.new()
	title.text = "Field gallery & optical review"
	title.add_theme_color_override("font_color", COLOR_TEXT_PRIMARY)
	title.add_theme_font_size_override("font_size", 18)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)

	var hint := Label.new()
	hint.text = "Press [G] to return to viewfinder"
	hint.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
	hint.add_theme_font_size_override("font_size", 12)
	hdr.add_child(hint)

	# Split body: Left filmstrip | Center lightbox | Right evaluation breakdown
	var body_hbox := HBoxContainer.new()
	body_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hbox.add_theme_constant_override("separation", 20)
	root_vbox.add_child(body_hbox)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(220.0, 0.0)
	body_hbox.add_child(scroll)

	_thumb_list_vbox = VBoxContainer.new()
	_thumb_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_thumb_list_vbox.add_theme_constant_override("separation", 8)
	scroll.add_child(_thumb_list_vbox)

	var center_panel := PanelContainer.new()
	center_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hbox.add_child(center_panel)

	_preview_rect = TextureRect.new()
	_preview_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview_rect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview_rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_panel.add_child(_preview_rect)

	_empty_label = Label.new()
	_empty_label.text = "No photographs captured yet — raise camera [RMB] and press shutter [LMB]."
	_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty_label.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
	center_panel.add_child(_empty_label)

	_build_right_inspector(body_hbox)


func _build_right_inspector(parent_hbox: HBoxContainer) -> void:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(360.0, 0.0)
	parent_hbox.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)

	var score_row := HBoxContainer.new()
	score_row.add_theme_constant_override("separation", 10)
	vbox.add_child(score_row)

	_badge_icon = TextureRect.new()
	_badge_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_badge_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_badge_icon.custom_minimum_size = Vector2(40.0, 40.0)
	score_row.add_child(_badge_icon)

	_score_header_label = Label.new()
	_score_header_label.text = "—"
	_score_header_label.add_theme_color_override("font_color", COLOR_TEXT_PRIMARY)
	_score_header_label.add_theme_font_size_override("font_size", 16)
	score_row.add_child(_score_header_label)

	_exif_detail_label = Label.new()
	_exif_detail_label.theme_type_variation = &"MonoLabel"
	_exif_detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_exif_detail_label.add_theme_color_override("font_color", COLOR_TEXT_SECONDARY)
	_exif_detail_label.add_theme_font_size_override("font_size", 12)
	vbox.add_child(_exif_detail_label)

	_breakdown_label = Label.new()
	_breakdown_label.theme_type_variation = &"MonoLabel"
	_breakdown_label.add_theme_color_override("font_color", COLOR_TEXT_PRIMARY)
	_breakdown_label.add_theme_font_size_override("font_size", 12)
	vbox.add_child(_breakdown_label)

	var tips_hdr := Label.new()
	tips_hdr.text = "Field instructor notes"
	tips_hdr.add_theme_color_override("font_color", COLOR_ACCENT_AMBER)
	tips_hdr.add_theme_font_size_override("font_size", 12)
	vbox.add_child(tips_hdr)

	_tips_label = Label.new()
	_tips_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tips_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tips_label.add_theme_color_override("font_color", COLOR_TEXT_SECONDARY)
	_tips_label.add_theme_font_size_override("font_size", 12)
	vbox.add_child(_tips_label)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	vbox.add_child(btn_row)

	_fav_button = Button.new()
	_fav_button.text = "Mark favorite"
	_fav_button.pressed.connect(_on_favorite_pressed)
	btn_row.add_child(_fav_button)

	_pin_button = Button.new()
	_pin_button.text = "Pin to guide"
	_pin_button.pressed.connect(_on_pin_pressed)
	btn_row.add_child(_pin_button)

	_del_button = Button.new()
	_del_button.text = "Discard frame"
	_del_button.pressed.connect(_on_delete_pressed)
	btn_row.add_child(_del_button)


func _rebuild_thumbnail_list() -> void:
	if _thumb_list_vbox == null:
		return
	for ch: Node in _thumb_list_vbox.get_children():
		ch.queue_free()

	for i: int in range(photos.size()):
		var rec: PhotoRecord = photos[i]
		var btn := Button.new()
		var subj_txt: String = rec.subject.common_name if (rec.subject != null and rec.subject.has_subject) else "Landscape"
		var fav_mark: String = "[Fav] " if rec.is_favorite else ""
		btn.text = "%s%s · %d pts" % [fav_mark, subj_txt, int(roundf(rec.total_score))]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var idx_capture: int = i
		btn.pressed.connect(func() -> void: select_photo_at(idx_capture))
		_thumb_list_vbox.add_child(btn)


func _refresh_inspector() -> void:
	var has_sel: bool = selected_index >= 0 and selected_index < photos.size()
	if _empty_label != null:
		_empty_label.visible = not has_sel
	if _preview_rect != null:
		_preview_rect.visible = has_sel
	if _fav_button != null:
		_fav_button.disabled = not has_sel
	if _pin_button != null:
		var can_pin: bool = has_sel and photos[selected_index].subject != null and photos[selected_index].subject.has_subject
		_pin_button.disabled = not can_pin
	if _del_button != null:
		_del_button.disabled = not has_sel

	if not has_sel:
		if _score_header_label != null:
			_score_header_label.text = "No frame selected"
		if _exif_detail_label != null:
			_exif_detail_label.text = ""
		if _breakdown_label != null:
			_breakdown_label.text = ""
		if _tips_label != null:
			_tips_label.text = ""
		if _badge_icon != null:
			_badge_icon.visible = false
		return

	var rec: PhotoRecord = photos[selected_index]
	# Full-resolution JPEGs are read from disk for the selected photo only (#15); older
	# PNG photos and fresh in-memory proxies fall back as before.
	var img_to_show: Image = null
	if rec.image_path.ends_with(".jpg") and FileAccess.file_exists(rec.image_path):
		img_to_show = Image.load_from_file(rec.image_path)
	if img_to_show == null:
		img_to_show = rec.captured_image if rec.captured_image != null else rec.thumbnail_image
	if img_to_show == null and rec.image_path != "" and FileAccess.file_exists(rec.image_path):
		img_to_show = Image.load_from_file(rec.image_path)
		rec.captured_image = img_to_show
	if img_to_show != null and _preview_rect != null:
		_preview_rect.texture = ImageTexture.create_from_image(img_to_show)

	_badge_icon.texture = _badge_tex(rec.badge_tier)
	_badge_icon.visible = (_badge_icon.texture != null)
	var subj_name: String = rec.subject.common_name if (rec.subject != null and rec.subject.has_subject) else "Reserve Landscape"
	_score_header_label.text = "%s · %.1f / 100 (%d★)" % [subj_name, rec.total_score, rec.star_rating]

	_exif_detail_label.text = "%s · %s\n%d mm · f/%.1f · %s · ISO %d · %d K · %+.1f EV\nFocus %.1f m (%s) · Subject %.1f m" % [
		rec.body_name,
		rec.lens_name,
		int(roundf(rec.focal_mm)),
		rec.aperture_f,
		rec.shutter_label,
		rec.iso,
		rec.wb_kelvin,
		rec.ev_comp,
		rec.focus_dist_m,
		String(rec.af_mode).to_upper(),
		rec.subject.distance_m if rec.subject != null else 0.0,
	]
	_breakdown_label.text = (
		"Sharpness    %4.1f / 25\n" % rec.sharpness_score
		+ "Focus / DoF  %4.1f / 20\n" % rec.focus_score
		+ "Exposure     %4.1f / 15\n" % rec.exposure_score
		+ "Composition  %4.1f / 20\n" % rec.composition_score
		+ "Subject      %4.1f / 20\n" % rec.subject_score
		+ ("Disturbance -%4.1f" % rec.disturbance_penalty if rec.disturbance_penalty > 0.0 else "Disturbance   0.0")
	)
	_tips_label.text = "• " + "\n• ".join(rec.tips) if rec.tips.size() > 0 else "• Clean capture."
	_fav_button.text = "Unfavorite" if rec.is_favorite else "Mark favorite"


func _badge_tex(tier: StringName) -> Texture2D:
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


func _on_favorite_pressed() -> void:
	if selected_index < 0 or selected_index >= photos.size():
		return
	var rec: PhotoRecord = photos[selected_index]
	if favorite_toggle_callback.is_valid():
		rec.is_favorite = bool(favorite_toggle_callback.call(rec.photo_id))
	else:
		rec.is_favorite = not rec.is_favorite
	_rebuild_thumbnail_list()
	_refresh_inspector()


func _on_pin_pressed() -> void:
	if selected_index < 0 or selected_index >= photos.size():
		return
	var rec: PhotoRecord = photos[selected_index]
	if rec.subject == null or not rec.subject.has_subject:
		return
	if pin_to_guide_callback.is_valid():
		pin_to_guide_callback.call(rec.subject.species_id, rec)
		Signals.hud_toast_requested.emit("Pinned plate to %s Field Guide" % rec.subject.common_name)


func _on_delete_pressed() -> void:
	if selected_index < 0 or selected_index >= photos.size():
		return
	var rec: PhotoRecord = photos[selected_index]
	if delete_photo_callback.is_valid():
		delete_photo_callback.call(rec.photo_id)
	photos.remove_at(selected_index)
	selected_index = mini(selected_index, photos.size() - 1)
	_rebuild_thumbnail_list()
	_refresh_inspector()


func _on_photo_evaluated(photo_res: Resource) -> void:
	var rec: PhotoRecord = photo_res as PhotoRecord
	if rec == null:
		return
	photos.push_front(rec)
	selected_index = 0
	_rebuild_thumbnail_list()
	if visible:
		_refresh_inspector()


func _on_gallery_toggled(is_open: bool) -> void:
	visible = is_open
	if visible:
		_refresh_inspector()


func _connect_signals() -> void:
	Signals.photo_evaluated.connect(_on_photo_evaluated)
	Signals.gallery_toggled.connect(_on_gallery_toggled)


func _disconnect_signals() -> void:
	if Signals.photo_evaluated.is_connected(_on_photo_evaluated):
		Signals.photo_evaluated.disconnect(_on_photo_evaluated)
	if Signals.gallery_toggled.is_connected(_on_gallery_toggled):
		Signals.gallery_toggled.disconnect(_on_gallery_toggled)
