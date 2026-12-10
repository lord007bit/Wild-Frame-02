class_name PauseMenu
extends Control
## In-game pause ("field clock stopped"). Esc opens it unless a journal panel is open
## (that panel's own Esc closes it first) and closes it again; the tree pauses, the
## mouse is released and `Signals.pause_menu_toggled` fires. Entries: Resume, Write
## journal (choose a save slot), Controls (the field card), Settings (the full-screen
## journal page shared with the main menu), Return to the front-end and Leave the
## reserve — both autosave first and ask for confirmation.

## Callable() -> Dictionary {location, day, clock, phase, weather, frames, rank}.
var status_provider: Callable
## Callable(slot_id: StringName) -> bool.
var save_callback: Callable
## Callable() -> bool; true while another panel owns Esc (map, guide, gallery).
var blocker_provider: Callable

var is_open: bool = false

var _veil: ColorRect
var _column: VBoxContainer
var _title: Label
var _status: Label
var _entries: Array[JournalEntryButton] = []
var _sheet: PanelContainer
var _sheet_body: MarginContainer
var _sheet_open: bool = false
var _overlay: Control
var _tween: Tween

const SHEET_W: float = 600.0
const WRITE_SLOTS: Array[StringName] = [&"slot_01", &"slot_02", &"slot_03"]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_veil = ColorRect.new()
	_veil.color = Color(FrontendStyle.INK, 0.78)
	add_child(FrontendStyle.full_rect(_veil))
	add_child(FrontendStyle.scrim(Color(FrontendStyle.INK, 0.6), Color(FrontendStyle.INK, 0.0), Vector2(0.0, 0.5), Vector2(0.6, 0.5)))
	add_child(FrontendStyle.grain_overlay(0.5, 0.04))
	_build_column()
	_build_sheet()


func _build_column() -> void:
	_column = VBoxContainer.new()
	_column.add_theme_constant_override(&"separation", 2)
	_column.anchor_left = 0.065
	_column.anchor_right = 0.065
	_column.anchor_top = 0.5
	_column.anchor_bottom = 0.5
	_column.offset_right = 460
	_column.offset_top = -380
	add_child(_column)
	var brand := HBoxContainer.new()
	brand.add_theme_constant_override(&"separation", 12)
	brand.add_child(FrontendStyle.logo(44.0))
	var wm: Label = FrontendStyle.wordmark(24, 1)
	wm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	brand.add_child(wm)
	_column.add_child(brand)
	var gap0 := Control.new()
	gap0.custom_minimum_size = Vector2(0, 18)
	_column.add_child(gap0)
	_column.add_child(FrontendStyle.label("PAUSED  ·  FIELD CLOCK STOPPED", FrontendStyle.FONT_UI_MEDIUM, 13, FrontendStyle.BRASS, 3))
	_title = FrontendStyle.label("", FrontendStyle.FONT_DISPLAY, 44, FrontendStyle.PAPER)
	_column.add_child(_title)
	_status = FrontendStyle.label("", FrontendStyle.FONT_MONO, 11, FrontendStyle.PAPER_DIM, 1)
	_column.add_child(_status)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 28)
	_column.add_child(gap)
	var defs: Array[Array] = [
		[&"resume", "01", "Resume", "Back to the field"],
		[&"write", "02", "Write journal", "Save to one of three journals"],
		[&"controls", "03", "Controls", "Field card of every key"],
		[&"settings", "04", "Settings", "Audio, optics & display"],
		[&"menu", "05", "Main menu", "Autosaves first"],
		[&"quit", "06", "Exit", "Autosaves, then leaves the reserve"],
	]
	for d: Array in defs:
		var b: JournalEntryButton = JournalEntryButton.create(str(d[1]), str(d[2]), str(d[3]), 26)
		b.pressed.connect(_on_entry.bind(d[0] as StringName))
		_column.add_child(b)
		_entries.append(b)
	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(0, 24)
	_column.add_child(gap2)
	_column.add_child(FrontendStyle.key_hint("Esc", "Resume"))


func _build_sheet() -> void:
	_sheet = PanelContainer.new()
	var sb: StyleBoxFlat = FrontendStyle.flat_box(Color(FrontendStyle.FOREST, 0.97), Color.TRANSPARENT, 0, 0)
	sb.border_width_left = 1
	sb.border_color = FrontendStyle.RULE
	_sheet.add_theme_stylebox_override(&"panel", sb)
	_sheet.anchor_left = 1.0
	_sheet.anchor_right = 1.0
	_sheet.anchor_bottom = 1.0
	_sheet.offset_right = SHEET_W
	_sheet.visible = false
	add_child(_sheet)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_sheet.add_child(scroll)
	_sheet_body = MarginContainer.new()
	_sheet_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sheet_body.add_theme_constant_override(&"margin_left", 48)
	_sheet_body.add_theme_constant_override(&"margin_right", 48)
	_sheet_body.add_theme_constant_override(&"margin_top", 72)
	_sheet_body.add_theme_constant_override(&"margin_bottom", 48)
	scroll.add_child(_sheet_body)


# --- Open / close -------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"ui_cancel"):
		return
	if is_open:
		get_viewport().set_input_as_handled()
		if _overlay != null:
			close_overlay()
		elif _sheet_open:
			close_sheet()
		else:
			close_menu()
		return
	if SceneDirector.is_loading or SceneDirector.is_intermission_active:
		return
	if blocker_provider.is_valid() and bool(blocker_provider.call()):
		return
	get_viewport().set_input_as_handled()
	open_menu()


func open_menu() -> void:
	if is_open:
		return
	is_open = true
	_refresh_status()
	visible = true
	get_tree().paused = true
	if not AppConfig.headless_mode:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Signals.pause_menu_toggled.emit(true)
	FrontendStyle.cue(&"page")
	_fade(1.0, 0.22)
	_entries[0].call_deferred(&"grab_focus")


func close_menu() -> void:
	if not is_open:
		return
	is_open = false
	_sheet_open = false
	_sheet.visible = false
	if _overlay != null:
		_overlay.queue_free()
		_overlay = null
	_sheet.offset_left = 0.0
	_sheet.offset_right = SHEET_W
	_column.modulate.a = 1.0
	get_tree().paused = false
	if not AppConfig.headless_mode:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Signals.pause_menu_toggled.emit(false)
	FrontendStyle.cue(&"page")
	var tw: Tween = _fade(0.0, 0.18)
	tw.tween_callback(func() -> void:
		if not is_open:
			visible = false
	)


func _fade(to_alpha: float, dur: float) -> Tween:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", to_alpha, dur)
	return _tween


func _refresh_status() -> void:
	var st: Dictionary = status_provider.call() as Dictionary if status_provider.is_valid() else {}
	_title.text = str(st.get("location", "In the field"))
	_status.text = "DAY %d  ·  %s %s  ·  %s  ·  %d FRAMES  ·  %s" % [
		int(st.get("day", 1)), str(st.get("clock", "")), str(st.get("phase", "")).to_upper(),
		str(st.get("weather", "")).to_upper(), int(st.get("frames", 0)), str(st.get("rank", "")).to_upper()]


# --- Entries ------------------------------------------------------------------------

func _on_entry(id: StringName) -> void:
	if _overlay != null:
		return
	match id:
		&"resume":
			close_menu()
		&"write":
			_open_sheet(_build_write_sheet())
		&"controls":
			var card := ControlsGuideCard.new()
			card.closed.connect(close_overlay)
			_open_overlay(card)
		&"settings":
			var page := FrontendSettingsPanel.new()
			page.closed.connect(close_overlay)
			_open_overlay(page)
		&"menu":
			_open_sheet(_build_confirm("Return to the front-end?",
				"Your expedition is written to the autosave first, so Continue picks up right here.",
				"Return", _return_to_menu))
		&"quit":
			_open_sheet(_build_confirm("Leave the reserve?",
				"Your expedition is written to the autosave, then the game closes.",
				"Save & quit", _quit_to_desktop))


func _return_to_menu() -> void:
	_write(&"autosave")
	is_open = false
	Signals.pause_menu_toggled.emit(false)
	SceneDirector.return_to_menu()


func _quit_to_desktop() -> void:
	_write(&"autosave")
	SceneDirector.quit_game()


func _write(slot_id: StringName) -> bool:
	return bool(save_callback.call(slot_id)) if save_callback.is_valid() else false


func _build_write_sheet() -> VBoxContainer:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override(&"separation", 8)
	vb.add_child(FrontendStyle.eyebrow("Write journal"))
	vb.add_child(FrontendStyle.label("Choose a journal", FrontendStyle.FONT_DISPLAY, 34, FrontendStyle.PAPER))
	var existing: Dictionary = {}
	for card: Dictionary in SceneDirector.list_save_slots():
		existing[card["slot_id"]] = card
	var first: Button = null
	for sid: StringName in WRITE_SLOTS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 16)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(FrontendStyle.label(str(SceneDirector.SLOT_LABELS[sid]), FrontendStyle.FONT_DISPLAY_MEDIUM, 19, FrontendStyle.PAPER))
		var has: bool = existing.has(sid)
		var sub: String = FrontendSavesPanel.summary_line(existing[sid] as Dictionary) if has else "EMPTY"
		info.add_child(FrontendStyle.label(sub, FrontendStyle.FONT_MONO, 10, FrontendStyle.PAPER_FAINT))
		row.add_child(info)
		var btn: Button = FrontendStyle.action_button("Overwrite" if has else "Write here", &"quiet" if has else &"primary")
		btn.pressed.connect(func() -> void:
			var ok: bool = _write(sid)
			btn.text = "Written" if ok else "Could not write"
			btn.disabled = true
			FrontendStyle.cue(&"pin" if ok else &"tab")
		)
		row.add_child(btn)
		vb.add_child(row)
		vb.add_child(FrontendStyle.hrule())
		if first == null:
			first = btn
	var back: Button = FrontendStyle.action_button("Back")
	back.pressed.connect(close_sheet)
	vb.add_child(back)
	first.call_deferred(&"grab_focus")
	return vb


func _build_confirm(heading: String, body_text: String, confirm_text: String, on_confirm: Callable) -> VBoxContainer:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override(&"separation", 12)
	vb.add_child(FrontendStyle.label(heading, FrontendStyle.FONT_DISPLAY, 34, FrontendStyle.PAPER))
	var body: Label = FrontendStyle.label(body_text, FrontendStyle.FONT_BODY, 15, FrontendStyle.PAPER_DIM)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(440, 0)
	vb.add_child(body)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	var stay: Button = FrontendStyle.action_button("Stay")
	stay.pressed.connect(close_sheet)
	var go: Button = FrontendStyle.action_button(confirm_text, &"primary")
	go.pressed.connect(on_confirm)
	row.add_child(stay)
	row.add_child(go)
	vb.add_child(row)
	stay.call_deferred(&"grab_focus")
	return vb


func _open_sheet(content: Control) -> void:
	for c: Node in _sheet_body.get_children():
		c.queue_free()
	_sheet_body.add_child(content)
	_sheet.visible = true
	_sheet_open = true
	for b: JournalEntryButton in _entries:
		b.focus_mode = Control.FOCUS_NONE
	var dur: float = 0.36 * FrontendStyle.motion_scale() + 0.01
	var tw: Tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_sheet, "offset_left", -SHEET_W, dur)
	tw.tween_property(_sheet, "offset_right", 0.0, dur)
	tw.tween_property(_column, "modulate:a", 0.32, dur)
	FrontendStyle.cue(&"page")
	if content.has_method(&"focus_first"):
		content.call_deferred(&"focus_first")


## The Controls card and the full-screen Settings page sit above the pause column.
func _open_overlay(node: Control) -> void:
	if _sheet_open:
		close_sheet()
	_overlay = node
	for b: JournalEntryButton in _entries:
		b.focus_mode = Control.FOCUS_NONE
	add_child(node)
	FrontendStyle.cue(&"page")
	if node.has_method(&"focus_first"):
		node.call_deferred(&"focus_first")


func close_overlay() -> void:
	if _overlay == null:
		return
	_overlay.queue_free()
	_overlay = null
	for b: JournalEntryButton in _entries:
		b.focus_mode = Control.FOCUS_ALL
	_refresh_status()
	_entries[0].grab_focus()


func close_sheet() -> void:
	if not _sheet_open:
		return
	_sheet_open = false
	for b: JournalEntryButton in _entries:
		b.focus_mode = Control.FOCUS_ALL
	_refresh_status()
	var dur: float = 0.3 * FrontendStyle.motion_scale() + 0.01
	var tw: Tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_sheet, "offset_left", 0.0, dur)
	tw.tween_property(_sheet, "offset_right", SHEET_W, dur)
	tw.tween_property(_column, "modulate:a", 1.0, dur)
	tw.chain().tween_callback(func() -> void:
		_sheet.visible = false
		_entries[0].grab_focus()
	)
