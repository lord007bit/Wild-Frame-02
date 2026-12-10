class_name FrontendSettingsPanel
extends VBoxContainer
## Settings sheet shared by the main menu and the pause menu. Every row is generated
## from `GameSettings.OPTIONS` and writes through `GameSettings.set_value`, which
## applies immediately (audio buses, look, FOV, display, quality) and persists to disk.

signal closed

var _rows: Dictionary = {}


func _ready() -> void:
	add_theme_constant_override(&"separation", 4)
	_build()


func _build() -> void:
	add_child(FrontendStyle.eyebrow("Settings"))
	var head: Label = FrontendStyle.label("Camera & field kit", FrontendStyle.FONT_DISPLAY, 34, FrontendStyle.PAPER)
	add_child(head)
	add_child(_spacer(12))
	var groups: Array[Array] = [
		["Sound", ["master_volume", "music_volume", "ambient_volume", "sfx_volume"]],
		["Handling", ["look_sensitivity", "field_of_view", "head_bob", "reduced_motion"]],
		["Display", ["window_mode", "vsync", "quality"]],
	]
	for group: Array in groups:
		add_child(_group_header(str(group[0])))
		for key_v: Variant in group[1] as Array:
			add_child(_build_row(GameSettings.find_option(str(key_v))))
		add_child(_spacer(8))
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override(&"separation", 12)
	var reset_btn: Button = FrontendStyle.action_button("Restore defaults")
	reset_btn.pressed.connect(_on_reset)
	foot.add_child(reset_btn)
	var done_btn: Button = FrontendStyle.action_button("Done", &"primary")
	done_btn.pressed.connect(func() -> void: closed.emit())
	foot.add_child(done_btn)
	add_child(_spacer(8))
	add_child(foot)


func focus_first() -> void:
	for key_v: Variant in _rows.keys():
		var ctrl: Control = (_rows[key_v] as Dictionary)["control"] as Control
		ctrl.grab_focus()
		return


func _group_header(text: String) -> VBoxContainer:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override(&"separation", 4)
	vb.add_child(FrontendStyle.label(text, FrontendStyle.FONT_BODY_ITALIC, 15, FrontendStyle.BRASS))
	vb.add_child(FrontendStyle.hrule())
	return vb


func _build_row(opt: Dictionary) -> HBoxContainer:
	var key: String = str(opt["key"])
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, 36)
	row.add_theme_constant_override(&"separation", 16)
	var name_l: Label = FrontendStyle.label(str(opt["label"]), FrontendStyle.FONT_UI, 14, FrontendStyle.PAPER)
	name_l.custom_minimum_size = Vector2(176, 0)
	name_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(name_l)
	var value_l: Label = FrontendStyle.label("", FrontendStyle.FONT_MONO, 12, FrontendStyle.PAPER_DIM)
	value_l.custom_minimum_size = Vector2(72, 0)
	value_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var ctrl: Control
	match str(opt["type"]):
		"slider":
			ctrl = _make_slider(opt)
		"toggle":
			ctrl = _make_toggle(key)
		_:
			ctrl = _make_choice(opt)
	ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctrl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(ctrl)
	row.add_child(value_l)
	_rows[key] = {"control": ctrl, "value": value_l, "opt": opt}
	_refresh_row(key)
	return row


func _make_slider(opt: Dictionary) -> HSlider:
	var key: String = str(opt["key"])
	var s := HSlider.new()
	s.min_value = float(opt["min"])
	s.max_value = float(opt["max"])
	s.step = float(opt["step"])
	s.focus_mode = Control.FOCUS_ALL
	s.custom_minimum_size = Vector2(160, 20)
	var track: StyleBoxFlat = FrontendStyle.flat_box(Color(FrontendStyle.PAPER, 0.16), Color.TRANSPARENT, 0, 1)
	track.content_margin_top = 1
	track.content_margin_bottom = 1
	s.add_theme_stylebox_override(&"slider", track)
	var fill: StyleBoxFlat = FrontendStyle.flat_box(FrontendStyle.BRASS, Color.TRANSPARENT, 0, 1)
	fill.content_margin_top = 1
	fill.content_margin_bottom = 1
	s.add_theme_stylebox_override(&"grabber_area", fill)
	s.add_theme_stylebox_override(&"grabber_area_highlight", fill)
	s.add_theme_icon_override(&"grabber", _dot_texture(12, FrontendStyle.PAPER))
	s.add_theme_icon_override(&"grabber_highlight", _dot_texture(14, FrontendStyle.BRASS))
	s.add_theme_stylebox_override(&"focus", FrontendStyle.empty_box())
	s.value_changed.connect(func(v: float) -> void:
		GameSettings.set_value(key, v)
		_refresh_row(key)
	)
	s.drag_ended.connect(func(_changed: bool) -> void: FrontendStyle.cue(&"tick"))
	return s


func _make_toggle(key: String) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_ALL
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override(&"font", FrontendStyle.font(FrontendStyle.FONT_UI_MEDIUM))
	b.add_theme_font_size_override(&"font_size", 13)
	for st: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		b.add_theme_stylebox_override(st, FrontendStyle.empty_box())
	b.add_theme_stylebox_override(&"focus", FrontendStyle.flat_box(Color.TRANSPARENT, FrontendStyle.BRASS_DIM, 1, 2))
	b.toggled.connect(func(on: bool) -> void:
		GameSettings.set_value(key, on)
		FrontendStyle.cue(&"tick")
		_refresh_row(key)
	)
	return b


func _make_choice(opt: Dictionary) -> HBoxContainer:
	var key: String = str(opt["key"])
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override(&"separation", 4)
	var choices: Array = opt["choices"] as Array
	for i: int in range(choices.size()):
		var b := Button.new()
		b.text = str(choices[i])
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_ALL
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_font_override(&"font", FrontendStyle.font(FrontendStyle.FONT_UI))
		b.add_theme_font_size_override(&"font_size", 12)
		var off: StyleBoxFlat = FrontendStyle.flat_box(Color.TRANSPARENT, Color(FrontendStyle.PAPER, 0.16), 1, 2)
		var on_sb: StyleBoxFlat = FrontendStyle.flat_box(Color(FrontendStyle.BRASS, 0.16), FrontendStyle.BRASS, 1, 2)
		for sb: StyleBoxFlat in [off, on_sb]:
			sb.content_margin_left = 12
			sb.content_margin_right = 12
			sb.content_margin_top = 4
			sb.content_margin_bottom = 4
		b.add_theme_stylebox_override(&"normal", off)
		b.add_theme_stylebox_override(&"hover", FrontendStyle.flat_box(Color(FrontendStyle.PAPER, 0.06), Color(FrontendStyle.PAPER, 0.3), 1, 2))
		b.add_theme_stylebox_override(&"pressed", on_sb)
		b.add_theme_stylebox_override(&"hover_pressed", on_sb)
		b.add_theme_stylebox_override(&"focus", FrontendStyle.flat_box(Color.TRANSPARENT, FrontendStyle.BRASS_DIM, 1, 2))
		b.add_theme_color_override(&"font_color", FrontendStyle.PAPER_DIM)
		b.add_theme_color_override(&"font_pressed_color", FrontendStyle.PAPER)
		b.add_theme_color_override(&"font_hover_pressed_color", FrontendStyle.PAPER)
		b.pressed.connect(func() -> void:
			GameSettings.set_value(key, i)
			FrontendStyle.cue(&"tick")
			_refresh_row(key)
		)
		hb.add_child(b)
	return hb


func _refresh_row(key: String) -> void:
	var row: Dictionary = _rows.get(key, {}) as Dictionary
	if row.is_empty():
		return
	var v: Variant = GameSettings.get_value(key)
	var opt: Dictionary = row["opt"] as Dictionary
	var value_l: Label = row["value"] as Label
	var ctrl: Control = row["control"] as Control
	match str(opt["type"]):
		"slider":
			(ctrl as HSlider).set_value_no_signal(float(v))
			value_l.text = format_value(key, float(v))
		"toggle":
			(ctrl as Button).set_pressed_no_signal(bool(v))
			(ctrl as Button).text = "On" if bool(v) else "Off"
			(ctrl as Button).add_theme_color_override(&"font_color", FrontendStyle.BRASS if bool(v) else FrontendStyle.PAPER_DIM)
			(ctrl as Button).add_theme_color_override(&"font_pressed_color", FrontendStyle.BRASS)
			(ctrl as Button).add_theme_color_override(&"font_hover_pressed_color", FrontendStyle.BRASS)
			value_l.text = ""
		_:
			var idx: int = int(v)
			for i: int in range(ctrl.get_child_count()):
				(ctrl.get_child(i) as Button).set_pressed_no_signal(i == idx)
			value_l.text = ""


static func format_value(key: String, v: float) -> String:
	if key == "field_of_view":
		return "%d°" % roundi(v)
	if key == "look_sensitivity":
		return "%.2f×" % v
	return "%d%%" % roundi(v * 100.0)


func _on_reset() -> void:
	GameSettings.reset_to_defaults()
	for key_v: Variant in _rows.keys():
		_refresh_row(str(key_v))


func _spacer(h: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func _dot_texture(diameter: int, color: Color) -> ImageTexture:
	var img := Image.create(diameter, diameter, false, Image.FORMAT_RGBA8)
	var r: float = diameter * 0.5
	for y: int in range(diameter):
		for x: int in range(diameter):
			var d: float = Vector2(x + 0.5 - r, y + 0.5 - r).length()
			img.set_pixel(x, y, Color(color, clampf(r - d, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)
