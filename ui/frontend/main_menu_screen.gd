class_name MainMenuScreen
extends Control
## Main menu / front-end. The fox plate breathes under a slow parallax (follows the
## pointer by a few pixels) with sunlit dust drifting through the light shafts. The left
## third is the field journal: six numbered entries in Newsreader with live margin
## notes (last position, day, journals on the shelf). Bottom right, your most recent
## frame is pinned as a tilted print. Sub-pages (journals, settings, field notes, new
## expedition) slide in as an ink sheet from the right; Esc / Back returns.

const PLATE_SIZE := Vector2(1920.0, 1080.0)
const SHEET_W: float = 600.0
const MOTE_COUNT: int = 42

var _plate: TextureRect
var _motes: Control
var _journal: VBoxContainer
var _entries: Dictionary = {}
var _sheet: PanelContainer
var _sheet_body: MarginContainer
var _sheet_open: bool = false
var _print_holder: Control
var _status_label: Label
var _parallax := Vector2.ZERO
var _time: float = 0.0
var _mote_seeds: Array[Vector3] = []
var _busy: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = FrontendStyle.INK
	add_child(FrontendStyle.full_rect(bg))
	_plate = FrontendStyle.plate(FrontendStyle.art("menu_fox.jpg"))
	add_child(_plate)
	_motes = Control.new()
	_motes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_motes.draw.connect(_draw_motes)
	add_child(FrontendStyle.full_rect(_motes))
	add_child(FrontendStyle.scrim(Color(FrontendStyle.INK, 0.94), Color(FrontendStyle.INK, 0.0), Vector2(0.0, 0.5), Vector2(0.58, 0.5)))
	add_child(FrontendStyle.scrim(Color(FrontendStyle.INK, 0.0), Color(FrontendStyle.INK, 0.7), Vector2(0.5, 0.62), Vector2(0.5, 1.0)))
	add_child(FrontendStyle.grain_overlay(0.46, 0.045))
	_seed_motes()
	_build_journal()
	_build_status_line()
	_build_footer()
	_build_print()
	_build_sheet()
	refresh_entries()
	_intro()


# --- Layout -------------------------------------------------------------------------

func _build_journal() -> void:
	_journal = VBoxContainer.new()
	_journal.add_theme_constant_override(&"separation", 2)
	_journal.anchor_left = 0.065
	_journal.anchor_right = 0.065
	_journal.anchor_top = 0.5
	_journal.anchor_bottom = 0.5
	_journal.offset_right = 420
	_journal.offset_top = -300
	_journal.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(_journal)
	var mark: Label = FrontendStyle.label("WILD FRAME", FrontendStyle.FONT_DISPLAY, 22, FrontendStyle.PAPER, 10)
	_journal.add_child(mark)
	var rule := ColorRect.new()
	rule.color = FrontendStyle.BRASS
	rule.custom_minimum_size = Vector2(40, 1)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_journal.add_child(rule)
	var sub: Label = FrontendStyle.label("Field journal of a reserve photographer", FrontendStyle.FONT_BODY_ITALIC, 14, FrontendStyle.PAPER_DIM)
	_journal.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 28)
	_journal.add_child(gap)
	var defs: Array[Array] = [
		[&"continue", "01", "Continue", ""],
		[&"new", "02", "New expedition", "Dawn at the ranger camp, a fresh journal"],
		[&"journals", "03", "Field journals", ""],
		[&"settings", "04", "Settings", "Sound, handling, display"],
		[&"notes", "05", "Field notes & credits", "The people behind the reserve"],
		[&"quit", "06", "Leave the reserve", "Quit to desktop"],
	]
	for d: Array in defs:
		var b: JournalEntryButton = JournalEntryButton.create(str(d[1]), str(d[2]), str(d[3]), 30)
		b.pressed.connect(_on_entry.bind(d[0] as StringName))
		_journal.add_child(b)
		_entries[d[0]] = b


func _build_status_line() -> void:
	_status_label = FrontendStyle.label("", FrontendStyle.FONT_MONO, 11, FrontendStyle.PAPER_DIM, 1)
	_status_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_status_label.offset_left = -720
	_status_label.offset_right = -40
	_status_label.offset_top = 32
	_status_label.offset_bottom = 48
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_status_label)


func _build_footer() -> void:
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override(&"separation", 24)
	foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	foot.anchor_left = 0.065
	foot.offset_left = 0
	foot.offset_top = -56
	foot.offset_bottom = -32
	foot.offset_right = 640
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_child(FrontendStyle.key_hint("↑ ↓", "Select"))
	foot.add_child(FrontendStyle.key_hint("Enter", "Open"))
	foot.add_child(FrontendStyle.key_hint("Esc", "Back"))
	var ver: Label = FrontendStyle.label("v%s" % AppConfig.PROJECT_VERSION, FrontendStyle.FONT_MONO, 11, FrontendStyle.PAPER_FAINT)
	ver.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(ver)
	add_child(foot)


## "Last frame": the newest gallery thumbnail as a tilted paper print with its caption.
func _build_print() -> void:
	_print_holder = Control.new()
	_print_holder.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_print_holder.offset_left = -360
	_print_holder.offset_top = -300
	_print_holder.offset_right = -56
	_print_holder.offset_bottom = -56
	_print_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_print_holder)
	var rec: Dictionary = SceneDirector.latest_photo_record()
	var tex: Texture2D = _load_thumb(str(rec.get("thumb_path", "")))
	var card := PanelContainer.new()
	var sb: StyleBoxFlat = FrontendStyle.flat_box(FrontendStyle.PAPER, Color.TRANSPARENT, 0, 1)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 10
	sb.content_margin_bottom = 12
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 18
	sb.shadow_offset = Vector2(4, 8)
	card.add_theme_stylebox_override(&"panel", sb)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override(&"separation", 8)
	card.add_child(vb)
	var photo := TextureRect.new()
	photo.custom_minimum_size = Vector2(264, 176)
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	photo.texture = tex
	var photo_bg := ColorRect.new()
	photo_bg.color = Color(0.16, 0.18, 0.17)
	photo_bg.custom_minimum_size = photo.custom_minimum_size
	photo_bg.add_child(FrontendStyle.full_rect(photo))
	vb.add_child(photo_bg)
	for line: Dictionary in print_caption_lines(rec):
		vb.add_child(FrontendStyle.label(str(line["text"]), str(line["font"]), int(line["size"]), line["color"] as Color))
	_print_holder.add_child(card)
	card.position = Vector2(20, 0)
	card.rotation_degrees = -3.2
	card.pivot_offset = Vector2(142, 120)


static func print_caption_lines(rec: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if rec.is_empty():
		out.append({"text": "Your first frame will be pinned here.", "font": FrontendStyle.FONT_BODY_ITALIC, "size": 13, "color": FrontendStyle.INK_SOFT})
		return out
	var subject: Dictionary = rec.get("subject", {}) as Dictionary
	var species: String = str(subject.get("species_id", "")).replace("_", " ").capitalize()
	if species.is_empty():
		species = "Landscape"
	var stars: int = clampi(int(rec.get("star_rating", 0)), 0, 5)
	out.append({"text": species, "font": FrontendStyle.FONT_DISPLAY_MEDIUM, "size": 17, "color": FrontendStyle.INK})
	out.append({"text": "%s   %d / 100" % ["★".repeat(stars) + "☆".repeat(5 - stars), int(rec.get("total_score", 0))], "font": FrontendStyle.FONT_MONO, "size": 11, "color": FrontendStyle.INK_SOFT})
	return out


func _load_thumb(path: String) -> Texture2D:
	if path.is_empty() or not FileAccess.file_exists(path):
		return null
	var img: Image = Image.load_from_file(path)
	return ImageTexture.create_from_image(img) if img != null else null


func _build_sheet() -> void:
	_sheet = PanelContainer.new()
	var sb: StyleBoxFlat = FrontendStyle.flat_box(Color(0.043, 0.059, 0.052, 0.94), Color.TRANSPARENT, 0, 0)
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
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_sheet.add_child(scroll)
	_sheet_body = MarginContainer.new()
	_sheet_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side: String in ["left", "right"]:
		_sheet_body.add_theme_constant_override("margin_" + side, 48)
	_sheet_body.add_theme_constant_override(&"margin_top", 72)
	_sheet_body.add_theme_constant_override(&"margin_bottom", 48)
	scroll.add_child(_sheet_body)


# --- State --------------------------------------------------------------------------

func refresh_entries() -> void:
	var cards: Array[Dictionary] = SceneDirector.list_save_slots()
	var cont: JournalEntryButton = _entries[&"continue"] as JournalEntryButton
	var journals: JournalEntryButton = _entries[&"journals"] as JournalEntryButton
	var latest_card: Dictionary = {}
	for c: Dictionary in cards:
		if latest_card.is_empty() or str(c.get("saved_at_iso", "")) > str(latest_card.get("saved_at_iso", "")):
			latest_card = c
	cont.set_disabled_state(latest_card.is_empty())
	cont.set_note("No expedition yet" if latest_card.is_empty() else "%s · day %d · %s %s" % [
		str(latest_card["location"]), int(latest_card["day"]), str(latest_card["clock"]), str(latest_card["phase"])])
	journals.set_note("Nothing on the shelf yet" if cards.is_empty() else "%d %s on the shelf" % [cards.size(), "journal" if cards.size() == 1 else "journals"])
	if latest_card.is_empty():
		_status_label.text = "RANGER CAMP  ·  06:30  ·  DAWN  ·  CLEAR"
	else:
		_status_label.text = "LAST POSITION  %s  ·  DAY %d  ·  %s  ·  %s" % [
			str(latest_card["location"]).to_upper(), int(latest_card["day"]), str(latest_card["clock"]),
			str(latest_card["rank"]).to_upper()]


func _intro() -> void:
	var m: float = FrontendStyle.motion_scale()
	_plate.modulate.a = 0.0
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(_plate, "modulate:a", 1.0, 1.6)
	var i: int = 0
	for c: Node in _journal.get_children():
		var ctrl: Control = c as Control
		ctrl.modulate.a = 0.0
		tw.tween_property(ctrl, "modulate:a", 1.0, 0.6).set_delay(0.35 + 0.06 * i)
		i += 1
	_print_holder.modulate.a = 0.0
	tw.tween_property(_print_holder, "modulate:a", 1.0, 0.9).set_delay(1.0)
	tw.tween_property(_print_holder, "offset_top", -300.0, 0.9).from(-300.0 + 24.0 * m).set_delay(1.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(focus_default)


func focus_default() -> void:
	var cont: JournalEntryButton = _entries[&"continue"] as JournalEntryButton
	if not cont.disabled:
		cont.grab_focus()
	else:
		(_entries[&"new"] as Control).grab_focus()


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
	if m > 0.0 and size.x > 0.0:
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
	if _busy:
		return
	match id:
		&"continue":
			_launch(&"continue")
		&"new":
			if SceneDirector.list_save_slots().is_empty():
				_launch(&"new")
			else:
				_open_sheet(_build_new_confirm())
		&"journals":
			var sp := FrontendSavesPanel.new()
			sp.closed.connect(close_sheet)
			sp.open_requested.connect(func(slot: StringName) -> void: _launch(&"load", slot))
			_open_sheet(sp)
		&"settings":
			var st := FrontendSettingsPanel.new()
			st.closed.connect(close_sheet)
			_open_sheet(st)
		&"notes":
			_open_sheet(_build_notes())
		&"quit":
			_busy = true
			var tw: Tween = create_tween()
			tw.tween_property(self, "modulate", Color(0, 0, 0, 1), 0.5)
			tw.tween_callback(SceneDirector.quit_game)


func _launch(mode: StringName, slot: StringName = &"") -> void:
	_busy = true
	FrontendStyle.cue(&"shutter")
	SceneDirector.start_game(mode, slot)


func _open_sheet(content: Control) -> void:
	for c: Node in _sheet_body.get_children():
		c.queue_free()
	_sheet_body.add_child(content)
	_sheet.visible = true
	_sheet_open = true
	var dur: float = 0.42 * FrontendStyle.motion_scale() + 0.01
	var tw: Tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_sheet, "offset_left", -SHEET_W, dur)
	tw.tween_property(_sheet, "offset_right", 0.0, dur)
	tw.tween_property(_journal, "modulate:a", 0.32, dur)
	tw.tween_property(_print_holder, "modulate:a", 0.0, dur * 0.6)
	for b_v: Variant in _entries.values():
		(b_v as Control).focus_mode = Control.FOCUS_NONE
	FrontendStyle.cue(&"page")
	tw.chain().tween_callback(func() -> void:
		if content.has_method(&"focus_first"):
			content.call(&"focus_first")
	)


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


func _unhandled_input(event: InputEvent) -> void:
	if _sheet_open and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close_sheet()


func _build_new_confirm() -> VBoxContainer:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override(&"separation", 12)
	vb.add_child(FrontendStyle.eyebrow("New expedition"))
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
	go.call_deferred(&"grab_focus")
	return vb


func _build_notes() -> VBoxContainer:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override(&"separation", 6)
	vb.add_child(FrontendStyle.eyebrow("Field notes & credits"))
	vb.add_child(FrontendStyle.label("Made with care, and with help", FrontendStyle.FONT_DISPLAY, 30, FrontendStyle.PAPER))
	for sec: Array in CREDIT_SECTIONS:
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, 10)
		vb.add_child(gap)
		vb.add_child(FrontendStyle.label(str(sec[0]), FrontendStyle.FONT_BODY_ITALIC, 15, FrontendStyle.BRASS))
		vb.add_child(FrontendStyle.hrule())
		var body: Label = FrontendStyle.label(str(sec[1]), FrontendStyle.FONT_UI, 13, FrontendStyle.PAPER_DIM)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.custom_minimum_size = Vector2(480, 0)
		vb.add_child(body)
	var back: Button = FrontendStyle.action_button("Back")
	back.pressed.connect(close_sheet)
	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(0, 16)
	vb.add_child(gap2)
	vb.add_child(back)
	back.call_deferred(&"grab_focus")
	return vb


const CREDIT_SECTIONS: Array[Array] = [
	["Engine & addons", "Godot Engine 4.7 (MIT) · Terrain3D by Cory Petkovsek, Roope Palmroos & contributors (MIT) · LimboAI by Serhii Snihur (MIT) · Phantom Camera by Marcus Skov (MIT)."],
	["Worlds & creatures", "Poly Haven HDRI skies, ground surfaces & boulders (CC0) · Quixel Megascans foliage & rock scans (Fab) · Kenney Nature Kit (CC0) · cc0materials.com birch bark & forest moss (CC0) · \"Wooden Cabin\" by Gunnar Correa (CC BY) · rigged species, vehicles and camp props credited per model in CREDITS.md."],
	["Sound", "Freesound and Xeno-canto field recordings (CC0 / CC BY) mastered into the reserve's ambience, wildlife calls and camera foley; per-recording authors are listed in CREDITS.md."],
	["Type", "Newsreader by Production Type · Lora by Cyreal · Inter by Rasmus Andersson · JetBrains Mono by JetBrains. All under the SIL Open Font License."],
	["Front-end plates", "Photographic plates made for Wild Frame."],
	["Full licences", "CREDITS.md ships beside the game and lists every asset, author and licence."],
]
