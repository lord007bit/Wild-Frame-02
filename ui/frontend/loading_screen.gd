class_name LoadingScreen
extends Control
## Loading / preloader ("the darkroom"). A tilted paper print of a reserve plate with
## its species, Latin name and exposure data; a field tip that teaches a real mechanic;
## and a 35 mm film strip whose six frames develop from black as the world loads, with
## the current frame bracketed in brass. Progress never runs backwards and creeps
## gently while the world finishes building, so the screen never looks frozen.

const PLATE_HOLD_SEC: float = 4.6
const FIELD_TIPS: Array[String] = [
	"Wind carries your scent. Work towards animals with the breeze in your face: the HUD compass shows where it blows from.",
	"Hold Alt for careful steps and C to crouch. Most species hear you long before they see you.",
	"Hold Ctrl to steady your breath before the shutter. Long lenses forgive nothing.",
	"Dawn and dusk light is worth stars. Rest with F6 to wait for the golden hour.",
	"B raises the binoculars: an identified species is logged in the field guide even if you never get the shot.",
	"Tracks, scat and feeding signs are clues. Follow them and something is usually at the end.",
	"The cruiser can take you along any route you've discovered, or you can take the wheel and drive yourself (E at the driver's door).",
	"A pop-up blind (P) and a wildlife call (K) bring shy animals within range. Use them sparingly.",
	"Some meetings only happen in certain light and weather. Keep the journal open (J) and return when the conditions change.",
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
var _bar_fill: ColorRect
var _textures: Array[Texture2D] = []
var _time: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	var bg := ColorRect.new()
	bg.color = Color(0.043, 0.055, 0.05)
	add_child(FrontendStyle.full_rect(bg))
	for p: Dictionary in FrontendStyle.LOADING_PLATES:
		_textures.append(FrontendStyle.art(str(p["file"])))
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_plate_index = rng.randi_range(0, _textures.size() - 1)
	_build_print()
	_build_info()
	_build_strip()
	add_child(FrontendStyle.grain_overlay(0.55, 0.05))
	_show_plate(_plate_index, false)


func _build_print() -> void:
	_print_card = PanelContainer.new()
	var sb: StyleBoxFlat = FrontendStyle.flat_box(FrontendStyle.PAPER, Color.TRANSPARENT, 0, 1)
	sb.set_content_margin_all(14)
	sb.content_margin_bottom = 40
	sb.shadow_color = Color(0, 0, 0, 0.55)
	sb.shadow_size = 28
	sb.shadow_offset = Vector2(6, 12)
	_print_card.add_theme_stylebox_override(&"panel", sb)
	_print_card.anchor_left = 0.1
	_print_card.anchor_top = 0.14
	_print_card.anchor_right = 0.1
	_print_card.anchor_bottom = 0.14
	_print_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_print_photo = TextureRect.new()
	_print_photo.custom_minimum_size = Vector2(560, 420)
	_print_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_print_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_print_card.add_child(_print_photo)
	_print_card.pivot_offset = Vector2(294, 237)
	_print_card.rotation_degrees = -2.4
	add_child(_print_card)


func _build_info() -> void:
	_info_box = VBoxContainer.new()
	_info_box.add_theme_constant_override(&"separation", 6)
	_info_box.anchor_left = 0.58
	_info_box.anchor_right = 0.92
	_info_box.anchor_top = 0.22
	_info_box.anchor_bottom = 0.22
	_info_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info_box.add_child(FrontendStyle.eyebrow("Developing the reserve", FrontendStyle.BRASS))
	_species_label = FrontendStyle.label("", FrontendStyle.FONT_DISPLAY, 46, FrontendStyle.PAPER)
	_info_box.add_child(_species_label)
	_latin_label = FrontendStyle.label("", FrontendStyle.FONT_BODY_ITALIC, 17, FrontendStyle.PAPER_DIM)
	_info_box.add_child(_latin_label)
	_exif_label = FrontendStyle.label("", FrontendStyle.FONT_MONO, 11, FrontendStyle.PAPER_FAINT, 1)
	_info_box.add_child(_exif_label)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 24)
	_info_box.add_child(gap)
	_info_box.add_child(FrontendStyle.hrule())
	var tip_head: Label = FrontendStyle.label("Field note", FrontendStyle.FONT_BODY_ITALIC, 14, FrontendStyle.BRASS)
	_info_box.add_child(tip_head)
	_tip_label = FrontendStyle.label("", FrontendStyle.FONT_BODY, 17, FrontendStyle.PAPER)
	_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_label.custom_minimum_size = Vector2(360, 0)
	_info_box.add_child(_tip_label)
	add_child(_info_box)


func _build_strip() -> void:
	_strip = Control.new()
	_strip.anchor_left = 0.0
	_strip.anchor_right = 1.0
	_strip.anchor_top = 1.0
	_strip.anchor_bottom = 1.0
	_strip.offset_top = -196
	_strip.offset_bottom = -76
	_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip.draw.connect(_draw_strip)
	add_child(_strip)
	var row := HBoxContainer.new()
	row.anchor_left = 0.1
	row.anchor_right = 0.9
	row.anchor_top = 1.0
	row.anchor_bottom = 1.0
	row.offset_top = -56
	row.offset_bottom = -36
	row.add_theme_constant_override(&"separation", 16)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pct_label = FrontendStyle.label("DEVELOPING  0%", FrontendStyle.FONT_MONO, 11, FrontendStyle.PAPER_DIM, 2)
	_pct_label.custom_minimum_size = Vector2(180, 0)
	row.add_child(_pct_label)
	var track := ColorRect.new()
	track.color = Color(FrontendStyle.PAPER, 0.12)
	track.custom_minimum_size = Vector2(0, 1)
	track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bar_fill = ColorRect.new()
	_bar_fill.color = FrontendStyle.BRASS
	_bar_fill.anchor_bottom = 1.0
	track.add_child(_bar_fill)
	row.add_child(track)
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
	_pct_label.text = "DEVELOPING  %d%%" % roundi(_progress_shown * 100.0)
	var track: Control = _bar_fill.get_parent() as Control
	_bar_fill.size = Vector2(track.size.x * _progress_shown, 1.0)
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
	tw.parallel().tween_property(_print_card, "rotation_degrees", -2.4 + (1.6 if idx % 2 == 0 else -0.8), 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_info_box, "modulate:a", 1.0, 0.5)


func _apply_plate(idx: int, meta: Dictionary, tip: String) -> void:
	_print_photo.texture = _textures[idx]
	_species_label.text = str(meta["species"])
	_latin_label.text = str(meta["latin"])
	_exif_label.text = str(meta["exif"])
	_tip_label.text = tip


func _draw_strip() -> void:
	var w: float = _strip.size.x
	var h: float = _strip.size.y
	if w <= 0.0:
		return
	var x0: float = w * 0.1
	var x1: float = w * 0.9
	_strip.draw_rect(Rect2(x0 - 24.0, 0.0, (x1 - x0) + 48.0, h), Color(0.02, 0.025, 0.022))
	# Sprocket holes along both edges.
	var hole_step: float = 22.0
	var hx: float = x0 - 16.0
	while hx < x1 + 16.0:
		_strip.draw_rect(Rect2(hx, 6.0, 10.0, 7.0), Color(0.16, 0.17, 0.16), true)
		_strip.draw_rect(Rect2(hx, h - 13.0, 10.0, 7.0), Color(0.16, 0.17, 0.16), true)
		hx += hole_step
	var n: int = _textures.size()
	var gap: float = 12.0
	var fw: float = ((x1 - x0) - gap * (n - 1)) / n
	var fh: float = h - 48.0
	for i: int in range(n):
		var r := Rect2(x0 + i * (fw + gap), 20.0, fw, fh)
		var developed: float = clampf(_progress_shown * n - i, 0.0, 1.0)
		_strip.draw_texture_rect_region(_textures[i], r, cover_region(_textures[i].get_size(), r.size), Color(1, 1, 1, 0.08 + 0.92 * developed))
		_strip.draw_rect(r, Color(0.43, 0.25, 0.1, 0.35 * (1.0 - developed)), true)
		if i == _plate_index:
			_strip.draw_rect(r.grow(3.0), FrontendStyle.BRASS, false, 1.0)
		_strip.draw_string(FrontendStyle.font(FrontendStyle.FONT_MONO), Vector2(r.position.x, h - 17.0), "%02dA" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.84, 0.6, 0.26, 0.6))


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
