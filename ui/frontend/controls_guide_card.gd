class_name ControlsGuideCard
extends Control
## Controls guide (Stage 9, option A "field card"), opened from the main menu and the
## pause menu. A dark field card over a veil: shield mark, "FIELD CONTROLS" eyebrow and
## a "Controls guide" heading, five tabs (On foot / Camera / Field kit / Driving /
## System), gold KEY / ACTION column heads and rows of mono keycaps with Lora action
## labels. Every binding mirrors the real input map and the hard-wired keys in
## `photography/camera_system.gd` and the bootstraps. ← → or Q / E switch tabs; Esc
## closes. Emits `closed`.

signal closed

## Tab id, title, rows of [keys, action, note]. Keys joined with " " render as caps.
const TABS: Array[Array] = [
	["on_foot", "On foot", [
		[["W", "A", "S", "D"], "Walk", ""],
		[["Shift"], "Sprint", "Tires you when stamina is on"],
		[["C"], "Crouch", "Quieter and lower"],
		[["Alt"], "Careful step", "Slow, near-silent footfalls"],
		[["Space"], "Jump", ""],
		[["Q"], "Lean left", ""],
		[["Z"], "Lean right", ""],
		[["E"], "Interact", "Doors, seats, telescopes, clues, pickups"],
	]],
	["camera", "Camera", [
		[["RMB"], "Raise camera", "Hold to look through the viewfinder"],
		[["LMB"], "Shutter", ""],
		[["Wheel"], "Zoom", ""],
		[["Shift", "Wheel"], "Manual focus", "Wheel alone in MF mode"],
		[["F"], "Autofocus", ""],
		[["X"], "AF mode", "AF-S · AF-C · MF"],
		[["Ctrl"], "Hold breath", "Steadies a long lens"],
		[["L"], "Switch lens", ""],
		[["V"], "Burst mode", ""],
		[["H"], "Histogram", ""],
		[["[", "]"], "Shutter speed", ""],
		[[";", "'"], "Aperture", ""],
		[[",", "."], "ISO", ""],
		[["-", "="], "Exposure compensation", ""],
		[["N"], "White balance", "While the camera is raised"],
	]],
	["field_kit", "Field kit", [
		[["B"], "Binoculars", "Identify species at range"],
		[["T"], "Tripod", "Plant and mount the camera; T again packs it"],
		[["P"], "Pop-up blind", "Pitches ahead of you; P nearby packs it"],
		[["R"], "Flashlight", ""],
		[["K"], "Wildlife call", "Hand whistle when no call is equipped"],
		[["M"], "Reserve map", ""],
		[["G"], "Photo gallery", ""],
		[["J"], "Field guide", ""],
	]],
	["driving", "Driving", [
		[["E"], "Take the wheel", "At the cruiser's driver door"],
		[["W", "S"], "Throttle and reverse", ""],
		[["A", "D"], "Steer", ""],
		[["Space"], "Handbrake", ""],
		[["C"], "Camera view", "Cabin · Chase · Trackside"],
		[["E"], "Leave the driver's seat", ""],
		[["E"], "Route board", "Fast travel to a discovered landmark"],
		[["E"], "Climb the spotting deck", "Wildlife treats it as a hide"],
	]],
	["system", "System", [
		[["Esc"], "Pause menu", ""],
		[["F5"], "Quicksave", ""],
		[["F9"], "Quickload", ""],
		[["F6"], "Rest three hours", ""],
		[["F7"], "Change the weather", ""],
	]],
]

const CARD_SIZE := Vector2(1180.0, 800.0)
const ROWS_PER_COLUMN: int = 8

var _tab_buttons: Array[Button] = []
var _pages: Array[Control] = []
var _current: int = 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	var veil := ColorRect.new()
	veil.color = Color(FrontendStyle.INK, 0.78)
	add_child(FrontendStyle.full_rect(veil))
	var card := PanelContainer.new()
	var sb: StyleBoxFlat = FrontendStyle.flat_box(Color(0.094, 0.129, 0.125, 0.98), FrontendStyle.RULE, 1, 4)
	sb.set_content_margin_all(48)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 32
	card.add_theme_stylebox_override(&"panel", sb)
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	card.offset_left = -CARD_SIZE.x * 0.5
	card.offset_right = CARD_SIZE.x * 0.5
	card.offset_top = -CARD_SIZE.y * 0.5
	card.offset_bottom = CARD_SIZE.y * 0.5
	add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override(&"separation", 18)
	card.add_child(vb)
	vb.add_child(_build_header())
	vb.add_child(_build_tabs())
	var stack := Control.new()
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(stack)
	for t: Array in TABS:
		var page: Control = _build_page(t[2] as Array)
		page.visible = false
		stack.add_child(FrontendStyle.full_rect(page))
		_pages.append(page)
	vb.add_child(_build_footer())
	show_tab(0)


func _build_header() -> HBoxContainer:
	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 18)
	head.add_child(FrontendStyle.logo(56.0))
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 0)
	col.add_child(FrontendStyle.label("FIELD CONTROLS", FrontendStyle.FONT_UI_MEDIUM, 13, FrontendStyle.BRASS, 3))
	col.add_child(FrontendStyle.label("Controls guide", FrontendStyle.FONT_DISPLAY, 40, FrontendStyle.PAPER))
	head.add_child(col)
	return head


func _build_tabs() -> VBoxContainer:
	var wrap := VBoxContainer.new()
	wrap.add_theme_constant_override(&"separation", 0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 32)
	wrap.add_child(row)
	for i: int in range(TABS.size()):
		var b := Button.new()
		b.text = str(TABS[i][1])
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_font_override(&"font", FrontendStyle.font(FrontendStyle.FONT_UI_MEDIUM))
		b.add_theme_font_size_override(&"font_size", 16)
		b.add_theme_color_override(&"font_hover_color", FrontendStyle.BRASS)
		b.pressed.connect(func() -> void:
			FrontendStyle.cue(&"tab")
			show_tab(i)
		)
		row.add_child(b)
		_tab_buttons.append(b)
	wrap.add_child(FrontendStyle.hrule())
	return wrap


func _build_page(rows: Array) -> HBoxContainer:
	var page := HBoxContainer.new()
	page.add_theme_constant_override(&"separation", 56)
	var col: VBoxContainer = null
	for i: int in range(rows.size()):
		if i % ROWS_PER_COLUMN == 0:
			col = _new_column()
			page.add_child(col)
		var r: Array = rows[i] as Array
		col.add_child(_binding_row(r[0] as Array, str(r[1]), str(r[2])))
	if rows.size() <= ROWS_PER_COLUMN:
		page.add_child(_new_column(false))
	return page


func _new_column(with_heads: bool = true) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override(&"separation", 2)
	if not with_heads:
		return col
	var heads := HBoxContainer.new()
	var k: Label = FrontendStyle.label("KEY", FrontendStyle.FONT_UI_MEDIUM, 12, FrontendStyle.BRASS, 2)
	k.custom_minimum_size = Vector2(170, 0)
	heads.add_child(k)
	heads.add_child(FrontendStyle.label("ACTION", FrontendStyle.FONT_UI_MEDIUM, 12, FrontendStyle.BRASS, 2))
	col.add_child(heads)
	col.add_child(FrontendStyle.hrule(FrontendStyle.BRASS_DIM))
	return col


func _binding_row(keys: Array, action: String, note: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, 46)
	row.add_theme_constant_override(&"separation", 0)
	var caps := HBoxContainer.new()
	caps.add_theme_constant_override(&"separation", 6)
	caps.custom_minimum_size = Vector2(170, 0)
	for k_v: Variant in keys:
		var cap: PanelContainer = keycap(str(k_v))
		cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		caps.add_child(cap)
	row.add_child(caps)
	var text := VBoxContainer.new()
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.add_theme_constant_override(&"separation", 0)
	text.add_child(FrontendStyle.label(action, FrontendStyle.FONT_BODY, 18, FrontendStyle.PAPER))
	if not note.is_empty():
		text.add_child(FrontendStyle.label(note, FrontendStyle.FONT_BODY_ITALIC, 13, FrontendStyle.PAPER_FAINT))
	row.add_child(text)
	return row


## Rounded-outline mono keycap, a size up from `FrontendStyle.keycap` for the card.
static func keycap(text: String) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb: StyleBoxFlat = FrontendStyle.flat_box(Color(FrontendStyle.PAPER, 0.05), FrontendStyle.PAPER_FAINT, 1, 5)
	sb.content_margin_left = 9
	sb.content_margin_right = 9
	sb.content_margin_top = 3
	sb.content_margin_bottom = 4
	pc.add_theme_stylebox_override(&"panel", sb)
	pc.custom_minimum_size = Vector2(32, 0)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l: Label = FrontendStyle.label(text, FrontendStyle.FONT_MONO, 14, FrontendStyle.PAPER)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pc.add_child(l)
	return pc


func _build_footer() -> HBoxContainer:
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override(&"separation", 24)
	foot.add_child(FrontendStyle.key_hint("← →", "Switch tab"))
	foot.add_child(FrontendStyle.key_hint("Esc", "Close"))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(spacer)
	var done: Button = FrontendStyle.action_button("Close", &"primary")
	done.focus_mode = Control.FOCUS_NONE
	done.pressed.connect(close)
	foot.add_child(done)
	return foot


func show_tab(idx: int) -> void:
	_current = posmod(idx, TABS.size())
	for i: int in range(_pages.size()):
		_pages[i].visible = i == _current
		var on: bool = i == _current
		var b: Button = _tab_buttons[i]
		b.add_theme_color_override(&"font_color", FrontendStyle.BRASS if on else FrontendStyle.PAPER_DIM)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color.TRANSPARENT
		sb.content_margin_bottom = 10
		sb.border_width_bottom = 2 if on else 0
		sb.border_color = FrontendStyle.BRASS
		for st: StringName in [&"normal", &"hover", &"pressed", &"focus"]:
			b.add_theme_stylebox_override(st, sb)


func current_tab() -> int:
	return _current


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
		return
	var dir: int = 0
	if event.is_action_pressed(&"ui_left") or (event is InputEventKey and event.is_pressed() and (event as InputEventKey).keycode == KEY_Q):
		dir = -1
	elif event.is_action_pressed(&"ui_right") or (event is InputEventKey and event.is_pressed() and (event as InputEventKey).keycode == KEY_E):
		dir = 1
	if dir != 0:
		get_viewport().set_input_as_handled()
		FrontendStyle.cue(&"tab")
		show_tab(_current + dir)


func close() -> void:
	FrontendStyle.cue(&"page")
	closed.emit()


## Total bindings listed (all tabs) — used by tests and the guide footer.
static func binding_count() -> int:
	var n: int = 0
	for t: Array in TABS:
		n += (t[2] as Array).size()
	return n
