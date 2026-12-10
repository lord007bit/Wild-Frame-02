class_name FrontendSettingsRow
extends Control
## One line of the Settings journal page: Lora label on the left, value on the right in
## gold mono ("‹ Fullscreen ›", "‹ On ›" or a slider with its reading), and a hairline
## rule beneath. The whole row takes focus; ← / → step the value, Enter / click toggles,
## and the arrows and the slider also work with the mouse. Writes through
## `GameSettings.set_value`, which applies and persists immediately.

signal value_changed(key: String)
signal focused(key: String)

const ROW_H: float = 58.0
const VALUE_W: float = 300.0

var opt: Dictionary = {}
var key: String = ""

var _label: Label
var _value: Label
var _slider: HSlider
var _left_btn: Button
var _right_btn: Button
var _rule: ColorRect
var _bar: ColorRect
var _hot: bool = false


static func create(p_opt: Dictionary) -> FrontendSettingsRow:
	var r := FrontendSettingsRow.new()
	r.opt = p_opt
	r.key = str(p_opt["key"])
	return r


func _ready() -> void:
	custom_minimum_size = Vector2(0, ROW_H)
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	focus_entered.connect(_set_hot.bind(true))
	focus_exited.connect(_set_hot.bind(false))
	mouse_entered.connect(func() -> void:
		if not has_focus():
			grab_focus()
	)
	refresh()


func _build() -> void:
	_bar = ColorRect.new()
	_bar.color = FrontendStyle.BRASS
	_bar.anchor_bottom = 1.0
	_bar.offset_left = -14.0
	_bar.offset_right = -12.0
	_bar.offset_top = 14.0
	_bar.offset_bottom = -14.0
	_bar.visible = false
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bar)
	_label = FrontendStyle.label(str(opt["label"]), FrontendStyle.FONT_BODY, 20, FrontendStyle.PAPER)
	_label.anchor_bottom = 1.0
	_label.anchor_right = 1.0
	_label.offset_right = -VALUE_W - 24.0
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_label)
	var right := HBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_END
	right.add_theme_constant_override(&"separation", 10)
	right.anchor_left = 1.0
	right.anchor_right = 1.0
	right.anchor_bottom = 1.0
	right.offset_left = -VALUE_W
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(right)
	if str(opt["type"]) == "slider":
		_slider = HSlider.new()
		_slider.min_value = float(opt["min"])
		_slider.max_value = float(opt["max"])
		_slider.step = float(opt["step"])
		_slider.focus_mode = Control.FOCUS_NONE
		_slider.custom_minimum_size = Vector2(176, 20)
		_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_style_slider(_slider)
		_slider.value_changed.connect(func(v: float) -> void: _commit(v))
		_slider.drag_ended.connect(func(_c: bool) -> void: FrontendStyle.cue(&"tick"))
		right.add_child(_slider)
		_value = FrontendStyle.label("", FrontendStyle.FONT_MONO, 16, FrontendStyle.BRASS)
		_value.custom_minimum_size = Vector2(72, 0)
		_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		right.add_child(_value)
	else:
		_left_btn = _arrow("‹", -1)
		right.add_child(_left_btn)
		_value = FrontendStyle.label("", FrontendStyle.FONT_MONO, 16, FrontendStyle.BRASS)
		_value.custom_minimum_size = Vector2(150, 0)
		_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		right.add_child(_value)
		_right_btn = _arrow("›", 1)
		right.add_child(_right_btn)
	_rule = FrontendStyle.hrule()
	_rule.anchor_top = 1.0
	_rule.anchor_bottom = 1.0
	_rule.anchor_right = 1.0
	_rule.offset_top = -1.0
	add_child(_rule)


func _arrow(glyph: String, dir: int) -> Button:
	var b := Button.new()
	b.text = glyph
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override(&"font", FrontendStyle.font(FrontendStyle.FONT_MONO))
	b.add_theme_font_size_override(&"font_size", 20)
	b.add_theme_color_override(&"font_color", FrontendStyle.BRASS_DIM)
	b.add_theme_color_override(&"font_hover_color", FrontendStyle.BRASS)
	b.add_theme_color_override(&"font_pressed_color", FrontendStyle.PAPER)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(step.bind(dir))
	return b


func _style_slider(s: HSlider) -> void:
	var track: StyleBoxFlat = FrontendStyle.flat_box(Color(FrontendStyle.PAPER, 0.16), Color.TRANSPARENT, 0, 1)
	track.content_margin_top = 1
	track.content_margin_bottom = 1
	s.add_theme_stylebox_override(&"slider", track)
	var fill: StyleBoxFlat = FrontendStyle.flat_box(FrontendStyle.BRASS, Color.TRANSPARENT, 0, 1)
	fill.content_margin_top = 1
	fill.content_margin_bottom = 1
	s.add_theme_stylebox_override(&"grabber_area", fill)
	s.add_theme_stylebox_override(&"grabber_area_highlight", fill)
	s.add_theme_icon_override(&"grabber", dot_texture(12, FrontendStyle.PAPER))
	s.add_theme_icon_override(&"grabber_highlight", dot_texture(14, FrontendStyle.BRASS))
	s.add_theme_stylebox_override(&"focus", FrontendStyle.empty_box())


## Steps the value one notch (`dir` = -1 / +1). Choices and toggles wrap around.
func step(dir: int) -> void:
	var v: Variant = GameSettings.get_value(key)
	match str(opt["type"]):
		"slider":
			_commit(float(v) + float(opt["step"]) * dir)
		"toggle":
			_commit(not bool(v))
		_:
			var n: int = (opt["choices"] as Array).size()
			_commit(posmod(int(v) + dir, n))
	FrontendStyle.cue(&"tick")


func _commit(v: Variant) -> void:
	GameSettings.set_value(key, v)
	refresh()
	value_changed.emit(key)


func refresh() -> void:
	if _value == null:
		return
	var v: Variant = GameSettings.get_value(key)
	match str(opt["type"]):
		"slider":
			_slider.set_value_no_signal(float(v))
			_value.text = FrontendSettingsPanel.format_value(key, float(v))
		"toggle":
			_value.text = "On" if bool(v) else "Off"
		_:
			_value.text = str((opt["choices"] as Array)[clampi(int(v), 0, (opt["choices"] as Array).size() - 1)])


func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_left", true):
		step(-1)
		accept_event()
	elif event.is_action_pressed(&"ui_right", true):
		step(1)
		accept_event()
	elif event.is_action_pressed(&"ui_accept") and str(opt["type"]) != "slider":
		step(1)
		accept_event()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and str(opt["type"]) == "toggle":
		step(1)
		accept_event()


func _set_hot(on: bool) -> void:
	_hot = on
	_bar.visible = on
	_label.add_theme_color_override(&"font_color", FrontendStyle.BRASS if on else FrontendStyle.PAPER)
	_rule.color = FrontendStyle.BRASS_DIM if on else FrontendStyle.RULE
	if on:
		FrontendStyle.cue(&"tick")
		focused.emit(key)


static func dot_texture(diameter: int, color: Color) -> ImageTexture:
	var img := Image.create(diameter, diameter, false, Image.FORMAT_RGBA8)
	var r: float = diameter * 0.5
	for y: int in range(diameter):
		for x: int in range(diameter):
			var d: float = Vector2(x + 0.5 - r, y + 0.5 - r).length()
			img.set_pixel(x, y, Color(color, clampf(r - d, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)
