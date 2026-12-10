class_name FrontendPages
extends RefCounted
## Main-menu section pages (Stage 9) shown in the sliding journal sheet: Photography
## (field craft & assignments), Field guide (species logged), Photo album (curated
## prints from the gallery) and Equipment (bodies, lenses & field gear). Every value is
## live, from the newest save (`SceneDirector.latest_payload`), the gallery index and
## the game catalogues. Each builder returns a column with a Back button wired to
## `on_back`; `focus_first` on the returned node focuses that button.

const CATEGORY_TITLES: Dictionary = {
	"body": "Camera bodies",
	"lens": "Lenses",
	"stabilizer": "Support",
	"call": "Wildlife calls",
	"blind": "Hides",
	"fieldcraft": "Fieldcraft",
	"guide_tier": "Field guides",
}
const ALBUM_MAX: int = 12


static func photography(payload: Dictionary, on_back: Callable) -> VBoxContainer:
	var vb: VBoxContainer = _page("Photography", "Field craft & challenges")
	var prog: Dictionary = payload.get("progression", {}) as Dictionary
	var rows: Array[Dictionary] = FrontendJournalData.assignment_rows(payload)
	vb.add_child(_stat_line([
		"%d / %d ASSIGNMENTS" % [FrontendJournalData.completed_assignments(payload), rows.size()],
		"%d FRAMES JUDGED" % int(prog.get("total_photos_evaluated", 0)),
		"%d CREDITS" % int(prog.get("credits", 120)),
		UpgradeCatalog.compute_rank_title(int(prog.get("reputation", 0))).to_upper(),
	]))
	vb.add_child(_section("How a frame is judged"))
	vb.add_child(_body("Every frame is scored out of 100 for sharpness, focus on the subject, exposure, composition and the subject itself (species, behaviour, light). Disturbing the animal costs points. The score sets the stars, and stars and assignments pay credits and reputation."))
	vb.add_child(_section("Assignments"))
	for r: Dictionary in rows:
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 14)
		var mark: Label = FrontendStyle.label("✓" if bool(r["done"]) else "○", FrontendStyle.FONT_MONO, 15, FrontendStyle.BRASS if bool(r["done"]) else FrontendStyle.PAPER_FAINT)
		mark.custom_minimum_size = Vector2(18, 0)
		mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(mark)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override(&"separation", 0)
		col.add_child(FrontendStyle.label(str(r["title"]), FrontendStyle.FONT_DISPLAY_MEDIUM, 19, FrontendStyle.PAPER if not bool(r["done"]) else FrontendStyle.PAPER_DIM))
		var summary: Label = FrontendStyle.label(str(r["summary"]), FrontendStyle.FONT_BODY, 14, FrontendStyle.PAPER_DIM)
		summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(summary)
		col.add_child(FrontendStyle.label("%s  ·  %d CR  ·  +%d REP" % [str(r["client"]).to_upper(), int(r["credits"]), int(r["reputation"])], FrontendStyle.FONT_MONO, 11, FrontendStyle.PAPER_FAINT, 1))
		row.add_child(col)
		vb.add_child(row)
		vb.add_child(FrontendStyle.hrule())
	_add_back(vb, on_back)
	return vb


static func field_guide(payload: Dictionary, on_back: Callable) -> VBoxContainer:
	var vb: VBoxContainer = _page("Field guide", FrontendJournalData.field_guide_note(payload))
	vb.add_child(_body("A species is logged when you identify it through binoculars, read its tracks and signs, or photograph it. Press J in the field for the full guide with active hours, tracks, field notes and your pinned best frame."))
	for r: Dictionary in FrontendJournalData.species_rows(payload):
		var logged: bool = bool(r["logged"])
		var row := HBoxContainer.new()
		row.custom_minimum_size = Vector2(0, 48)
		row.add_theme_constant_override(&"separation", 12)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override(&"separation", 0)
		col.add_child(FrontendStyle.label(str(r["name"]), FrontendStyle.FONT_DISPLAY_MEDIUM, 19, FrontendStyle.PAPER if logged else FrontendStyle.PAPER_FAINT))
		col.add_child(FrontendStyle.label(str(r["latin"]), FrontendStyle.FONT_BODY_ITALIC, 13, FrontendStyle.PAPER_DIM if logged else FrontendStyle.PAPER_FAINT))
		row.add_child(col)
		var right_txt: String = "NOT YET LOGGED"
		if logged:
			var stars: int = clampi(int(r["best_stars"]), 0, 5)
			right_txt = "%s   %d PHOTO%s" % ["★".repeat(stars) + "☆".repeat(5 - stars), int(r["photos"]), "" if int(r["photos"]) == 1 else "S"]
		var right: Label = FrontendStyle.label(right_txt, FrontendStyle.FONT_MONO, 12, FrontendStyle.BRASS if logged else FrontendStyle.PAPER_FAINT, 1)
		right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(right)
		vb.add_child(row)
		vb.add_child(FrontendStyle.hrule())
	_add_back(vb, on_back)
	return vb


static func photo_album(records: Array[Dictionary], on_back: Callable) -> VBoxContainer:
	var subtitle: String = "Portfolio & curated prints" if records.is_empty() else "%d frame%s in the portfolio" % [records.size(), "" if records.size() == 1 else "s"]
	var vb: VBoxContainer = _page("Photo album", subtitle)
	if records.is_empty():
		vb.add_child(_body("No prints yet. Raise the camera with the right mouse button and press the shutter. Every frame you keep is developed here, and G opens the full gallery in the field."))
	else:
		vb.add_child(_body("Your newest frames, printed. Open the gallery with G in the field to curate, pin and delete."))
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override(&"h_separation", 18)
		grid.add_theme_constant_override(&"v_separation", 22)
		for i: int in range(mini(records.size(), ALBUM_MAX)):
			grid.add_child(_mini_print(records[i]))
		vb.add_child(grid)
	_add_back(vb, on_back)
	return vb


static func equipment(payload: Dictionary, on_back: Callable) -> VBoxContainer:
	var rows: Array[Dictionary] = FrontendJournalData.gear_rows(payload)
	var vb: VBoxContainer = _page("Equipment", "%d of %d items in the kit" % [FrontendJournalData.owned_gear_count(payload), rows.size()])
	vb.add_child(_body("New bodies, lenses and field gear unlock with reputation and are bought with credits in the Gear tab of the field guide (J)."))
	var last_cat: String = ""
	for r: Dictionary in rows:
		var cat: String = str(r["category"])
		if cat != last_cat:
			last_cat = cat
			vb.add_child(_section(str(CATEGORY_TITLES.get(cat, cat.capitalize()))))
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 12)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override(&"separation", 0)
		col.add_child(FrontendStyle.label(str(r["name"]), FrontendStyle.FONT_DISPLAY_MEDIUM, 18, FrontendStyle.PAPER if bool(r["owned"]) else FrontendStyle.PAPER_DIM))
		var desc: Label = FrontendStyle.label(str(r["description"]), FrontendStyle.FONT_BODY, 13, FrontendStyle.PAPER_FAINT)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(desc)
		row.add_child(col)
		var state: String = "EQUIPPED" if bool(r["equipped"]) else ("OWNED" if bool(r["owned"]) else "%d CR" % int(r["cost"]))
		var st: Label = FrontendStyle.label(state, FrontendStyle.FONT_MONO, 12, FrontendStyle.BRASS if bool(r["owned"]) else FrontendStyle.PAPER_DIM, 1)
		st.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		st.custom_minimum_size = Vector2(96, 0)
		st.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(st)
		vb.add_child(row)
		if not bool(r["owned"]) and int(r["cost"]) > 0:
			vb.add_child(FrontendStyle.label("FROM %s" % str(r["rank"]).to_upper(), FrontendStyle.FONT_MONO, 10, FrontendStyle.PAPER_FAINT, 1))
		vb.add_child(FrontendStyle.hrule())
	_add_back(vb, on_back)
	return vb


# --- Pieces -------------------------------------------------------------------------

static func _page(eyebrow_text: String, title: String) -> VBoxContainer:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override(&"separation", 10)
	vb.add_child(FrontendStyle.label(eyebrow_text.to_upper(), FrontendStyle.FONT_UI_MEDIUM, 13, FrontendStyle.BRASS, 3))
	var t: Label = FrontendStyle.label(title, FrontendStyle.FONT_DISPLAY, 36, FrontendStyle.PAPER)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(t)
	return vb


static func _section(text: String) -> VBoxContainer:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override(&"separation", 4)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 10)
	vb.add_child(gap)
	vb.add_child(FrontendStyle.label(text, FrontendStyle.FONT_BODY_ITALIC, 17, FrontendStyle.BRASS))
	vb.add_child(FrontendStyle.hrule(FrontendStyle.BRASS_DIM))
	return vb


static func _body(text: String) -> Label:
	var l: Label = FrontendStyle.label(text, FrontendStyle.FONT_BODY, 15, FrontendStyle.PAPER_DIM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(520, 0)
	return l


static func _stat_line(parts: Array) -> Label:
	var l: Label = FrontendStyle.label("  ·  ".join(PackedStringArray(parts)), FrontendStyle.FONT_MONO, 12, FrontendStyle.PAPER_DIM, 1)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func _mini_print(rec: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	var sb: StyleBoxFlat = FrontendStyle.flat_box(FrontendStyle.PRINT_STOCK, Color.TRANSPARENT, 0, 1)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 6
	sb.content_margin_bottom = 8
	sb.shadow_color = Color(0, 0, 0, 0.4)
	sb.shadow_size = 8
	card.add_theme_stylebox_override(&"panel", sb)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override(&"separation", 4)
	card.add_child(vb)
	var photo_bg := ColorRect.new()
	photo_bg.color = Color(0.16, 0.18, 0.17)
	photo_bg.custom_minimum_size = Vector2(176, 116)
	var photo := TextureRect.new()
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	photo.texture = load_thumb(str(rec.get("thumb_path", "")))
	photo_bg.add_child(FrontendStyle.full_rect(photo))
	vb.add_child(photo_bg)
	vb.add_child(FrontendStyle.label(FrontendJournalData.species_name(rec), FrontendStyle.FONT_DISPLAY_MEDIUM, 14, FrontendStyle.PRINT_INK))
	var stars: int = clampi(int(rec.get("star_rating", 0)), 0, 5)
	vb.add_child(FrontendStyle.label("%s  %d" % ["★".repeat(stars) + "☆".repeat(5 - stars), roundi(float(rec.get("total_score", 0.0)))], FrontendStyle.FONT_MONO, 10, FrontendStyle.INK_SOFT))
	return card


static func load_thumb(path: String) -> Texture2D:
	if path.is_empty() or not FileAccess.file_exists(path):
		return null
	var img: Image = Image.load_from_file(path)
	return ImageTexture.create_from_image(img) if img != null else null


static func _add_back(vb: VBoxContainer, on_back: Callable) -> void:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 12)
	vb.add_child(gap)
	var back: Button = FrontendStyle.action_button("Back")
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.pressed.connect(on_back)
	vb.add_child(back)
	vb.set_meta(&"focus_target", back)
