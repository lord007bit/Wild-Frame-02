class_name FieldGuidePanel
extends Control
## Naturalist Field Guide, Assignments Ledger & Field Gear Journal (`[J]`,
## `res://ui/field_guide/`, PLAN.md §6, §7, §9, §13 Stage 5, §23).
## Styled with `unslop` discipline: Lora & Newsreader editorial serif body,
## Inter chrome, JetBrains Mono tabular figures, single dark graphite-moss ramp
## with one `#D69A43` amber accent, and crisp `#FFFFFF` silhouette/stamp SVGs.

const COLOR_TEXT_PRIMARY: Color = Color(0.902, 0.918, 0.906, 1.0)
const COLOR_TEXT_SECONDARY: Color = Color(0.616, 0.655, 0.627, 1.0)
const COLOR_TEXT_MUTED: Color = Color(0.420, 0.455, 0.431, 1.0)
const COLOR_ACCENT_AMBER: Color = Color(0.839, 0.604, 0.263, 1.0)
const COLOR_SILHOUETTE_LOCKED: Color = Color(0.280, 0.315, 0.292, 0.85)

const SILHOUETTE_PATHS: Dictionary = {
	&"roe_deer": "res://ui/icons/field_guide/roe_deer.svg",
	&"red_deer": "res://ui/icons/field_guide/red_deer.svg",
	&"red_fox": "res://ui/icons/field_guide/red_fox.svg",
	&"eurasian_lynx": "res://ui/icons/field_guide/eurasian_lynx.svg",
	&"eurasian_moose": "res://ui/icons/field_guide/eurasian_moose.svg",
	&"european_hare": "res://ui/icons/field_guide/european_hare.svg",
	&"grey_heron": "res://ui/icons/field_guide/grey_heron.svg",
	&"wild_boar": "res://ui/icons/field_guide/wild_boar.svg",
	&"mallard": "res://ui/icons/field_guide/mallard.svg",
	&"white_tailed_eagle": "res://ui/icons/field_guide/white_tailed_eagle.svg",
	&"common_kingfisher": "res://ui/icons/field_guide/common_kingfisher.svg",
	&"eurasian_eagle_owl": "res://ui/icons/field_guide/eurasian_eagle_owl.svg",
	&"european_robin": "res://ui/icons/field_guide/european_robin.svg",
	&"red_squirrel": "res://ui/icons/field_guide/red_squirrel.svg",
	&"eurasian_otter": "res://ui/icons/field_guide/eurasian_otter.svg",
	&"european_badger": "res://ui/icons/field_guide/european_badger.svg",
	&"common_frog": "res://ui/icons/field_guide/common_frog.svg",
	&"great_spotted_woodpecker": "res://ui/icons/field_guide/great_spotted_woodpecker.svg",
}
const STAMP_SVG_PATH: String = "res://ui/icons/field_guide/assignment_stamp.svg"

var is_guide_open: bool = false
var active_tab: StringName = &"species"
var selected_species_id: StringName = &"roe_deer"

# Decoupled callbacks wired by Stage5ProgressionMain (`ui/` never imports `progression/`)
var snapshot_provider: Callable = Callable()
var unlock_item_callback: Callable = Callable()
var equip_item_callback: Callable = Callable()

var _silhouette_textures: Dictionary = {}
var _stamp_texture: Texture2D
var _pinned_thumb_texture: ImageTexture

var _economy_label: Label
var _species_view: Control
var _assignments_view: Control
var _gear_view: Control

var _species_list_box: VBoxContainer
var _detail_icon: TextureRect
var _detail_title: Label
var _detail_scientific: Label
var _detail_taxonomy: Label
var _detail_hours: Label
var _detail_notes: Label
var _detail_tracks: Label
var _detail_stats: Label
var _detail_pinned_preview: TextureRect
var _detail_pinned_caption: Label

var _assignments_list_box: VBoxContainer
var _gear_list_box: VBoxContainer
var _log_list_box: VBoxContainer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	if theme == null:
		theme = load("res://ui/theme/wf_theme.tres") as Theme
	_load_icons()
	_build_ui()
	_connect_signals()
	visible = is_guide_open


func _exit_tree() -> void:
	_disconnect_signals()
	_silhouette_textures.clear()
	_stamp_texture = null
	_pinned_thumb_texture = null
	snapshot_provider = Callable()
	unlock_item_callback = Callable()
	equip_item_callback = Callable()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_field_guide"):
		set_guide_open(not is_guide_open)
		get_viewport().set_input_as_handled()
	elif is_guide_open and event.is_action_pressed(&"ui_cancel"):
		set_guide_open(false)
		get_viewport().set_input_as_handled()


func set_guide_open(open_state: bool) -> void:
	if is_guide_open == open_state and visible == open_state:
		return
	is_guide_open = open_state
	visible = open_state
	if not AppConfig.headless_mode:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if is_guide_open else Input.MOUSE_MODE_CAPTURED
	if is_guide_open:
		refresh_all_tabs()
	Signals.field_guide_toggled.emit(is_guide_open)


func switch_tab(tab_id: StringName) -> void:
	active_tab = tab_id
	if _species_view != null:
		_species_view.visible = (tab_id == &"species")
	if _assignments_view != null:
		_assignments_view.visible = (tab_id == &"assignments")
	if _gear_view != null:
		_gear_view.visible = (tab_id == &"gear")
	refresh_all_tabs()
	Signals.field_guide_tab_changed.emit(tab_id)


func select_species(species_id: StringName) -> void:
	if not SpeciesCatalog.has_species(species_id):
		return
	selected_species_id = species_id
	refresh_all_tabs()
	Signals.ui_feedback_requested.emit(&"page")


func refresh_all_tabs() -> void:
	var snap: Dictionary = _fetch_snapshot()
	var cr: int = int(snap.get("credits", 120))
	var rep: int = int(snap.get("reputation", 0))
	var rank_str: String = UpgradeCatalog.compute_rank_title(rep)
	var fg_dict: Dictionary = snap.get("field_guide", {}) as Dictionary
	var entries_d: Dictionary = fg_dict.get("entries", {}) as Dictionary
	var disc_count: int = 0
	for k_v: Variant in entries_d.keys():
		if bool((entries_d[k_v] as Dictionary).get("discovered", false)):
			disc_count += 1

	if _economy_label != null:
		_economy_label.text = "%d CR · %d REP · %s · %d/%d Species" % [
			cr, rep, rank_str, disc_count, SpeciesCatalog.ALL_SPECIES_IDS.size()
		]

	_rebuild_species_tab(entries_d)
	_rebuild_assignments_tab(snap.get("completed_assignments", {}) as Dictionary)
	_rebuild_gear_and_log_tab(snap, fg_dict.get("observation_log", []) as Array)


func _fetch_snapshot() -> Dictionary:
	if snapshot_provider.is_valid():
		var res: Variant = snapshot_provider.call()
		if res is Dictionary:
			return res as Dictionary
	return {}


func _load_icons() -> void:
	for sp_id: StringName in SILHOUETTE_PATHS.keys():
		var p: String = str(SILHOUETTE_PATHS[sp_id])
		if ResourceLoader.exists(p):
			var tex: Texture2D = load(p) as Texture2D
			if tex != null:
				_silhouette_textures[sp_id] = tex
	if ResourceLoader.exists(STAMP_SVG_PATH):
		_stamp_texture = load(STAMP_SVG_PATH) as Texture2D


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.035, 0.043, 0.039, 0.72)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(960.0, 620.0)
	center.add_child(card)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 12)
	card.add_child(root_vbox)

	_build_header_bar(root_vbox)

	_species_view = _build_species_tab_container()
	root_vbox.add_child(_species_view)

	_assignments_view = _build_assignments_tab_container()
	_assignments_view.visible = false
	root_vbox.add_child(_assignments_view)

	_gear_view = _build_gear_tab_container()
	_gear_view.visible = false
	root_vbox.add_child(_gear_view)


func _build_header_bar(parent_vbox: VBoxContainer) -> void:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	parent_vbox.add_child(header)

	var title := Label.new()
	title.theme_type_variation = &"SerifTitleLabel"
	title.text = "Sanctuary field guide"
	header.add_child(title)

	var tab_species := Button.new()
	tab_species.text = "Species"
	tab_species.pressed.connect(func() -> void: switch_tab(&"species"))
	header.add_child(tab_species)

	var tab_asg := Button.new()
	tab_asg.text = "Assignments"
	tab_asg.pressed.connect(func() -> void: switch_tab(&"assignments"))
	header.add_child(tab_asg)

	var tab_gear := Button.new()
	tab_gear.text = "Field gear & log"
	tab_gear.pressed.connect(func() -> void: switch_tab(&"gear"))
	header.add_child(tab_gear)

	_economy_label = Label.new()
	_economy_label.theme_type_variation = &"MonoLabel"
	_economy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_economy_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_economy_label.add_theme_color_override("font_color", COLOR_ACCENT_AMBER)
	header.add_child(_economy_label)

	var keycap := PanelContainer.new()
	keycap.theme_type_variation = &"KeycapPanel"
	var key_lbl := Label.new()
	key_lbl.theme_type_variation = &"MonoLabel"
	key_lbl.text = "J"
	keycap.add_child(key_lbl)
	header.add_child(keycap)


func _build_species_tab_container() -> Control:
	var hbox := HBoxContainer.new()
	hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hbox.add_theme_constant_override("separation", 16)

	var left_scroll := ScrollContainer.new()
	left_scroll.custom_minimum_size = Vector2(276.0, 520.0)
	hbox.add_child(left_scroll)

	_species_list_box = VBoxContainer.new()
	_species_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_species_list_box.add_theme_constant_override("separation", 8)
	left_scroll.add_child(_species_list_box)

	var right_card := PanelContainer.new()
	right_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hbox.add_child(right_card)

	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 8)
	right_card.add_child(dv)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 12)
	dv.add_child(top_row)

	_detail_icon = TextureRect.new()
	_detail_icon.custom_minimum_size = Vector2(56.0, 56.0)
	_detail_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	top_row.add_child(_detail_icon)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(title_col)

	_detail_title = Label.new()
	_detail_title.theme_type_variation = &"SerifTitleLabel"
	title_col.add_child(_detail_title)

	_detail_scientific = Label.new()
	_detail_scientific.theme_type_variation = &"SerifItalicLabel"
	_detail_scientific.add_theme_color_override("font_color", COLOR_TEXT_SECONDARY)
	title_col.add_child(_detail_scientific)

	_detail_taxonomy = Label.new()
	_detail_taxonomy.theme_type_variation = &"MonoLabel"
	_detail_taxonomy.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
	dv.add_child(_detail_taxonomy)

	_detail_hours = Label.new()
	_detail_hours.theme_type_variation = &"EditorialNoteLabel"
	_detail_hours.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dv.add_child(_detail_hours)

	_detail_notes = Label.new()
	_detail_notes.theme_type_variation = &"SerifBodyLabel"
	_detail_notes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dv.add_child(_detail_notes)

	_detail_tracks = Label.new()
	_detail_tracks.theme_type_variation = &"EditorialNoteLabel"
	_detail_tracks.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_tracks.add_theme_color_override("font_color", COLOR_TEXT_SECONDARY)
	dv.add_child(_detail_tracks)

	_detail_stats = Label.new()
	_detail_stats.theme_type_variation = &"MonoLabel"
	_detail_stats.add_theme_color_override("font_color", COLOR_ACCENT_AMBER)
	dv.add_child(_detail_stats)

	_detail_pinned_preview = TextureRect.new()
	_detail_pinned_preview.custom_minimum_size = Vector2(224.0, 126.0)
	_detail_pinned_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_pinned_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	dv.add_child(_detail_pinned_preview)

	_detail_pinned_caption = Label.new()
	_detail_pinned_caption.theme_type_variation = &"MonoLabel"
	_detail_pinned_caption.add_theme_color_override("font_color", COLOR_TEXT_SECONDARY)
	dv.add_child(_detail_pinned_caption)
	return hbox


func _build_assignments_tab_container() -> Control:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_assignments_list_box = VBoxContainer.new()
	_assignments_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_assignments_list_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_assignments_list_box)
	return scroll


func _build_gear_tab_container() -> Control:
	var hbox := HBoxContainer.new()
	hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hbox.add_theme_constant_override("separation", 16)

	var gear_scroll := ScrollContainer.new()
	gear_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gear_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hbox.add_child(gear_scroll)

	_gear_list_box = VBoxContainer.new()
	_gear_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gear_list_box.add_theme_constant_override("separation", 8)
	gear_scroll.add_child(_gear_list_box)

	var log_scroll := ScrollContainer.new()
	log_scroll.custom_minimum_size = Vector2(332.0, 500.0)
	hbox.add_child(log_scroll)

	_log_list_box = VBoxContainer.new()
	_log_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log_list_box.add_theme_constant_override("separation", 6)
	log_scroll.add_child(_log_list_box)
	return hbox


func _rebuild_species_tab(entries_d: Dictionary) -> void:
	if _species_list_box == null:
		return
	for ch: Node in _species_list_box.get_children():
		ch.queue_free()

	for sp_id: StringName in SpeciesCatalog.ALL_SPECIES_IDS:
		var sp_res: SpeciesResource = SpeciesCatalog.create_species_resource(sp_id)
		var ed: Dictionary = entries_d.get(String(sp_id), {}) as Dictionary
		var disc: bool = bool(ed.get("discovered", false))

		var row_btn := Button.new()
		row_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row_btn.text = sp_res.common_name if disc else "Undiscovered species"
		var icon_tex: Texture2D = _silhouette_textures.get(sp_id) as Texture2D
		if icon_tex != null:
			row_btn.icon = icon_tex
			row_btn.expand_icon = true
		var captured_id: StringName = sp_id
		row_btn.pressed.connect(func() -> void: select_species(captured_id))
		_species_list_box.add_child(row_btn)

	_populate_selected_species_detail(entries_d)


func _populate_selected_species_detail(entries_d: Dictionary) -> void:
	var sp: SpeciesResource = SpeciesCatalog.create_species_resource(selected_species_id)
	var ed: Dictionary = entries_d.get(String(selected_species_id), {}) as Dictionary
	var disc: bool = bool(ed.get("discovered", false))
	var icon_tex: Texture2D = _silhouette_textures.get(selected_species_id) as Texture2D

	if _detail_icon != null:
		_detail_icon.texture = icon_tex
		_detail_icon.modulate = COLOR_ACCENT_AMBER if disc else COLOR_SILHOUETTE_LOCKED

	if not disc:
		_detail_title.text = "Undiscovered sanctuary species"
		_detail_scientific.text = "Observe through binoculars [B], inspect trail sign [E], or capture a photograph"
		_detail_taxonomy.text = "HABITAT HINT · %s" % _join_biomes(sp.preferred_biomes)
		_detail_hours.text = "Activity window: %s" % sp.active_hours_summary
		_detail_notes.text = "Field observations and natural history notes unlock upon your first verified sighting, track log, or clear photograph."
		_detail_tracks.text = "Sign & tracks: Unrecorded."
		_detail_stats.text = "Sightings 0 · Photographs 0 · Best score —"
		_detail_pinned_preview.visible = false
		_detail_pinned_caption.text = "No photograph pinned yet."
		return

	_detail_title.text = sp.common_name
	_detail_scientific.text = sp.scientific_name
	_detail_taxonomy.text = "ORDER %s · FAMILY %s · %s" % [
		sp.taxonomic_order.to_upper(),
		sp.taxonomic_family.to_upper(),
		sp.conservation_status,
	]
	_detail_hours.text = "%s · Biomes: %s" % [sp.active_hours_summary, _join_biomes(sp.preferred_biomes)]
	_detail_notes.text = sp.field_notes
	_detail_tracks.text = "Field sign: %s" % sp.track_description

	var behs: Array = ed.get("observed_behaviors", []) as Array
	var beh_txt: String = ", ".join(PackedStringArray(behs)) if not behs.is_empty() else "none yet"
	_detail_stats.text = "Sightings %d · Photos %d · Tracks %d · Best %.1f (%s) · Behaviors: %s" % [
		int(ed.get("sighting_count", 0)),
		int(ed.get("photo_count", 0)),
		int(ed.get("tracks_logged", 0)),
		float(ed.get("best_score", 0.0)),
		str(ed.get("best_badge", "none")),
		beh_txt,
	]

	var tpath: String = str(ed.get("pinned_thumb_path", ""))
	if not tpath.is_empty() and FileAccess.file_exists(tpath):
		var img := Image.new()
		if img.load(tpath) == OK:
			_pinned_thumb_texture = ImageTexture.create_from_image(img)
			_detail_pinned_preview.texture = _pinned_thumb_texture
			_detail_pinned_preview.visible = true
	else:
		_detail_pinned_preview.visible = false

	var pid_s: String = str(ed.get("pinned_photo_id", ""))
	_detail_pinned_caption.text = (
		"Pinned plate: %s (%.1f pts)" % [pid_s, float(ed.get("pinned_score", 0.0))]
		if not pid_s.is_empty()
		else "Capture a clear frame to pin a reference plate."
	)


func _rebuild_assignments_tab(completed_d: Dictionary) -> void:
	if _assignments_list_box == null:
		return
	for ch: Node in _assignments_list_box.get_children():
		ch.queue_free()

	for asg_id: StringName in AssignmentCatalog.ORDERED_IDS:
		var def: Dictionary = AssignmentCatalog.get_definition(asg_id)
		var is_done: bool = completed_d.has(String(asg_id)) or completed_d.has(asg_id)

		var card := PanelContainer.new()
		_assignments_list_box.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)

		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)

		var t_lbl := Label.new()
		t_lbl.theme_type_variation = &"HeadingLabel"
		t_lbl.text = "%s · %s" % [str(def["title"]), str(def["client"])]
		col.add_child(t_lbl)

		var s_lbl := Label.new()
		s_lbl.theme_type_variation = &"SerifBodyLabel"
		s_lbl.text = str(def["summary"])
		s_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(s_lbl)

		var rew := Label.new()
		rew.theme_type_variation = &"MonoLabel"
		rew.text = "+%d CR · +%d REP" % [int(def["reward_credits"]), int(def["reward_reputation"])]
		rew.add_theme_color_override("font_color", COLOR_ACCENT_AMBER if is_done else COLOR_TEXT_SECONDARY)
		row.add_child(rew)

		if is_done and _stamp_texture != null:
			var stamp := TextureRect.new()
			stamp.custom_minimum_size = Vector2(32.0, 32.0)
			stamp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			stamp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			stamp.texture = _stamp_texture
			stamp.modulate = COLOR_ACCENT_AMBER
			row.add_child(stamp)


func _rebuild_gear_and_log_tab(snap: Dictionary, obs_log: Array) -> void:
	if _gear_list_box == null or _log_list_box == null:
		return
	for ch: Node in _gear_list_box.get_children():
		ch.queue_free()
	for ch2: Node in _log_list_box.get_children():
		ch2.queue_free()

	var unl_arr: Array = snap.get("unlocked_items", []) as Array
	var eq_set: Array[String] = [
		str(snap.get("equipped_body_id", "")),
		str(snap.get("equipped_lens_id", "")),
		str(snap.get("equipped_stabilizer_id", "")),
		str(snap.get("equipped_call_id", "")),
		str(snap.get("active_guide_tier", "")),
	]

	for item_id: StringName in UpgradeCatalog.ORDERED_ITEM_IDS:
		var def: Dictionary = UpgradeCatalog.get_item(item_id)
		var owned: bool = unl_arr.has(String(item_id)) or unl_arr.has(item_id)
		var equipped: bool = eq_set.has(String(item_id))

		var card := PanelContainer.new()
		_gear_list_box.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)

		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)

		var nm := Label.new()
		nm.theme_type_variation = &"HeadingLabel"
		nm.text = str(def["name"])
		col.add_child(nm)

		var ds := Label.new()
		ds.text = str(def["description"])
		ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ds.add_theme_color_override("font_color", COLOR_TEXT_SECONDARY)
		col.add_child(ds)

		var btn := Button.new()
		var cap_id: StringName = item_id
		if owned:
			btn.text = "Deploy [P]" if def["category"] == &"blind" else ("Equipped" if equipped else "Equip")
			btn.disabled = equipped and def["category"] != &"blind"
			if def["category"] == &"fieldcraft":
				# Stage 8 fieldcraft is passive: always worn once owned, nothing to equip.
				btn.text = "Worn · Passive"
				btn.disabled = true
			btn.pressed.connect(func() -> void:
				if equip_item_callback.is_valid():
					equip_item_callback.call(cap_id)
				refresh_all_tabs()
			)
		else:
			btn.text = "Unlock · %d CR (%d REP)" % [int(def["cost_credits"]), int(def["min_reputation"])]
			btn.pressed.connect(func() -> void:
				if unlock_item_callback.is_valid():
					unlock_item_callback.call(cap_id)
				refresh_all_tabs()
			)
		row.add_child(btn)

	var hdr := Label.new()
	hdr.theme_type_variation = &"HeadingLabel"
	hdr.text = "Observation & track log"
	_log_list_box.add_child(hdr)

	if obs_log.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "No sightings, signs, or frames recorded yet."
		empty_lbl.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
		_log_list_box.add_child(empty_lbl)
	else:
		for item_v: Variant in obs_log:
			if item_v is Dictionary:
				var ld: Dictionary = item_v as Dictionary
				var line := Label.new()
				line.theme_type_variation = &"MonoLabel"
				line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				line.text = "[%s] %s · %s — %s" % [
					str(ld.get("time", "06:30")),
					str(ld.get("kind", "Note")),
					str(ld.get("species_id", "")).replace("_", " "),
					str(ld.get("detail", "")),
				]
				_log_list_box.add_child(line)


func _join_biomes(biomes: Array[StringName]) -> String:
	var parts := PackedStringArray()
	for b: StringName in biomes:
		parts.append(ReserveLayout.get_biome_display_name(b))
	return ", ".join(parts)


func _connect_signals() -> void:
	Signals.species_discovered.connect(_on_progression_updated_2)
	Signals.species_entry_updated.connect(_on_progression_updated_3)
	Signals.economy_changed.connect(_on_economy_updated)


func _disconnect_signals() -> void:
	if Signals.species_discovered.is_connected(_on_progression_updated_2):
		Signals.species_discovered.disconnect(_on_progression_updated_2)
	if Signals.species_entry_updated.is_connected(_on_progression_updated_3):
		Signals.species_entry_updated.disconnect(_on_progression_updated_3)
	if Signals.economy_changed.is_connected(_on_economy_updated):
		Signals.economy_changed.disconnect(_on_economy_updated)


func _on_progression_updated_2(_a: StringName, _b: StringName) -> void:
	if is_guide_open:
		refresh_all_tabs()


func _on_progression_updated_3(_a: StringName, _b: float, _c: int) -> void:
	if is_guide_open:
		refresh_all_tabs()


func _on_economy_updated(_cr: int, _rep: int, _rk: String) -> void:
	if is_guide_open:
		refresh_all_tabs()
