class_name MainMenuScreen
extends Control
## Main menu (Stage 9, the author's custom design). The sunlit fox plate breathes under a
## slow parallax with dust drifting through the light shafts. Top left: the shield logo,
## WILD FRAME and "Field journal of a reserve photographer". Below it the eight journal
## sections from the custom screen plus the Controls guide, each with a live subtitle
## (last position and how long ago, species logged, kit owned...). Top right: the last
## position, field clock, light and weather. Bottom right: your newest frame pinned as
## a Polaroid with its exposure handwritten on the margin. Section pages slide in as a
## sheet from the right; Settings opens the full-screen journal page and Controls the
## field card. W / S or the arrows select, Enter opens, Esc goes back.

const PLATE_SIZE := Vector2(1920.0, 1080.0)
const SHEET_W: float = 700.0
const MOTE_COUNT: int = 42

## [id, title, static subtitle]. Live subtitles are filled in by `refresh_entries`.
const SECTIONS: Array[Array] = [
	[&"continue", "Continue", ""],
	[&"explore", "Explore reserve", "Start expedition  ·  Field journals"],
	[&"photography", "Photography", "Field craft & challenges"],
	[&"field_guide", "Field guide", ""],
	[&"album", "Photo album", "Portfolio & curated prints"],
	[&"equipment", "Equipment", "Cameras, lenses & field gear"],
	[&"controls", "Controls", "Field card of every key"],
	[&"settings", "Settings", "Audio, optics & display"],
	[&"quit", "Exit", "Leave the reserve"],
]

var _plate: TextureRect
var _motes: Control
var _brand: HBoxContainer
var _journal: VBoxContainer
var _entries: Dictionary = {}
var _sheet: PanelContainer
var _sheet_scroll: ScrollContainer
var _sheet_body: MarginContainer
var _sheet_open: bool = false
var _overlay: Control
var _print_holder: Control
var _status_label: Label
var _footer: HBoxContainer
var _parallax := Vector2.ZERO
var _time: float = 0.0
var _mote_seeds: Array[Vector3] = []
var _busy: bool = false
var _latest_card: Dictionary = {}
var _latest_payload: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = FrontendStyle.INK
	add_child(FrontendStyle.full_rect(bg))
	_plate = FrontendStyle.plate(FrontendStyle.art("menu_fox_clean.jpg"))
	add_child(_plate)
	_motes = Control.new()
	_motes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_motes.draw.connect(_draw_motes)
	add_child(FrontendStyle.full_rect(_motes))
	add_child(FrontendStyle.scrim(Color(FrontendStyle.INK, 0.88), Color(FrontendStyle.INK, 0.0), Vector2(0.0, 0.5), Vector2(0.5, 0.5)))
	add_child(FrontendStyle.scrim(Color(FrontendStyle.INK, 0.0), Color(FrontendStyle.INK, 0.55), Vector2(0.5, 0.7), Vector2(0.5, 1.0)))
	add_child(FrontendStyle.grain_overlay(0.42, 0.04))
	_seed_motes()
	_build_brand()
	_build_journal()
	_build_status_line()
	_build_footer()
	_build_print()
	_build_sheet()
	refresh_entries()
	_intro()


# --- Layout -------------------------------------------------------------------------

func _build_brand() -> void:
	_brand = HBoxContainer.new()
	_brand.add_theme_constant_override(&"separation", 16)
	_brand.anchor_left = 0.072
	_brand.anchor_top = 0.13
	_brand.anchor_right = 0.45
	_brand.anchor_bottom = 0.13
	_brand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_brand)
	var mark: TextureRect = FrontendStyle.logo(68.0)
	_brand.add_child(mark)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override(&"separation", 0)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(FrontendStyle.wordmark(42, 1))
	col.add_child(FrontendStyle.label("Field journal of a reserve photographer", FrontendStyle.FONT_UI, 15, FrontendStyle.PAPER_DIM))
	_brand.add_child(col)


func _build_journal() -> void:
	_journal = VBoxContainer.new()
	_journal.add_theme_constant_override(&"separation", 4)
	_journal.anchor_left = 0.072
	_journal.anchor_right = 0.072
	_journal.anchor_top = 0.26
	_journal.anchor_bottom = 0.26
	_journal.offset_right = 460
	add_child(_journal)
	for i: int in range(SECTIONS.size()):
		var d: Array = SECTIONS[i]
		var b: JournalEntryButton = JournalEntryButton.create("%02d" % (i + 1), str(d[1]), str(d[2]), 28)
		b.pressed.connect(_on_entry.bind(d[0] as StringName))
		_journal.add_child(b)
		_entries[d[0]] = b


func _build_status_line() -> void:
	_status_label = FrontendStyle.label("", FrontendStyle.FONT_UI_MEDIUM, 13, FrontendStyle.PAPER, 1)
	_status_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_status_label.offset_left = -900
	_status_label.offset_right = -48
	_status_label.offset_top = 36
	_status_label.offset_bottom = 56
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_status_label)


func _build_footer() -> void:
	_footer = HBoxContainer.new()
	_footer.add_theme_constant_override(&"separation", 24)
	_footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_footer.anchor_left = 0.072
	_footer.offset_left = 0
	_footer.offset_top = -72
	_footer.offset_bottom = -44
	_footer.offset_right = 720
	_footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sel := HBoxContainer.new()
	sel.add_theme_constant_override(&"separation", 6)
	sel.add_child(FrontendStyle.keycap("W"))
	sel.add_child(FrontendStyle.key_hint("S", "Select"))
	_footer.add_child(sel)
	_footer.add_child(FrontendStyle.key_hint("ENTER", "Open"))
	_footer.add_child(FrontendStyle.key_hint("ESC", "Back"))
	var ver: Label = FrontendStyle.label("v%s" % AppConfig.PROJECT_VERSION, FrontendStyle.FONT_MONO, 11, FrontendStyle.PAPER_FAINT)
	ver.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_footer.add_child(ver)
	add_child(_footer)


## The newest gallery frame as a tilted Polaroid with its exposure on the margin.
func _build_print() -> void:
	_print_holder = Control.new()
	_print_holder.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_print_holder.offset_left = -360
	_print_holder.offset_top = -340
	_print_holder.offset_right = -56
	_print_holder.offset_bottom = -72
	_print_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_print_holder)
	var rec: Dictionary = SceneDirector.latest_photo_record()
	var tex: Texture2D = FrontendPages.load_thumb(str(rec.get("thumb_path", "")))
	var card := PanelContainer.new()
	var sb: StyleBoxFlat = FrontendStyle.flat_box(FrontendStyle.PRINT_STOCK, Color.TRANSPARENT, 0, 1)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 12
	sb.content_margin_bottom = 14
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 18
	sb.shadow_offset = Vector2(4, 8)
	card.add_theme_stylebox_override(&"panel", sb)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override(&"separation", 8)
	card.add_child(vb)
	var photo_bg := ColorRect.new()
	photo_bg.color = Color(0.16, 0.18, 0.17)
	photo_bg.custom_minimum_size = Vector2(264, 176)
	var photo := TextureRect.new()
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	photo.texture = tex
	photo_bg.add_child(FrontendStyle.full_rect(photo))
	if tex == null:
		var mark: TextureRect = FrontendStyle.logo(64.0)
		mark.modulate.a = 0.35
		mark.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		mark.offset_left = -28
		mark.offset_right = 28
		mark.offset_top = -32
		mark.offset_bottom = 32
		photo_bg.add_child(mark)
	vb.add_child(photo_bg)
	for line: Dictionary in print_caption_lines(rec):
		vb.add_child(FrontendStyle.label(str(line["text"]), str(line["font"]), int(line["size"]), line["color"] as Color))
	_print_holder.add_child(card)
	card.position = Vector2(20, 0)
	card.rotation_degrees = -3.0
	card.pivot_offset = Vector2(144, 120)


## Polaroid margin: species and exposure, set like handwriting in Lora italic.
static func print_caption_lines(rec: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if rec.is_empty():
		out.append({"text": "Your first frame will be pinned here.", "font": FrontendStyle.FONT_BODY_ITALIC, "size": 15, "color": FrontendStyle.PRINT_INK})
		return out
	var stars: int = clampi(int(rec.get("star_rating", 0)), 0, 5)
	out.append({"text": "%s   %s" % [FrontendJournalData.species_name(rec), "★".repeat(stars) + "☆".repeat(5 - stars)], "font": FrontendStyle.FONT_DISPLAY_MEDIUM, "size": 17, "color": FrontendStyle.PRINT_INK})
	out.append({"text": FrontendJournalData.polaroid_exif(rec), "font": FrontendStyle.FONT_BODY_ITALIC, "size": 15, "color": FrontendStyle.PRINT_INK})
	return out


func _build_sheet() -> void:
	_sheet = PanelContainer.new()
	var sb: StyleBoxFlat = FrontendStyle.flat_box(Color(FrontendStyle.FOREST, 0.97), Color.TRANSPARENT, 0, 0)
	sb.border_width_left = 1
	sb.border_color = FrontendStyle.RULE
	_sheet.add_theme_stylebox_override(&"panel", sb)
	_sheet.anchor_left = 1.0
	_sheet.anchor_right = 1.0
	_sheet.anchor_top = 0.0
	_sheet.anchor_bottom = 1.0
	_sheet.offset_left = 0.0
	_sheet.offset_right = SHEET_W
	_sheet.visible = false
	add_child(_sheet)
	_sheet_scroll = ScrollContainer.new()
	_sheet_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_sheet.add_child(_sheet_scroll)
	_sheet_body = MarginContainer.new()
	_sheet_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side: String in ["left", "right"]:
		_sheet_body.add_theme_constant_override("margin_" + side, 56)
	_sheet_body.add_theme_constant_override(&"margin_top", 72)
	_sheet_body.add_theme_constant_override(&"margin_bottom", 56)
	_sheet_scroll.add_child(_sheet_body)


# --- State --------------------------------------------------------------------------

func refresh_entries() -> void:
	var cards: Array[Dictionary] = SceneDirector.list_save_slots()
	_latest_card = {}
	for c: Dictionary in cards:
		if _latest_card.is_empty() or str(c.get("saved_at_iso", "")) > str(_latest_card.get("saved_at_iso", "")):
			_latest_card = c
	_latest_payload = SceneDirector.latest_payload() if not cards.is_empty() else {}
	var cont: JournalEntryButton = _entries[&"continue"] as JournalEntryButton
	cont.set_disabled_state(_latest_card.is_empty())
	cont.set_note(FrontendJournalData.continue_note(_latest_card, FrontendJournalData.now_unix()))
	(_entries[&"field_guide"] as JournalEntryButton).set_note(FrontendJournalData.field_guide_note(_latest_payload))
	(_entries[&"explore"] as JournalEntryButton).set_note(
		"Start expedition" if cards.is_empty() else "Start expedition  ·  %d field journal%s" % [cards.size(), "" if cards.size() == 1 else "s"])
	_status_label.text = FrontendJournalData.status_line(_latest_card)


func section_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for d: Array in SECTIONS:
		out.append(d[0] as StringName)
	return out


func _intro() -> void:
	var m: float = FrontendStyle.motion_scale()
	_plate.modulate.a = 0.0
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(_plate, "modulate:a", 1.0, 1.6)
	_brand.modulate.a = 0.0
	tw.tween_property(_brand, "modulate:a", 1.0, 0.8).set_delay(0.25)
	var i: int = 0
	for c: Node in _journal.get_children():
		var ctrl: Control = c as Control
		ctrl.modulate.a = 0.0
		tw.tween_property(ctrl, "modulate:a", 1.0, 0.6).set_delay(0.35 + 0.05 * i)
		i += 1
	_print_holder.modulate.a = 0.0
	tw.tween_property(_print_holder, "modulate:a", 1.0, 0.9).set_delay(1.0)
	tw.tween_property(_print_holder, "offset_top", -340.0, 0.9).from(-340.0 + 24.0 * m).set_delay(1.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(focus_default)


func focus_default() -> void:
	if _sheet_open or _overlay != null:
		return
	var cont: JournalEntryButton = _entries[&"continue"] as JournalEntryButton
	if not cont.disabled:
		cont.grab_focus()
	else:
		(_entries[&"explore"] as Control).grab_focus()


# --- Ambient motion -----------------------------------------------------------------

func _seed_motes() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7151
	for i: int in range(MOTE_COUNT):
		_mote_seeds.append(Vector3(rng.randf_range(0.5, 1.0), rng.randf(), rng.randf_range(0.6, 1.8)))


func _process(delta: float) -> void:
	_time += delta
	var m: float = FrontendStyle.motion_scale()
	var target := Vector2.ZERO
	if m > 0.0 and size.x > 0.0 and _overlay == null:
		var mp: Vector2 = get_local_mouse_position() / size - Vector2(0.5, 0.5)
		target = -mp.clamp(Vector2(-0.5, -0.5), Vector2(0.5, 0.5)) * Vector2(14.0, 8.0)
	_parallax = _parallax.lerp(target, clampf(delta * 2.0, 0.0, 1.0))
	_plate.pivot_offset = size * 0.5
	_plate.scale = Vector2.ONE * (1.04 + 0.012 * sin(_time * 0.09) * m)
	_plate.position = _parallax
	if m > 0.0:
		_motes.queue_redraw()


func _draw_motes() -> void:
	if size.x <= 0.0:
		return
	for s: Vector3 in _mote_seeds:
		var speed: float = s.z
		var y: float = fposmod(s.y - _time * 0.012 * speed, 1.0)
		var x: float = s.x + 0.012 * sin(_time * 0.3 * speed + s.y * 20.0)
		# Motes catch light only inside the sun shafts (upper right) and fade at the edges.
		var light: float = clampf(1.0 - absf(x - 0.8) * 3.2, 0.0, 1.0) * smoothstep(0.0, 0.15, y) * smoothstep(1.0, 0.55, y)
		var col := Color(1.0, 0.86, 0.62, 0.38 * light)
		_motes.draw_circle(Vector2(x, y) * size + _parallax * 1.6, 0.8 + speed * 0.9, col)


# --- Actions ------------------------------------------------------------------------

func _on_entry(id: StringName) -> void:
	if _busy or _overlay != null:
		return
	match id:
		&"continue":
			_launch(&"continue")
		&"explore":
			_open_sheet(_build_explore())
		&"photography":
			_open_sheet(FrontendPages.photography(_latest_payload, close_sheet))
		&"field_guide":
			_open_sheet(FrontendPages.field_guide(_latest_payload, close_sheet))
		&"album":
			_open_sheet(FrontendPages.photo_album(SceneDirector.read_gallery_records(), close_sheet))
		&"equipment":
			_open_sheet(FrontendPages.equipment(_latest_payload, close_sheet))
		&"controls":
			var card := ControlsGuideCard.new()
			card.closed.connect(close_overlay)
			_open_overlay(card)
		&"settings":
			var page := FrontendSettingsPanel.new()
			page.closed.connect(close_overlay)
			_open_overlay(page)
		&"quit":
			_busy = true
			var tw: Tween = create_tween()
			tw.tween_property(self, "modulate", Color(0, 0, 0, 1), 0.5)
			tw.tween_callback(SceneDirector.quit_game)


func _launch(mode: StringName, slot: StringName = &"") -> void:
	_busy = true
	FrontendStyle.cue(&"shutter")
	SceneDirector.start_game(mode, slot)


## Explore reserve: begin a new expedition, or open one of the field journals.
func _build_explore() -> VBoxContainer:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override(&"separation", 10)
	vb.add_child(FrontendStyle.label("EXPLORE RESERVE", FrontendStyle.FONT_UI_MEDIUM, 13, FrontendStyle.BRASS, 3))
	vb.add_child(FrontendStyle.label("Start expedition", FrontendStyle.FONT_DISPLAY, 36, FrontendStyle.PAPER))
	var facts: Dictionary = FrontendStyle.reserve_facts()
	vb.add_child(FrontendStyle.label("NORTHERN BOREAL RESERVE  ·  %s KM²  ·  %d SPECIES" % [String.num(float(facts["area_km2"]), 1), int(facts["species"])], FrontendStyle.FONT_MONO, 12, FrontendStyle.PAPER_DIM, 1))
	var body: Label = FrontendStyle.label(
		"A new expedition begins at dawn by the Central Ranger Camp with the starter kit: the Harrier M1 body, the 100–400 mm zoom and a carbon tripod.",
		FrontendStyle.FONT_BODY, 15, FrontendStyle.PAPER_DIM)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(520, 0)
	vb.add_child(body)
	var has_saves: bool = not SceneDirector.list_save_slots().is_empty()
	var go: Button = FrontendStyle.action_button("Begin a new expedition", &"primary")
	go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	go.pressed.connect(func() -> void:
		if has_saves:
			_open_sheet(_build_new_confirm())
		else:
			_launch(&"new")
	)
	vb.add_child(go)
	vb.set_meta(&"focus_target", go)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 24)
	vb.add_child(gap)
	var saves := FrontendSavesPanel.new()
	saves.closed.connect(close_sheet)
	saves.open_requested.connect(func(slot: StringName) -> void: _launch(&"load", slot))
	vb.add_child(saves)
	return vb


func _open_sheet(content: Control) -> void:
	for c: Node in _sheet_body.get_children():
		c.queue_free()
	_sheet_body.add_child(content)
	_sheet_scroll.scroll_vertical = 0
	var was_open: bool = _sheet_open
	_sheet.visible = true
	_sheet_open = true
	for b_v: Variant in _entries.values():
		(b_v as Control).focus_mode = Control.FOCUS_NONE
	FrontendStyle.cue(&"page")
	var dur: float = 0.0 if was_open else 0.42 * FrontendStyle.motion_scale() + 0.01
	var tw: Tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_sheet, "offset_left", -SHEET_W, dur)
	tw.tween_property(_sheet, "offset_right", 0.0, dur)
	tw.tween_property(_journal, "modulate:a", 0.32, dur)
	tw.tween_property(_print_holder, "modulate:a", 0.0, dur * 0.6)
	tw.chain().tween_callback(_focus_sheet_content.bind(content))


func _focus_sheet_content(content: Control) -> void:
	if not is_instance_valid(content):
		return
	if content.has_meta(&"focus_target"):
		var target: Control = content.get_meta(&"focus_target") as Control
		if is_instance_valid(target):
			target.grab_focus()
			_sheet_scroll.scroll_vertical = 0
	elif content.has_method(&"focus_first"):
		content.call(&"focus_first")


func close_sheet() -> void:
	if not _sheet_open:
		return
	_sheet_open = false
	refresh_entries()
	var dur: float = 0.36 * FrontendStyle.motion_scale() + 0.01
	var tw: Tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_sheet, "offset_left", 0.0, dur)
	tw.tween_property(_sheet, "offset_right", SHEET_W, dur)
	tw.tween_property(_journal, "modulate:a", 1.0, dur)
	tw.tween_property(_print_holder, "modulate:a", 1.0, dur)
	for b_v: Variant in _entries.values():
		var jb: JournalEntryButton = b_v as JournalEntryButton
		jb.set_disabled_state(jb.disabled)
	FrontendStyle.cue(&"page")
	tw.chain().tween_callback(func() -> void:
		_sheet.visible = false
		focus_default()
	)


## Full-screen pages (Settings) and the Controls card sit above everything.
func _open_overlay(node: Control) -> void:
	_overlay = node
	for b_v: Variant in _entries.values():
		(b_v as Control).focus_mode = Control.FOCUS_NONE
	add_child(node)
	node.modulate.a = 0.0
	create_tween().tween_property(node, "modulate:a", 1.0, 0.24 * FrontendStyle.motion_scale() + 0.01)
	FrontendStyle.cue(&"page")
	if node.has_method(&"focus_first"):
		node.call_deferred(&"focus_first")


func close_overlay() -> void:
	if _overlay == null:
		return
	var node: Control = _overlay
	_overlay = null
	for b_v: Variant in _entries.values():
		var jb: JournalEntryButton = b_v as JournalEntryButton
		jb.set_disabled_state(jb.disabled)
	var tw: Tween = create_tween()
	tw.tween_property(node, "modulate:a", 0.0, 0.2 * FrontendStyle.motion_scale() + 0.01)
	tw.tween_callback(node.queue_free)
	tw.tween_callback(focus_default)


func is_overlay_open() -> bool:
	return _overlay != null


func _unhandled_input(event: InputEvent) -> void:
	if _overlay != null or _busy:
		return
	if _sheet_open:
		if event.is_action_pressed(&"ui_cancel"):
			get_viewport().set_input_as_handled()
			close_sheet()
		elif event.is_action_pressed(&"ui_down", true) or event.is_action_pressed(&"ui_up", true):
			_sheet_scroll.scroll_vertical += 96 if event.is_action_pressed(&"ui_down", true) else -96
			get_viewport().set_input_as_handled()
		return
	# W / S walk the journal like the arrow keys, as the footer promises.
	if event is InputEventKey and event.is_pressed():
		var k: Key = (event as InputEventKey).keycode
		if k == KEY_W or k == KEY_S:
			get_viewport().set_input_as_handled()
			_step_focus(-1 if k == KEY_W else 1)


func _step_focus(dir: int) -> void:
	var order: Array[JournalEntryButton] = []
	for id: StringName in section_ids():
		var b: JournalEntryButton = _entries[id] as JournalEntryButton
		if not b.disabled:
			order.append(b)
	if order.is_empty():
		return
	var cur: int = -1
	for i: int in range(order.size()):
		if order[i].has_focus():
			cur = i
	order[posmod(cur + dir, order.size()) if cur >= 0 else 0].grab_focus()


func _build_new_confirm() -> VBoxContainer:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override(&"separation", 12)
	vb.add_child(FrontendStyle.label("NEW EXPEDITION", FrontendStyle.FONT_UI_MEDIUM, 13, FrontendStyle.BRASS, 3))
	vb.add_child(FrontendStyle.label("Start a fresh journal?", FrontendStyle.FONT_DISPLAY, 34, FrontendStyle.PAPER))
	var body: Label = FrontendStyle.label(
		"You begin at dawn by the ranger camp with the starter kit. Your saved journals stay on the shelf, but the autosave will follow the new expedition.",
		FrontendStyle.FONT_BODY, 15, FrontendStyle.PAPER_DIM)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(440, 0)
	vb.add_child(body)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	var back: Button = FrontendStyle.action_button("Not now")
	back.pressed.connect(close_sheet)
	var go: Button = FrontendStyle.action_button("Begin expedition", &"primary")
	go.pressed.connect(_launch.bind(&"new", &""))
	row.add_child(back)
	row.add_child(go)
	vb.add_child(row)
	vb.set_meta(&"focus_target", go)
	return vb
