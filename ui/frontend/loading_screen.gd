class_name LoadingScreen
extends Control
## Loading / preloader (Stage 9, the author's custom design). Dark fern paper; the shield
## logo and WILD FRAME at top left; a tilted print of a reserve species on the left with
## "ENTERING THE WILDERNESS", its name, Latin name and exposure on the right, then a
## FIELD TIP that teaches a real mechanic. Along the bottom a KODAK 400 film strip of
## twelve frames develops from brown to picture as the world loads: your own newest
## frames from the gallery first, reserve plates after. Under it
## "DEVELOPING THE RESERVE · 42%" and a hairline progress rule. Progress never runs
## backwards and creeps gently while the world finishes building.

const PLATE_HOLD_SEC: float = 4.6
const STRIP_FRAMES: int = 12
const PRINT_TILT_DEG: float = -3.0
const FIELD_TIPS: Array[String] = [
	"Move slowly and stay downwind: the HUD compass shows where the breeze blows from.",
	"Hold Alt for careful steps and C to crouch. Most species hear you long before they see you.",
	"Hold Ctrl to steady your breath before the shutter. Long lenses forgive nothing.",
	"Dawn and dusk light is worth stars. Rest with F6 to wait for the golden hour.",
	"B raises the binoculars: an identified species is logged in the field guide even if you never get the shot.",
	"Tracks, scat and feeding signs are clues. Follow them and something is usually at the end.",
	"The cruiser follows any route you've discovered, or take the wheel yourself with E at the driver's door.",
	"A pop-up blind (P) and a wildlife call (K) bring shy animals within range. Use them sparingly.",
	"Some meetings only happen in certain light and weather. Check the guide (J) and return when conditions change.",
]

var gallery_records: Array[Dictionary] = []

var _progress_target: float = 0.0
var _progress_shown: float = 0.0
var _plate_index: int = 0
var _plate_timer: float = 0.0
var _print_card: PanelContainer
var _print_photo: TextureRect
var _species_label: Label
var _latin_label: Label
var _exif_label: Label
var _tip_label: Label
var _info_box: VBoxContainer
var _strip: Control
var _pct_label: Label
var _bar_track: ColorRect
var _bar_fill: ColorRect
var _textures: Array[Texture2D] = []
var _strip_textures: Array[Texture2D] = []
var _strip_numbers: Array[int] = []
var _time: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	var bg := ColorRect.new()
	bg.color = FrontendStyle.FOREST
	add_child(FrontendStyle.full_rect(bg))
	add_child(FrontendStyle.plate(FrontendStyle.art("loading_paper.jpg")))
	for p: Dictionary in FrontendStyle.LOADING_PLATES:
		_textures.append(FrontendStyle.art(str(p["file"])))
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_plate_index = rng.randi_range(0, _textures.size() - 1)
	_fill_strip(rng)
	_build_brand()
	_build_print()
	_build_info()
	_build_strip()
	add_child(FrontendStyle.grain_overlay(0.5, 0.04))
	_show_plate(_plate_index, false)


## Strip frames: the player's newest gallery thumbnails, then the reserve plates.
func _fill_strip(rng: RandomNumberGenerator) -> void:
	_strip_textures.clear()
	var recs: Array[Dictionary] = gallery_records.duplicate()
	recs.reverse()
	for rec: Dictionary in recs:
		if _strip_textures.size() >= STRIP_FRAMES / 2:
			break
		var t: Texture2D = FrontendPages.load_thumb(str(rec.get("thumb_path", "")))
		if t != null:
			_strip_textures.append(t)
	var k: int = _plate_index
	while _strip_textures.size() < STRIP_FRAMES:
		_strip_textures.append(_textures[k % _textures.size()])
		k += 1
	var first: int = rng.randi_range(8, 24)
	_strip_numbers.clear()
	for i: int in range(STRIP_FRAMES):
		_strip_numbers.append(first + i)


func _build_brand() -> void:
	var brand := HBoxContainer.new()
	brand.add_theme_constant_override(&"separation", 14)
	brand.position = Vector2(50, 46)
	brand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brand.add_child(FrontendStyle.logo(78.0))
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override(&"separation", 0)
	col.add_child(FrontendStyle.wordmark(40, 1))
	col.add_child(FrontendStyle.label("A WILDLIFE PHOTOGRAPHY SIMULATION", FrontendStyle.FONT_UI_MEDIUM, 13, FrontendStyle.PAPER, 1))
	brand.add_child(col)
	add_child(brand)


func _build_print() -> void:
	_print_card = PanelContainer.new()
	var sb: StyleBoxFlat = FrontendStyle.flat_box(FrontendStyle.PRINT_STOCK, Color.TRANSPARENT, 0, 1)
	sb.set_content_margin_all(26)
	sb.shadow_color = Color(0, 0, 0, 0.55)
	sb.shadow_size = 28
	sb.shadow_offset = Vector2(6, 12)
	_print_card.add_theme_stylebox_override(&"panel", sb)
	_print_card.anchor_left = 0.092
	_print_card.anchor_top = 0.205
	_print_card.anchor_right = 0.092
	_print_card.anchor_bottom = 0.205
	_print_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_print_photo = TextureRect.new()
	_print_photo.custom_minimum_size = Vector2(706, 508)
	_print_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_print_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_print_card.add_child(_print_photo)
	_print_card.pivot_offset = Vector2(379, 280)
	_print_card.rotation_degrees = PRINT_TILT_DEG
	add_child(_print_card)


func _build_info() -> void:
	_info_box = VBoxContainer.new()
	_info_box.add_theme_constant_override(&"separation", 6)
	_info_box.anchor_left = 0.575
	_info_box.anchor_right = 0.896
	_info_box.anchor_top = 0.29
	_info_box.anchor_bottom = 0.29
	_info_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info_box.add_child(FrontendStyle.label("ENTERING THE WILDERNESS", FrontendStyle.FONT_UI_MEDIUM, 18, FrontendStyle.BRASS, 1))
	_species_label = FrontendStyle.label("", FrontendStyle.FONT_DISPLAY, 60, FrontendStyle.PAPER)
	_info_box.add_child(_species_label)
	_latin_label = FrontendStyle.label("", FrontendStyle.FONT_BODY_ITALIC, 22, FrontendStyle.PAPER_DIM)
	_info_box.add_child(_latin_label)
	_exif_label = FrontendStyle.label("", FrontendStyle.FONT_MONO, 17, FrontendStyle.PAPER_DIM)
	_info_box.add_child(_exif_label)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 26)
	_info_box.add_child(gap)
	_info_box.add_child(FrontendStyle.hrule(Color(FrontendStyle.PAPER, 0.3)))
	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(0, 18)
	_info_box.add_child(gap2)
	_info_box.add_child(FrontendStyle.label("FIELD TIP", FrontendStyle.FONT_UI_MEDIUM, 18, FrontendStyle.BRASS, 1))
	_tip_label = FrontendStyle.label("", FrontendStyle.FONT_BODY, 21, FrontendStyle.PAPER)
	_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_label.custom_minimum_size = Vector2(560, 0)
	_info_box.add_child(_tip_label)
	add_child(_info_box)


func _build_strip() -> void:
	_strip = Control.new()
	_strip.anchor_left = 0.063
	_strip.anchor_right = 0.9375
	_strip.anchor_top = 0.831
	_strip.anchor_bottom = 0.952
	_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip.draw.connect(_draw_strip)
	add_child(_strip)
	var row := HBoxContainer.new()
	row.anchor_left = 0.063
	row.anchor_right = 0.9375
	row.anchor_top = 0.958
	row.anchor_bottom = 0.958
	row.offset_bottom = 22
	row.add_theme_constant_override(&"separation", 18)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pct_label = FrontendStyle.label("DEVELOPING THE RESERVE  ·  0%", FrontendStyle.FONT_UI, 14, FrontendStyle.PAPER_DIM, 1)
	_pct_label.custom_minimum_size = Vector2(250, 0)
	row.add_child(_pct_label)
	_bar_track = ColorRect.new()
	_bar_track.color = Color(FrontendStyle.PAPER, 0.16)
	_bar_track.custom_minimum_size = Vector2(0, 1)
	_bar_track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar_track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bar_fill = ColorRect.new()
	_bar_fill.color = FrontendStyle.PAPER
	_bar_fill.anchor_bottom = 1.0
	_bar_track.add_child(_bar_fill)
	row.add_child(_bar_track)
	add_child(row)


# --- API ----------------------------------------------------------------------------

func fade_in(sec: float) -> Tween:
	modulate.a = 0.0
	var tw: Tween = create_tween()
	tw.tween_property(self, "modulate:a", 1.0, sec)
	return tw


func fade_out(sec: float) -> Tween:
	var tw: Tween = create_tween()
	tw.tween_property(self, "modulate:a", 0.0, sec).set_trans(Tween.TRANS_SINE)
	return tw


func set_progress(p: float) -> void:
	_progress_target = maxf(_progress_target, clampf(p, 0.0, 1.0))


func get_shown_progress() -> float:
	return _progress_shown


## Displayed progress: eases toward the target, never decreases, and creeps toward
## (target + 0.06) while waiting so a long world build still shows motion.
static func step_shown_progress(shown: float, target: float, delta: float) -> float:
	var goal: float = target if target >= 1.0 else minf(target + 0.06, 0.97)
	var rate: float = 3.0 if goal - shown > 0.08 else 0.6
	return maxf(shown, move_toward(shown, goal, maxf(goal - shown, 0.02) * rate * delta))


# --- Animation ----------------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	_progress_shown = step_shown_progress(_progress_shown, _progress_target, delta)
	_pct_label.text = "DEVELOPING THE RESERVE  ·  %d%%" % roundi(_progress_shown * 100.0)
	_bar_fill.size = Vector2(_bar_track.size.x * _progress_shown, 1.0)
	_plate_timer += delta
	if _plate_timer >= PLATE_HOLD_SEC:
		_plate_timer = 0.0
		_show_plate((_plate_index + 1) % _textures.size(), true)
	_strip.queue_redraw()


func _show_plate(idx: int, animate: bool) -> void:
	_plate_index = idx
	var meta: Dictionary = FrontendStyle.LOADING_PLATES[idx]
	var tip: String = FIELD_TIPS[(idx + int(Time.get_unix_time_from_system() / 60.0)) % FIELD_TIPS.size()]
	if not animate or AppConfig.reduced_motion:
		_apply_plate(idx, meta, tip)
		return
	var tw: Tween = create_tween()
	tw.tween_property(_print_card, "modulate:a", 0.0, 0.35)
	tw.parallel().tween_property(_info_box, "modulate:a", 0.0, 0.35)
	tw.tween_callback(_apply_plate.bind(idx, meta, tip))
	tw.tween_property(_print_card, "modulate:a", 1.0, 0.5)
	tw.parallel().tween_property(_print_card, "rotation_degrees", PRINT_TILT_DEG + (1.4 if idx % 2 == 0 else -0.6), 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_info_box, "modulate:a", 1.0, 0.5)


func _apply_plate(idx: int, meta: Dictionary, tip: String) -> void:
	_print_photo.texture = _textures[idx]
	_species_label.text = str(meta["species"])
	_latin_label.text = str(meta["latin"])
	_exif_label.text = str(meta["exif"])
	_tip_label.text = tip


## KODAK 400 strip: dark base, sprocket rows, frame numbers and edge codes; each frame
## develops from the brown of unexposed stock as progress passes it.
func _draw_strip() -> void:
	var w: float = _strip.size.x
	var h: float = _strip.size.y
	if w <= 0.0 or _strip_textures.is_empty():
		return
	var mono: Font = FrontendStyle.font(FrontendStyle.FONT_MONO)
	var ui: Font = FrontendStyle.font(FrontendStyle.FONT_UI_MEDIUM)
	var edge_ink := Color(0.86, 0.62, 0.3, 0.75)
	var hole_col := Color(0.22, 0.2, 0.17)
	_strip.draw_rect(Rect2(0.0, 0.0, w, h), Color(0.035, 0.03, 0.025))
	var band: float = h * 0.17
	var hx: float = 8.0
	while hx < w - 12.0:
		_strip.draw_rect(Rect2(hx, band * 0.3, 8.0, band * 0.42), hole_col, true)
		_strip.draw_rect(Rect2(hx, h - band * 0.72, 8.0, band * 0.42), hole_col, true)
		hx += 16.0
	var n: int = STRIP_FRAMES
	var gap: float = 8.0
	var fw: float = (w - 8.0 - gap * (n - 1)) / n
	var fh: float = h - band * 2.0
	var developed_frames: float = _progress_shown * n
	for i: int in range(n):
		var r := Rect2(4.0 + i * (fw + gap), band, fw, fh)
		var dev: float = clampf(developed_frames - i, 0.0, 1.0)
		var tex: Texture2D = _strip_textures[i]
		_strip.draw_rect(r, Color(0.3, 0.2, 0.12), true)
		if dev > 0.0:
			_strip.draw_texture_rect_region(tex, r, cover_region(tex.get_size(), r.size), Color(1, 1, 1, dev))
		_strip.draw_rect(r, Color(0.36, 0.22, 0.1, 0.45 * (1.0 - dev)), true)
		if i == clampi(int(developed_frames), 0, n - 1) and _progress_shown < 1.0:
			_strip.draw_rect(r.grow(2.0), Color(FrontendStyle.PRINT_STOCK, 0.55 + 0.25 * sin(_time * 3.0)), false, 1.5)
		var num: String = str(_strip_numbers[i])
		_strip.draw_string(mono, Vector2(r.position.x + 2.0, band * 0.95), num, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, edge_ink)
		_strip.draw_string(mono, Vector2(r.position.x + 2.0, h - 3.0), "%d  ▸%dA" % [_strip_numbers[i], _strip_numbers[i]], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, edge_ink)
		if i % 2 == 0:
			_strip.draw_string(ui, Vector2(r.position.x + fw * 0.5, band * 0.95), "KODAK 400", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, edge_ink)


## Centre-crop source region of `tex_size` that fills a `target` box without stretching.
static func cover_region(tex_size: Vector2, target: Vector2) -> Rect2:
	if tex_size.x <= 0.0 or target.y <= 0.0:
		return Rect2(Vector2.ZERO, tex_size)
	var ta: float = target.x / target.y
	var sa: float = tex_size.x / tex_size.y
	if sa > ta:
		var w: float = tex_size.y * ta
		return Rect2((tex_size.x - w) * 0.5, 0.0, w, tex_size.y)
	var hh: float = tex_size.x / ta
	return Rect2(0.0, (tex_size.y - hh) * 0.5, tex_size.x, hh)
