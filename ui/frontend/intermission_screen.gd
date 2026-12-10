class_name IntermissionScreen
extends Control
## Intermission / transition (Stage 9, the author's custom design). Covers the world
## while the cruiser drives: the misty heath track at sunset pushes slowly forward as
## if travelling down it. Centred on the sky, inside thin corner brackets: the shield
## logo, WILD FRAME, a leaf-sprig divider, "THE WILDERNESS AWAITS" and "Every
## encounter tells a story.", then three dots. Under the brackets a quiet trip line
## (from → to · odometer · field clock) traces the route as it rolls. Footer:
## "EN ROUTE TO <DESTINATION> • PRESS ANY KEY TO CONTINUE". Emits `covered` once fully
## opaque (swap the world then) and `finished` after fading out. Skippable after
## `SKIP_AFTER_SEC`.

signal covered
signal finished

const FADE_IN_SEC: float = 0.6
const HOLD_SEC: float = 3.4
const FADE_OUT_SEC: float = 0.7
const SKIP_AFTER_SEC: float = 1.6
## Bracketed title block in 1920×1080 design space (centre x, top y, width, height).
const BLOCK_RECT := Rect2(650.0, 152.0, 620.0, 336.0)

var info: Dictionary = {}

var _plate: TextureRect
var _deco: Control
var _block: VBoxContainer
var _trip_label: Label
var _footer: Label
var _route_t: float = 0.0
var _elapsed: float = 0.0
var _phase: int = 0 # 0 fade-in, 1 hold, 2 fade-out, 3 done
var _route: PackedVector2Array = PackedVector2Array()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	var bg := ColorRect.new()
	bg.color = FrontendStyle.INK
	add_child(FrontendStyle.full_rect(bg))
	_plate = FrontendStyle.plate(FrontendStyle.art("intermission_heath_clean.jpg"))
	add_child(_plate)
	add_child(FrontendStyle.scrim(Color(FrontendStyle.INK, 0.35), Color(FrontendStyle.INK, 0.0), Vector2(0.5, 0.0), Vector2(0.5, 0.5)))
	add_child(FrontendStyle.scrim(Color(FrontendStyle.INK, 0.0), Color(FrontendStyle.INK, 0.5), Vector2(0.5, 0.75), Vector2(0.5, 1.0)))
	add_child(FrontendStyle.grain_overlay(0.45, 0.04))


func start(p_info: Dictionary) -> void:
	info = p_info
	_route = route_polyline(float(absi(hash(str(info.get("to_name", "route")))) % 628) / 100.0)
	_build_block()
	_build_footer()
	modulate.a = 0.0
	var tw: Tween = create_tween()
	tw.tween_property(self, "modulate:a", 1.0, FADE_IN_SEC).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void:
		_phase = 1
		covered.emit()
	)
	FrontendStyle.cue(&"map")


## Block positions are fractions of the 1920×1080 design so it scales with the window.
func _build_block() -> void:
	_deco = Control.new()
	_deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_deco.draw.connect(_draw_deco)
	add_child(FrontendStyle.full_rect(_deco))
	_block = VBoxContainer.new()
	_block.alignment = BoxContainer.ALIGNMENT_BEGIN
	_block.add_theme_constant_override(&"separation", 0)
	_block.anchor_left = BLOCK_RECT.position.x / 1920.0
	_block.anchor_right = BLOCK_RECT.end.x / 1920.0
	_block.anchor_top = (BLOCK_RECT.position.y - 76.0) / 1080.0
	_block.anchor_bottom = BLOCK_RECT.end.y / 1080.0
	_block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_block)
	var mark: TextureRect = FrontendStyle.logo(124.0)
	mark.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_block.add_child(mark)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	_block.add_child(gap)
	_block.add_child(_centered(FrontendStyle.wordmark(64, 2)))
	var divider := Control.new()
	divider.custom_minimum_size = Vector2(0, 44)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	divider.draw.connect(_draw_divider.bind(divider))
	_block.add_child(divider)
	_block.add_child(_centered(FrontendStyle.label("THE WILDERNESS AWAITS", FrontendStyle.FONT_DISPLAY_MEDIUM, 36, FrontendStyle.PAPER, 1)))
	_block.add_child(_centered(FrontendStyle.label("Every encounter tells a story.", FrontendStyle.FONT_BODY_ITALIC, 22, FrontendStyle.PAPER)))
	var dots := Control.new()
	dots.custom_minimum_size = Vector2(0, 30)
	dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dots.draw.connect(func() -> void:
		var c: Vector2 = Vector2(dots.size.x * 0.5, 16.0)
		for k: int in range(-1, 2):
			var pulse: float = 0.55 + 0.45 * sin(_elapsed * 2.4 - k * 0.9) * FrontendStyle.motion_scale()
			dots.draw_circle(c + Vector2(k * 12.0, 0.0), 2.6 if k == 0 else 2.0, Color(FrontendStyle.PAPER, pulse))
	)
	_block.add_child(dots)
	_trip_label = _centered(FrontendStyle.label("", FrontendStyle.FONT_MONO, 13, FrontendStyle.PAPER_DIM, 1))
	_block.add_child(_trip_label)
	_update_readouts()


func _centered(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _build_footer() -> void:
	var dest: String = str(info.get("to_name", "")).to_upper()
	var lead: String = ("EN ROUTE TO %s" % dest) if dest != "" else "EN ROUTE"
	_footer = FrontendStyle.label("%s  •  PRESS ANY KEY TO CONTINUE" % lead, FrontendStyle.FONT_UI, 17, FrontendStyle.PAPER, 1)
	_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_footer.offset_top = -82
	_footer.offset_bottom = -54
	_footer.modulate.a = 0.0
	add_child(_footer)


## Thin corner brackets around the title block plus the route trace under them.
func _draw_deco() -> void:
	var k: Vector2 = size / Vector2(1920.0, 1080.0)
	var r := Rect2(BLOCK_RECT.position * k, BLOCK_RECT.size * k)
	var col := Color(FrontendStyle.PAPER, 0.55)
	var arm: float = 84.0 * k.x
	var inset: float = 10.0 * k.x
	for corner: Vector2 in [r.position, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.end]:
		var sx: float = 1.0 if corner.x < r.get_center().x else -1.0
		var sy: float = 1.0 if corner.y < r.get_center().y else -1.0
		_deco.draw_line(corner, corner + Vector2(arm * sx, 0.0), col, 1.5, true)
		_deco.draw_line(corner, corner + Vector2(0.0, arm * 0.9 * sy), col, 1.5, true)
		var c2: Vector2 = corner + Vector2(inset * sx, inset * sy)
		_deco.draw_line(c2, c2 + Vector2(arm * 0.6 * sx, 0.0), Color(col, 0.35), 1.0, true)
		_deco.draw_line(c2, c2 + Vector2(0.0, arm * 0.55 * sy), Color(col, 0.35), 1.0, true)
	if _route.size() < 2:
		return
	var box := Rect2(Vector2(r.get_center().x - 120.0 * k.x, r.end.y + 26.0 * k.y), Vector2(240.0, 34.0) * k)
	var n: int = _route.size()
	for i: int in range(0, n - 1, 2):
		_deco.draw_line(box.position + _route[i] * box.size, box.position + _route[i + 1] * box.size, Color(FrontendStyle.PAPER, 0.3), 1.0, true)
	var f: float = _route_t * (n - 1)
	var upto: int = clampi(int(f), 0, n - 2)
	for i: int in range(upto + 1):
		var b: Vector2 = _route[i + 1] if i < upto else _route[i].lerp(_route[i + 1], f - upto)
		_deco.draw_line(box.position + _route[i] * box.size, box.position + b * box.size, FrontendStyle.BRASS, 1.6, true)
	var head: Vector2 = _route[upto].lerp(_route[upto + 1], f - upto)
	_deco.draw_circle(box.position + _route[0] * box.size, 2.5, FrontendStyle.PAPER)
	_deco.draw_arc(box.position + _route[n - 1] * box.size, 4.0, 0.0, TAU, 20, FrontendStyle.PAPER, 1.2, true)
	_deco.draw_circle(box.position + head * box.size, 3.0, FrontendStyle.BRASS)


## Leaf-sprig divider: hairlines either side of two mirrored sprigs.
func _draw_divider(c: Control) -> void:
	var mid := Vector2(c.size.x * 0.5, c.size.y * 0.5)
	var col := Color(FrontendStyle.BRASS, 0.9)
	var line_col := Color(FrontendStyle.PAPER, 0.4)
	c.draw_line(mid + Vector2(-190, 0), mid + Vector2(-92, 0), line_col, 1.0, true)
	c.draw_line(mid + Vector2(92, 0), mid + Vector2(190, 0), line_col, 1.0, true)
	for side: float in [-1.0, 1.0]:
		var stem := PackedVector2Array()
		for i: int in range(13):
			var t: float = i / 12.0
			stem.append(mid + Vector2(side * (6.0 + 74.0 * t), -6.0 * sin(t * PI) + 2.0 * t))
		c.draw_polyline(stem, col, 1.2, true)
		for j: int in range(5):
			var t2: float = 0.2 + j * 0.17
			var base: Vector2 = mid + Vector2(side * (6.0 + 74.0 * t2), -6.0 * sin(t2 * PI) + 2.0 * t2)
			for up: float in [-1.0, 1.0]:
				_draw_leaf(c, base, Vector2(side * 7.0, up * 6.0), col)
		_draw_leaf(c, mid + Vector2(side * 80.0, 2.0), Vector2(side * 9.0, 0.0), col)
	c.draw_circle(mid, 2.0, col)


func _draw_leaf(c: Control, base: Vector2, dir: Vector2, col: Color) -> void:
	var tip: Vector2 = base + dir
	var n: Vector2 = Vector2(-dir.y, dir.x).normalized() * dir.length() * 0.28
	var pts := PackedVector2Array([base, base + dir * 0.5 + n, tip, base + dir * 0.5 - n, base])
	c.draw_polyline(pts, col, 1.0, true)


static func route_polyline(phase: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k: int in range(33):
		var t: float = k / 32.0
		pts.append(Vector2(lerpf(0.04, 0.96, t), 0.5 + 0.32 * sin(t * PI * 2.6 + phase)))
	return pts


func _process(delta: float) -> void:
	_elapsed += delta
	var m: float = FrontendStyle.motion_scale()
	_plate.pivot_offset = size * Vector2(0.62, 0.62)
	_plate.scale = Vector2.ONE * (1.02 + 0.05 * clampf(_elapsed / (FADE_IN_SEC + HOLD_SEC), 0.0, 1.0) * m)
	if _phase == 1:
		_route_t = minf(_route_t + delta / HOLD_SEC, 1.0)
		_update_readouts()
		if _elapsed > SKIP_AFTER_SEC and _footer != null:
			_footer.modulate.a = minf(_footer.modulate.a + delta * 2.0, 1.0)
		if _route_t >= 1.0:
			_begin_fade_out()
	if _deco != null:
		_deco.queue_redraw()
	if _block != null:
		for ch: Node in _block.get_children():
			if ch is Control and not (ch is Label) and not (ch is TextureRect):
				(ch as Control).queue_redraw()


func _update_readouts() -> void:
	if _trip_label == null:
		return
	var t: float = ease(_route_t, -1.8)
	var start_h: float = float(info.get("start_hour", 0.0))
	var hrs: float = float(info.get("minutes", 0.0)) / 60.0 * t
	var h: float = fposmod(start_h + hrs, 24.0)
	var parts: Array[String] = []
	var from_n: String = str(info.get("from_name", ""))
	var to_n: String = str(info.get("to_name", ""))
	if from_n != "" or to_n != "":
		parts.append("%s  →  %s" % [from_n.to_upper(), to_n.to_upper()])
	parts.append("%.1f KM" % (float(info.get("distance_km", 0.0)) * t))
	parts.append("%02d:%02d" % [int(h), int(fposmod(h, 1.0) * 60.0)])
	_trip_label.text = "  ·  ".join(parts)


func _unhandled_input(event: InputEvent) -> void:
	var press: bool = (event is InputEventKey and event.is_pressed() and not event.is_echo()) \
		or (event is InputEventMouseButton and event.is_pressed()) \
		or (event is InputEventJoypadButton and event.is_pressed())
	if not press:
		return
	get_viewport().set_input_as_handled()
	if _phase == 1 and _elapsed > SKIP_AFTER_SEC:
		_route_t = 1.0
		_update_readouts()
		_begin_fade_out()


func _begin_fade_out() -> void:
	if _phase >= 2:
		return
	_phase = 2
	var tw: Tween = create_tween()
	tw.tween_interval(0.45)
	tw.tween_property(self, "modulate:a", 0.0, FADE_OUT_SEC).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void:
		_phase = 3
		finished.emit()
	)
