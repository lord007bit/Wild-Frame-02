class_name AfBracketReticle
extends Control
## Viewfinder AF brackets that stay readable on sky, foliage and at night (playtest #13):
## four corner brackets and a centre point, each a bright core over a dark outline, drawn
## in `_draw`. The old single-colour amber SVG disappeared against bright or busy scenes.

const OUTLINE_COLOR: Color = Color(0.02, 0.025, 0.02, 0.8)

var core_color: Color = Color(0.839, 0.604, 0.263, 1.0):
	set(value):
		if core_color == value:
			return
		core_color = value
		queue_redraw()
var locked: bool = false:
	set(value):
		if locked == value:
			return
		locked = value
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var half: Vector2 = size * 0.5
	var c: Vector2 = half
	# Locked focus pulls the brackets in a little, like a real AF point confirming.
	var r: float = minf(half.x, half.y) * (0.82 if locked else 1.0)
	var arm: float = r * 0.42
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var corner: Vector2 = c + Vector2(sx * r, sy * r)
			var pts := PackedVector2Array([
				corner + Vector2(0.0, -sy * arm), corner, corner + Vector2(-sx * arm, 0.0)
			])
			draw_polyline(pts, OUTLINE_COLOR, 4.5, true)
			draw_polyline(pts, core_color, 2.0, true)
	draw_circle(c, 2.6, OUTLINE_COLOR)
	draw_circle(c, 1.5, core_color)
