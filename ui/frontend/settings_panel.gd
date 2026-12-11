class_name FrontendSettingsPanel
extends Control
## Settings: a full-screen field-journal page (Stage 9, option B), shared by the main
## menu and the pause menu. Dark fern paper, a "Field kit preferences" heading, the five
## categories down the left (the open one in gold with a gold bar), a vertical rule, and
## the open category's rows on the right. Every row is generated from
## `GameSettings.OPTIONS` and applies + persists immediately. A note under the rows
## explains the focused option. Keys: ↑ ↓ select, ← → adjust, Q / E switch category,
## Esc closes. Emits `closed`.

signal closed

## One-line field notes for the focused option (what it actually changes).
const HINTS: Dictionary = {
	"master_volume": "Overall loudness of the reserve, the menus and the score.",
	"music_volume": "The cabin theme on the menus and the dawn and rare-sighting cues in the field.",
	"ambient_volume": "Wind, water, rain, birdsong beds and the camp hearth.",
	"wildlife_volume": "Calls, alarms, footsteps and wingbeats of the animals around you.",
	"sfx_volume": "Footsteps, camera handling, shutter, field kit and interface sounds.",
	"mute_in_background": "Silences the game while another window has focus.",
	"window_mode": "Borderless covers the screen without changing its mode; Fullscreen takes it exclusively.",
	"resolution_scale": "Renders the 3D world at a lower resolution for speed. Text and the HUD stay sharp.",
	"vsync": "Locks frames to the display refresh to stop tearing.",
	"frame_limit": "Caps the frame rate to save power and heat.",
	"brightness": "Scales the exposure of the day-night light.",
	"renderer": "Safe uses OpenGL for older and integrated graphics chips. Takes effect the next time the game starts.",
	"quality": "Shadow distance, ambient occlusion, indirect light, bloom and MSAA together.",
	"anti_aliasing": "Smooths edges on top of the quality preset. TAA is softest and steadiest on foliage.",
	"ambient_occlusion": "Contact shadows under trees, rocks and animals (Medium quality and up).",
	"bloom": "Soft glow around the sun and bright highlights.",
	"volumetric_fog": "Light shafts through dawn mist and rain.",
	"color_grading": "The calibrated film looks for dawn, golden hour, mist and twilight.",
	"look_sensitivity": "How far the view turns for each movement of the mouse.",
	"viewfinder_sensitivity": "Look speed while the camera or binoculars are raised, for fine framing.",
	"invert_y": "Moving the mouse forward looks down.",
	"field_of_view": "Your natural view on foot. Lenses set their own angle of view.",
	"head_bob": "The gentle rise and fall of walking.",
	"stamina": "Sprinting tires you and breath holds run out. Turn off for an unhurried walk.",
	"reduced_motion": "Removes head bob, landing dips, lens sway and menu animation.",
	"handheld_sway": "How much the long lens drifts with your breathing. A tripod always holds it still.",
	"shutter_flash": "The brief blackout of the mirror when the shutter fires.",
	"film_grain": "The photographic grain over the menus and loading screens.",
}

var _rows: Dictionary = {}
var _cat_buttons: Dictionary = {}
var _cat_boxes: Dictionary = {}
var _current_cat: String = ""
var _cat_title: Label
var _hint: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	var bg := ColorRect.new()
	bg.color = FrontendStyle.FOREST
	add_child(FrontendStyle.full_rect(bg))
	add_child(FrontendStyle.plate(FrontendStyle.art("loading_paper.jpg")))
	add_child(FrontendStyle.grain_overlay(0.4, 0.035))
	_build_header()
	_build_categories()
	_build_rows()
	_build_footer()
	show_category(str(GameSettings.CATEGORIES[0][0]))


func _build_header() -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 20)
	head.anchor_left = 0.08
	head.anchor_top = 0.08
	head.anchor_right = 0.9
	head.anchor_bottom = 0.08
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(head)
	head.add_child(FrontendStyle.logo(64.0))
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(FrontendStyle.label("SETTINGS", FrontendStyle.FONT_UI_MEDIUM, 14, FrontendStyle.BRASS, 3))
	col.add_child(FrontendStyle.label("Field kit preferences", FrontendStyle.FONT_DISPLAY, 46, FrontendStyle.PAPER))
	head.add_child(col)


func _build_categories() -> void:
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 6)
	col.anchor_left = 0.08
	col.anchor_top = 0.27
	col.anchor_right = 0.27
	col.anchor_bottom = 0.85
	add_child(col)
	for cat: Array in GameSettings.CATEGORIES:
		var id: String = str(cat[0])
		var b := Button.new()
		b.text = str(cat[1])
		b.flat = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.custom_minimum_size = Vector2(0, 52)
		b.add_theme_font_override(&"font", FrontendStyle.font(FrontendStyle.FONT_DISPLAY))
		b.add_theme_font_size_override(&"font_size", 26)
		b.add_theme_color_override(&"font_hover_color", FrontendStyle.BRASS)
		for st: StringName in [&"normal", &"hover", &"pressed", &"focus", &"hover_pressed"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color.TRANSPARENT
			sb.content_margin_left = 20
			b.add_theme_stylebox_override(st, sb)
		b.pressed.connect(func() -> void:
			FrontendStyle.cue(&"tab")
			show_category(id)
			focus_first()
		)
		col.add_child(b)
		_cat_buttons[id] = b
	var rule := ColorRect.new()
	rule.color = FrontendStyle.RULE
	rule.anchor_left = 0.285
	rule.anchor_right = 0.285
	rule.anchor_top = 0.27
	rule.anchor_bottom = 0.84
	rule.offset_right = 1.0
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rule)


func _build_rows() -> void:
	var area := VBoxContainer.new()
	area.add_theme_constant_override(&"separation", 10)
	area.anchor_left = 0.32
	area.anchor_right = 0.9
	area.anchor_top = 0.27
	area.anchor_bottom = 0.84
	add_child(area)
	_cat_title = FrontendStyle.label("", FrontendStyle.FONT_UI_MEDIUM, 13, FrontendStyle.PAPER_DIM, 3)
	area.add_child(_cat_title)
	var stack := Control.new()
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.add_child(stack)
	for cat: Array in GameSettings.CATEGORIES:
		var id: String = str(cat[0])
		var box := VBoxContainer.new()
		box.add_theme_constant_override(&"separation", 0)
		box.visible = false
		stack.add_child(FrontendStyle.full_rect(box))
		_cat_boxes[id] = box
		for opt: Dictionary in GameSettings.options_in(id):
			var row: FrontendSettingsRow = FrontendSettingsRow.create(opt)
			row.focused.connect(_on_row_focused)
			box.add_child(row)
			_rows[str(opt["key"])] = row
	_hint = FrontendStyle.label("", FrontendStyle.FONT_BODY_ITALIC, 16, FrontendStyle.PAPER_DIM)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size = Vector2(0, 48)
	area.add_child(_hint)


func _build_footer() -> void:
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override(&"separation", 24)
	foot.anchor_left = 0.08
	foot.anchor_right = 0.9
	foot.anchor_top = 1.0
	foot.anchor_bottom = 1.0
	foot.offset_top = -84
	foot.offset_bottom = -44
	add_child(foot)
	for pair: Array in [["↑ ↓", "Select"], ["← →", "Adjust"], ["Q  E", "Category"], ["Esc", "Back"]]:
		var kh: HBoxContainer = FrontendStyle.key_hint(str(pair[0]), str(pair[1]))
		kh.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		foot.add_child(kh)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_child(spacer)
	var reset_btn: Button = FrontendStyle.action_button("Restore defaults")
	reset_btn.focus_mode = Control.FOCUS_NONE
	reset_btn.pressed.connect(_on_reset)
	foot.add_child(reset_btn)
	var done_btn: Button = FrontendStyle.action_button("Done", &"primary")
	done_btn.focus_mode = Control.FOCUS_NONE
	done_btn.pressed.connect(close)
	foot.add_child(done_btn)


func show_category(id: String) -> void:
	_current_cat = id
	for cat: Array in GameSettings.CATEGORIES:
		var cid: String = str(cat[0])
		var on: bool = cid == id
		(_cat_boxes[cid] as Control).visible = on
		var b: Button = _cat_buttons[cid] as Button
		b.add_theme_color_override(&"font_color", FrontendStyle.BRASS if on else FrontendStyle.PAPER_DIM)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color.TRANSPARENT
		sb.content_margin_left = 20
		sb.border_width_left = 3 if on else 0
		sb.border_color = FrontendStyle.BRASS
		b.add_theme_stylebox_override(&"normal", sb)
		if on:
			_cat_title.text = str(cat[1]).to_upper()
	_hint.text = ""


func current_category() -> String:
	return _current_cat


func focus_first() -> void:
	var box: Control = _cat_boxes.get(_current_cat) as Control
	if box != null and box.get_child_count() > 0:
		(box.get_child(0) as Control).grab_focus()


func _on_row_focused(key: String) -> void:
	_hint.text = str(HINTS.get(key, ""))


func _cycle_category(dir: int) -> void:
	var ids: Array[String] = []
	for cat: Array in GameSettings.CATEGORIES:
		ids.append(str(cat[0]))
	var i: int = maxi(ids.find(_current_cat), 0)
	show_category(ids[posmod(i + dir, ids.size())])
	FrontendStyle.cue(&"tab")
	focus_first()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
	elif event is InputEventKey and event.is_pressed() and not event.is_echo():
		var k: Key = (event as InputEventKey).keycode
		if k == KEY_Q or k == KEY_E:
			get_viewport().set_input_as_handled()
			_cycle_category(-1 if k == KEY_Q else 1)


func close() -> void:
	GameSettings.flush_pending_save()
	FrontendStyle.cue(&"page")
	closed.emit()


func _on_reset() -> void:
	GameSettings.reset_to_defaults()
	for row_v: Variant in _rows.values():
		(row_v as FrontendSettingsRow).refresh()
	FrontendStyle.cue(&"tab")


static func format_value(key: String, v: float) -> String:
	match key:
		"field_of_view":
			return "%d°" % roundi(v)
		"look_sensitivity", "viewfinder_sensitivity":
			return "%.2f×" % v
	return "%d%%" % roundi(v * 100.0)
