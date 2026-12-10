class_name FrontendSavesPanel
extends VBoxContainer
## "Field Journals" — every save slot as a journal card: location, expedition day,
## field clock & light, frames on the card, rank and when it was written. Open loads
## through `SceneDirector`; Delete asks for an inline confirmation before removing
## the slot (primary, backup and temp files).

signal closed
signal open_requested(slot_id: StringName)

var _list: VBoxContainer
var _first_focus: Control


func _ready() -> void:
	add_theme_constant_override(&"separation", 4)
	add_child(FrontendStyle.eyebrow("Field journals"))
	add_child(FrontendStyle.label("Resume an expedition", FrontendStyle.FONT_DISPLAY, 34, FrontendStyle.PAPER))
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 12)
	add_child(spacer)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override(&"separation", 8)
	add_child(_list)
	var foot := HBoxContainer.new()
	var back: Button = FrontendStyle.action_button("Back")
	back.pressed.connect(func() -> void: closed.emit())
	foot.add_child(back)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 12)
	add_child(gap)
	add_child(foot)
	refresh()


func refresh() -> void:
	for c: Node in _list.get_children():
		c.queue_free()
	_first_focus = null
	var cards: Array[Dictionary] = SceneDirector.list_save_slots()
	if cards.is_empty():
		var empty: Label = FrontendStyle.label(
			"No journals yet. The reserve keeps an autosave as you work, and F5 writes a quicksave.",
			FrontendStyle.FONT_BODY_ITALIC, 15, FrontendStyle.PAPER_DIM)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.custom_minimum_size = Vector2(360, 0)
		_list.add_child(empty)
		return
	for card: Dictionary in cards:
		_list.add_child(_build_card(card))


func focus_first() -> void:
	if _first_focus != null:
		_first_focus.grab_focus()


func _build_card(card: Dictionary) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb: StyleBoxFlat = FrontendStyle.flat_box(Color(FrontendStyle.PAPER, 0.04), Color(FrontendStyle.PAPER, 0.14), 1, 2)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	pc.add_theme_stylebox_override(&"panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 16)
	pc.add_child(row)
	var info := VBoxContainer.new()
	info.add_theme_constant_override(&"separation", 2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	var top := HBoxContainer.new()
	top.add_theme_constant_override(&"separation", 12)
	top.add_child(FrontendStyle.label(str(card["label"]), FrontendStyle.FONT_DISPLAY_MEDIUM, 20, FrontendStyle.PAPER))
	var when: Label = FrontendStyle.label(format_saved_at(str(card.get("saved_at_iso", ""))), FrontendStyle.FONT_MONO, 11, FrontendStyle.PAPER_FAINT)
	when.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(when)
	info.add_child(top)
	info.add_child(FrontendStyle.label(str(card["location"]), FrontendStyle.FONT_BODY_ITALIC, 14, FrontendStyle.BRASS))
	info.add_child(FrontendStyle.label(summary_line(card), FrontendStyle.FONT_MONO, 11, FrontendStyle.PAPER_DIM))
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override(&"separation", 8)
	actions.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(actions)
	_fill_default_actions(actions, card["slot_id"] as StringName)
	return pc


func _fill_default_actions(actions: HBoxContainer, slot_id: StringName) -> void:
	for c: Node in actions.get_children():
		c.queue_free()
	var open_btn: Button = FrontendStyle.action_button("Open", &"primary")
	open_btn.pressed.connect(func() -> void: open_requested.emit(slot_id))
	actions.add_child(open_btn)
	var del_btn: Button = FrontendStyle.action_button("Delete")
	del_btn.pressed.connect(_ask_delete.bind(actions, slot_id))
	actions.add_child(del_btn)
	if _first_focus == null:
		_first_focus = open_btn


func _ask_delete(actions: HBoxContainer, slot_id: StringName) -> void:
	for c: Node in actions.get_children():
		c.queue_free()
	var q: Label = FrontendStyle.label("Delete for good?", FrontendStyle.FONT_BODY_ITALIC, 13, FrontendStyle.DANGER)
	q.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	actions.add_child(q)
	var keep: Button = FrontendStyle.action_button("Keep")
	keep.pressed.connect(_fill_default_actions.bind(actions, slot_id))
	actions.add_child(keep)
	var confirm: Button = FrontendStyle.action_button("Delete", &"danger")
	confirm.pressed.connect(func() -> void:
		SceneDirector.delete_save_slot(slot_id)
		refresh()
		focus_first()
	)
	actions.add_child(confirm)
	keep.call_deferred(&"grab_focus")


static func summary_line(card: Dictionary) -> String:
	return "DAY %d  ·  %s %s  ·  %d FRAMES  ·  %s" % [
		int(card.get("day", 1)),
		str(card.get("clock", "06:30")),
		str(card.get("phase", "")).to_upper(),
		int(card.get("frames", 0)),
		str(card.get("rank", "")).to_upper(),
	]


## "2026-12-05T08:41:13" (UTC) -> "05 Dec 2026 · 08:41".
static func format_saved_at(iso: String) -> String:
	if iso.length() < 16:
		return ""
	var months: Array[String] = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	var m: int = clampi(iso.substr(5, 2).to_int(), 1, 12)
	return "%s %s %s · %s" % [iso.substr(8, 2), months[m - 1], iso.substr(0, 4), iso.substr(11, 5)]
