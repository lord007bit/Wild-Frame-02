class_name FrontendStyle
extends RefCounted
## Shared visual language for the Stage 8 front-end (`res://ui/frontend/`): field-journal
## paper, darkroom ink and a single brass accent. Newsreader for display, Lora for
## body, JetBrains Mono for camera-style data, Inter for small UI labels. 4 px grid,
## quiet chrome, no glow.

const INK := Color("#0E1311")
const INK_SOFT := Color(0.055, 0.075, 0.067, 0.78)
const PAPER := Color("#ECE6DA")
const PAPER_DIM := Color(0.925, 0.902, 0.855, 0.62)
const PAPER_FAINT := Color(0.925, 0.902, 0.855, 0.34)
const BRASS := Color("#D69A43")
const BRASS_DIM := Color(0.839, 0.604, 0.263, 0.55)
const RULE := Color(0.925, 0.902, 0.855, 0.18)
const DANGER := Color("#C8664B")

const FONT_DISPLAY: String = "res://ui/fonts/Newsreader-Regular.ttf"
const FONT_DISPLAY_MEDIUM: String = "res://ui/fonts/Newsreader-Medium.ttf"
const FONT_DISPLAY_ITALIC: String = "res://ui/fonts/Newsreader-Italic.ttf"
const FONT_BODY: String = "res://ui/fonts/Lora-Regular.ttf"
const FONT_BODY_ITALIC: String = "res://ui/fonts/Lora-Italic.ttf"
const FONT_BODY_SEMI: String = "res://ui/fonts/Lora-SemiBold.ttf"
const FONT_MONO: String = "res://ui/fonts/JetBrainsMono-Regular.ttf"
const FONT_UI: String = "res://ui/fonts/Inter-Regular.ttf"
const FONT_UI_MEDIUM: String = "res://ui/fonts/Inter-Medium.ttf"

const ART_DIR: String = "res://ui/frontend/art/"
const SHADER_DIR: String = "res://ui/frontend/shaders/"
const LOADING_PLATES: Array[Dictionary] = [
	{"file": "loading/roe_deer.jpg", "species": "Roe deer", "latin": "Capreolus capreolus", "exif": "600 mm  ·  f/5.6  ·  1/800 s  ·  ISO 1600"},
	{"file": "loading/kingfisher.jpg", "species": "Common kingfisher", "latin": "Alcedo atthis", "exif": "500 mm  ·  f/4  ·  1/3200 s  ·  ISO 800"},
	{"file": "loading/eagle_owl.jpg", "species": "Eurasian eagle-owl", "latin": "Bubo bubo", "exif": "400 mm  ·  f/2.8  ·  1/250 s  ·  ISO 6400"},
	{"file": "loading/red_squirrel.jpg", "species": "Red squirrel", "latin": "Sciurus vulgaris", "exif": "300 mm  ·  f/4  ·  1/1000 s  ·  ISO 1250"},
	{"file": "loading/lynx.jpg", "species": "Eurasian lynx", "latin": "Lynx lynx", "exif": "600 mm  ·  f/4  ·  1/500 s  ·  ISO 3200"},
	{"file": "loading/otter.jpg", "species": "Eurasian otter", "latin": "Lutra lutra", "exif": "400 mm  ·  f/5.6  ·  1/1600 s  ·  ISO 1000"},
]

static var _font_cache: Dictionary = {}


static func font(path: String) -> Font:
	if _font_cache.has(path):
		return _font_cache[path] as Font
	var f: Font = load(path) as Font
	_font_cache[path] = f
	return f


static func art(file_name: String) -> Texture2D:
	return load(ART_DIR + file_name) as Texture2D


static func shader_material(shader_file: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load(SHADER_DIR + shader_file) as Shader
	return mat


## Plain styled label. `tracking` adds letter spacing (small caps-style UI eyebrows).
static func label(text: String, font_path: String, size: int, color: Color, tracking: int = 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override(&"font", font(font_path))
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if tracking != 0:
		var fv := FontVariation.new()
		fv.base_font = font(font_path)
		fv.spacing_glyph = tracking
		l.add_theme_font_override(&"font", fv)
	return l


static func eyebrow(text: String, color: Color = PAPER_DIM) -> Label:
	return label(text.to_upper(), FONT_UI_MEDIUM, 11, color, 3)


static func flat_box(bg: Color, border: Color = Color.TRANSPARENT, border_w: int = 0, radius: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	return sb


static func empty_box() -> StyleBoxEmpty:
	return StyleBoxEmpty.new()


static func hrule(color: Color = RULE, height: int = 1) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.custom_minimum_size = Vector2(0, height)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func full_rect(c: Control) -> Control:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c


## Cover-fit photographic plate (keeps aspect, crops overflow), optionally slow Ken Burns.
static func plate(tex: Texture2D) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	full_rect(tr)
	return tr


static func grain_overlay(vignette: float = 0.42, grain: float = 0.05) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color.WHITE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat: ShaderMaterial = shader_material("film_grain.gdshader")
	mat.set_shader_parameter(&"vignette_amount", vignette)
	mat.set_shader_parameter(&"grain_amount", grain)
	r.material = mat
	full_rect(r)
	return r


## Linear gradient scrim used to seat type on photographs (direction in UV space).
static func scrim(from_color: Color, to_color: Color, from_uv: Vector2, to_uv: Vector2) -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, from_color)
	g.set_color(1, to_color)
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = from_uv
	gt.fill_to = to_uv
	gt.width = 256
	gt.height = 256
	var tr := TextureRect.new()
	tr.texture = gt
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	full_rect(tr)
	return tr


## Keycap glyph (e.g. "Esc", "Enter") in the house mono.
static func keycap(text: String) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb: StyleBoxFlat = flat_box(Color(0.925, 0.902, 0.855, 0.06), PAPER_FAINT, 1, 3)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 1
	sb.content_margin_bottom = 2
	pc.add_theme_stylebox_override(&"panel", sb)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(label(text, FONT_MONO, 11, PAPER_DIM))
	return pc


static func key_hint(key_text: String, action_text: String) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override(&"separation", 8)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(keycap(key_text))
	hb.add_child(label(action_text, FONT_UI, 12, PAPER_DIM))
	return hb


## Compact action button. `kind`: &"primary" (brass fill), &"quiet" (outlined), &"danger".
static func action_button(text: String, kind: StringName = &"quiet") -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override(&"font", font(FONT_UI_MEDIUM))
	b.add_theme_font_size_override(&"font_size", 13)
	var base: Color = BRASS if kind == &"primary" else (DANGER if kind == &"danger" else PAPER_FAINT)
	var fill: Color = Color(base, 0.92) if kind == &"primary" else Color(base, 0.0)
	var fg: Color = INK if kind == &"primary" else (DANGER if kind == &"danger" else PAPER)
	var states: Dictionary = {
		&"normal": flat_box(fill, base, 1, 2),
		&"hover": flat_box(Color(base, 1.0) if kind == &"primary" else Color(base, 0.14), base, 1, 2),
		&"pressed": flat_box(Color(base, 0.75), base, 1, 2),
		&"focus": flat_box(Color.TRANSPARENT, BRASS, 1, 2),
		&"disabled": flat_box(Color.TRANSPARENT, Color(PAPER, 0.12), 1, 2),
	}
	for st_v: Variant in states.keys():
		var sb: StyleBoxFlat = states[st_v] as StyleBoxFlat
		sb.content_margin_left = 16
		sb.content_margin_right = 16
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8
		b.add_theme_stylebox_override(st_v as StringName, sb)
	b.add_theme_color_override(&"font_color", fg)
	b.add_theme_color_override(&"font_hover_color", INK if kind == &"primary" else (DANGER if kind == &"danger" else BRASS))
	b.add_theme_color_override(&"font_focus_color", fg)
	b.add_theme_color_override(&"font_pressed_color", INK if kind == &"primary" else PAPER)
	b.add_theme_color_override(&"font_disabled_color", PAPER_FAINT)
	b.mouse_entered.connect(cue.bind(&"tick"))
	b.pressed.connect(cue.bind(&"tab"))
	return b


static func motion_scale() -> float:
	return 0.0 if AppConfig.reduced_motion else 1.0


static func cue(cue_id: StringName) -> void:
	Signals.ui_feedback_requested.emit(cue_id)
