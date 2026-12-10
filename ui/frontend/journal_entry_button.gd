class_name JournalEntryButton
extends Button
## A field-journal menu line in the style of the author's custom main menu (Stage 9):
## a small mono numeral, an uppercase serif title and a quiet sans subtitle. Hover /
## keyboard focus turns the title gold, raises a gold bar at the left edge and nudges
## the line right by 6 px; disabled lines read as pencilled-out. Focusable for pad/keys.

const BAR_W: float = 3.0

var numeral: String = ""
var title: String = ""
var note: String = ""
var title_size: int = 30
## When true the title is set in capitals, as on the custom main menu.
var uppercase: bool = true

var _title_label: Label
var _note_label: Label
var _num_label: Label
var _rule: ColorRect
var _content: HBoxContainer
var _hot: bool = false
var _tween: Tween


static func create(p_numeral: String, p_title: String, p_note: String, p_title_size: int = 30) -> JournalEntryButton:
	var b := JournalEntryButton.new()
	b.numeral = p_numeral
	b.title = p_title
	b.note = p_note
	b.title_size = p_title_size
	return b


func _ready() -> void:
	flat = true
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state: StringName in [&"normal", &"hover", &"pressed", &"focus", &"disabled", &"hover_pressed"]:
		add_theme_stylebox_override(state, FrontendStyle.empty_box())
	custom_minimum_size = Vector2(0, roundf(title_size * 1.3) + (24.0 if note != "" else 8.0))
	_build()
	mouse_entered.connect(_set_hot.bind(true, true))
	mouse_exited.connect(_set_hot.bind(false, false))
	focus_entered.connect(_set_hot.bind(true, true))
	focus_exited.connect(_set_hot.bind(false, false))
	pressed.connect(func() -> void: FrontendStyle.cue(&"page"))
	_refresh_colors()


func _build() -> void:
	_rule = ColorRect.new()
	_rule.color = FrontendStyle.BRASS
	_rule.anchor_bottom = 1.0
	_rule.offset_left = -18.0
	_rule.offset_right = -18.0 + BAR_W
	_rule.offset_top = 4.0
	_rule.offset_bottom = -4.0
	_rule.modulate.a = 0.0
	_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rule)
	_content = HBoxContainer.new()
	_content.add_theme_constant_override(&"separation", 14)
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_content)
	_num_label = FrontendStyle.label(numeral, FrontendStyle.FONT_MONO, 13, FrontendStyle.PAPER_FAINT)
	_num_label.custom_minimum_size = Vector2(28, 0)
	_num_label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var num_box := MarginContainer.new()
	num_box.add_theme_constant_override(&"margin_top", int(title_size * 0.42))
	num_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	num_box.add_child(_num_label)
	_content.add_child(num_box)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 0)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(col)
	_title_label = FrontendStyle.label(title.to_upper() if uppercase else title, FrontendStyle.FONT_DISPLAY, title_size, FrontendStyle.PAPER)
	col.add_child(_title_label)
	_note_label = FrontendStyle.label(note, FrontendStyle.FONT_UI, 14, FrontendStyle.PAPER_DIM)
	_note_label.visible = note != ""
	col.add_child(_note_label)


func set_note(text: String) -> void:
	note = text
	if _note_label != null:
		_note_label.text = text
		_note_label.visible = text != ""


func _set_hot(on: bool, play_tick: bool) -> void:
	if disabled:
		on = false
	if on == _hot:
		return
	_hot = on
	if on and play_tick:
		FrontendStyle.cue(&"tick")
	if _tween != null and _tween.is_valid():
		_tween.kill()
	var dur: float = 0.22 * FrontendStyle.motion_scale() + 0.001
	_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_rule, "modulate:a", 1.0 if on else 0.0, dur)
	_tween.tween_property(_content, "position:x", 6.0 if on else 0.0, dur)
	_refresh_colors()


func _refresh_colors() -> void:
	if _title_label == null:
		return
	var title_col: Color = FrontendStyle.PAPER
	if disabled:
		title_col = FrontendStyle.PAPER_FAINT
	elif _hot:
		title_col = FrontendStyle.BRASS
	_title_label.add_theme_color_override(&"font_color", title_col)
	_num_label.add_theme_color_override(&"font_color", FrontendStyle.BRASS_DIM if _hot else FrontendStyle.PAPER_FAINT)
	_note_label.add_theme_color_override(&"font_color", FrontendStyle.PAPER if _hot else (FrontendStyle.PAPER_FAINT if disabled else FrontendStyle.PAPER_DIM))


func set_disabled_state(is_disabled: bool) -> void:
	disabled = is_disabled
	focus_mode = Control.FOCUS_NONE if is_disabled else Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_ARROW if is_disabled else Control.CURSOR_POINTING_HAND
	_refresh_colors()
