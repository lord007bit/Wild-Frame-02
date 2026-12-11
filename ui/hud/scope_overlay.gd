class_name ScopeOverlay
extends Control
## Eyepiece view for the fixed tower telescopes (`Signals.optics_view_changed`): black
## surround with a soft circular field stop, a fine reticle, and the magnification/exit
## hint. Drawn procedurally — no textures — so it scales to any resolution.

const FIELD_RADIUS_RATIO: float = 0.44
const EDGE_SOFT_PX: float = 28.0

var magnification: float = 1.0
var scope_label: String = ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	Signals.optics_view_changed.connect(_on_optics_view_changed)


func _exit_tree() -> void:
	if Signals.optics_view_changed.is_connected(_on_optics_view_changed):
		Signals.optics_view_changed.disconnect(_on_optics_view_changed)


func _on_optics_view_changed(is_active: bool, _scope_id: StringName, mag: float) -> void:
	visible = is_active
	magnification = mag
	queue_redraw()


func _draw() -> void:
	var c: Vector2 = size * 0.5
	var r: float = minf(size.x, size.y) * FIELD_RADIUS_RATIO
	var black := Color(0.0, 0.0, 0.0, 1.0)
	# Surround: four rects outside the circle's bounding square, then a polygon ring.
	draw_rect(Rect2(0.0, 0.0, size.x, maxf(c.y - r - EDGE_SOFT_PX, 0.0)), black)
	draw_rect(Rect2(0.0, c.y + r + EDGE_SOFT_PX, size.x, size.y), black)
	draw_rect(Rect2(0.0, 0.0, maxf(c.x - r - EDGE_SOFT_PX, 0.0), size.y), black)
	draw_rect(Rect2(c.x + r + EDGE_SOFT_PX, 0.0, size.x, size.y), black)
	var outer: float = r + EDGE_SOFT_PX * 1.5
	_draw_ring(c, r + EDGE_SOFT_PX, outer * 1.42, black, black)
	# Soft field-stop edge (vignette) from transparent to black.
	_draw_ring(c, r - EDGE_SOFT_PX * 0.5, r + EDGE_SOFT_PX, Color(0.0, 0.0, 0.0, 0.0), black)
	# Fine reticle.
	var line := Color(0.05, 0.05, 0.05, 0.75)
	draw_line(c + Vector2(-r * 0.92, 0.0), c + Vector2(-r * 0.08, 0.0), line, 1.4, true)
	draw_line(c + Vector2(r * 0.08, 0.0), c + Vector2(r * 0.92, 0.0), line, 1.4, true)
	draw_line(c + Vector2(0.0, -r * 0.92), c + Vector2(0.0, -r * 0.08), line, 1.4, true)
	draw_line(c + Vector2(0.0, r * 0.08), c + Vector2(0.0, r * 0.92), line, 1.4, true)
	var font: Font = get_theme_default_font()
	if font != null:
		var txt: String = "%.0f×  ·  wheel or + / − to zoom  ·  E to step back" % magnification
		var fs: int = 15
		var w: float = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, Vector2(c.x - w * 0.5, size.y - 28.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.85, 0.86, 0.84, 0.95))


func _draw_ring(c: Vector2, r_in: float, r_out: float, col_in: Color, col_out: Color) -> void:
	var seg: int = 72
	for i: int in range(seg):
		var a0: float = TAU * float(i) / float(seg)
		var a1: float = TAU * float(i + 1) / float(seg)
		var d0 := Vector2(cos(a0), sin(a0))
		var d1 := Vector2(cos(a1), sin(a1))
		var pts := PackedVector2Array([c + d0 * r_in, c + d1 * r_in, c + d1 * r_out, c + d0 * r_out])
		var cols := PackedColorArray([col_in, col_in, col_out, col_out])
		draw_polygon(pts, cols)
