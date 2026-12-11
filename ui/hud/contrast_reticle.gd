class_name ContrastReticle
extends Control
## Centre aim reticle that stays readable on sky, snow, foliage and at night: a bright
## core inside a dark outline (two-tone), drawn in `_draw` so it is crisp at any scale.
## When an interactable is focused it opens into a ring so the player sees `E` will act.

const OUTLINE_COLOR: Color = Color(0.03, 0.035, 0.03, 0.78)
const IDLE_CORE: Color = Color(0.96, 0.97, 0.95, 0.92)
const FOCUS_CORE: Color = Color(0.839, 0.604, 0.263, 1.0)

var core_color: Color = IDLE_CORE:
	set(value):
		core_color = value
		queue_redraw()
var is_focused: bool = false:
	set(value):
		if is_focused == value:
			return
		is_focused = value
		queue_redraw()

var _ui_scale: float = 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(32.0, 32.0)
	anchor_left = 0.5
	anchor_top = 0.5
	anchor_right = 0.5
	anchor_bottom = 0.5
	offset_left = -16.0
	offset_top = -16.0
	offset_right = 16.0
	offset_bottom = 16.0
	_ui_scale = clampf(float(DisplayServer.screen_get_scale()) if not AppConfig.headless_mode else 1.0, 1.0, 2.0)


func _draw() -> void:
	var c: Vector2 = size * 0.5
	var s: float = _ui_scale
	if is_focused:
		draw_arc(c, 7.5 * s, 0.0, TAU, 32, OUTLINE_COLOR, 4.0 * s, true)
		draw_arc(c, 7.5 * s, 0.0, TAU, 32, FOCUS_CORE, 2.0 * s, true)
		draw_circle(c, 2.2 * s, OUTLINE_COLOR)
		draw_circle(c, 1.3 * s, FOCUS_CORE)
	else:
		draw_circle(c, 3.4 * s, OUTLINE_COLOR)
		draw_circle(c, 2.0 * s, core_color)
