class_name IntermissionScreen
extends Control
## Intermission / transition ("en route"). Covers the world while the cruiser drives:
## the dusk track plate pushes slowly forward as if travelling down it, and a paper topo
## card traces the route between the two landmarks over contour lines while the
## odometer and field clock roll. Emits `covered` once fully opaque (swap the world
## then) and `finished` after fading out. Skippable after `SKIP_AFTER_SEC`.

signal covered
signal finished

const FADE_IN_SEC: float = 0.6
const HOLD_SEC: float = 3.4
const FADE_OUT_SEC: float = 0.7
const SKIP_AFTER_SEC: float = 1.6

var info: Dictionary = {}

var _plate: TextureRect
var _card: PanelContainer
var _topo: Control
var _odo_label: Label
var _clock_label: Label
var _skip_hint: Control
var _route_t: float = 0.0
var _elapsed: float = 0.0
var _phase: int = 0 # 0 fade-in, 1 hold, 2 fade-out, 3 done
var _contours: Array[PackedVector2Array] = []
var _route: PackedVector2Array = PackedVector2Array()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	var bg := ColorRect.new()
	bg.color = FrontendStyle.INK
	add_child(FrontendStyle.full_rect(bg))
	_plate = FrontendStyle.plate(FrontendStyle.art("intermission_dusk_track.jpg"))
	add_child(_plate)
	add_child(FrontendStyle.scrim(Color(FrontendStyle.INK, 0.55), Color(FrontendStyle.INK, 0.0), Vector2(0.0, 0.0), Vector2(0.5, 0.6)))
	add_child(FrontendStyle.grain_overlay(0.5, 0.05))


func start(p_info: Dictionary) -> void:
	info = p_info
	_build_card()
	_build_skip_hint()
	_generate_topo(hash(str(info.get("to_name", "route"))))
	modulate.a = 0.0
	var tw: Tween = create_tween()
	tw.tween_property(self, "modulate:a", 1.0, FADE_IN_SEC).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void:
		_phase = 1
		covered.emit()
	)
	FrontendStyle.cue(&"map")


func _build_card() -> void:
	_card = PanelContainer.new()
	var sb: StyleBoxFlat = FrontendStyle.flat_box(FrontendStyle.PAPER, Color.TRANSPARENT, 0, 2)
	sb.set_content_margin_all(24)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 24
	sb.shadow_offset = Vector2(4, 10)
	_card.add_theme_stylebox_override(&"panel", sb)
	_card.material = FrontendStyle.shader_material("paper_panel.gdshader")
	_card.anchor_left = 0.065
	_card.anchor_top = 0.1
	_card.anchor_right = 0.065
	_card.anchor_bottom = 0.1
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override(&"separation", 6)
	_card.add_child(vb)
	vb.add_child(FrontendStyle.label("EN ROUTE  ·  SAFARI CRUISER", FrontendStyle.FONT_MONO, 10, FrontendStyle.INK_SOFT, 2))
	vb.add_child(FrontendStyle.label(str(info.get("from_name", "")), FrontendStyle.FONT_BODY_ITALIC, 15, FrontendStyle.INK_SOFT))
	vb.add_child(FrontendStyle.label(str(info.get("to_name", "")), FrontendStyle.FONT_DISPLAY, 32, FrontendStyle.INK))
	_topo = Control.new()
	_topo.custom_minimum_size = Vector2(400, 200)
	_topo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_topo.draw.connect(_draw_topo)
	vb.add_child(_topo)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 24)
	_odo_label = FrontendStyle.label("0.0 km", FrontendStyle.FONT_MONO, 13, FrontendStyle.INK)
	_clock_label = FrontendStyle.label("", FrontendStyle.FONT_MONO, 13, FrontendStyle.INK)
	row.add_child(_odo_label)
	row.add_child(_clock_label)
	var phase_l: Label = FrontendStyle.label(str(info.get("phase", "")).capitalize(), FrontendStyle.FONT_BODY_ITALIC, 13, Color(0.55, 0.36, 0.12))
	row.add_child(phase_l)
	vb.add_child(row)
	add_child(_card)


func _build_skip_hint() -> void:
	_skip_hint = FrontendStyle.key_hint("Any key", "Skip the drive")
	_skip_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_skip_hint.anchor_left = 0.065
	_skip_hint.offset_left = 0
	_skip_hint.offset_top = -56
	_skip_hint.offset_bottom = -32
	_skip_hint.offset_right = 300
	_skip_hint.modulate.a = 0.0
	add_child(_skip_hint)


## Deterministic contour rings + a meandering route for the topo card (unit space).
func _generate_topo(seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	_contours.clear()
	for hill: int in range(3):
		var c := Vector2(rng.randf_range(0.15, 0.85), rng.randf_range(0.2, 0.8))
		var ph: float = rng.randf() * TAU
		for ring: int in range(4):
			var pts := PackedVector2Array()
			var rad: float = 0.07 + ring * 0.065
			for k: int in range(49):
				var a: float = TAU * k / 48.0
				var wob: float = 1.0 + 0.18 * sin(a * 3.0 + ph + ring) + 0.08 * sin(a * 5.0 - ph)
				pts.append(c + Vector2(cos(a) * 1.6, sin(a)) * rad * wob)
			_contours.append(pts)
	_route = route_polyline(rng.randf() * TAU)


static func route_polyline(phase: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k: int in range(33):
		var t: float = k / 32.0
		pts.append(Vector2(lerpf(0.08, 0.92, t), 0.72 - 0.44 * t + 0.09 * sin(t * PI * 2.6 + phase)))
	return pts


func _draw_topo() -> void:
	var sz: Vector2 = _topo.size
	var ink_faint := Color(0.33, 0.29, 0.22, 0.28)
	for poly: PackedVector2Array in _contours:
		var scaled := PackedVector2Array()
		for p: Vector2 in poly:
			scaled.append(p * sz)
		_topo.draw_polyline(scaled, ink_faint, 1.0, true)
	var n: int = _route.size()
	var upto: int = clampi(int(ceil(_route_t * (n - 1))), 1, n - 1)
	for k: int in range(n - 1):
		if k % 2 == 1:
			continue
		var col: Color = Color(0.2, 0.18, 0.14, 0.35)
		_topo.draw_line(_route[k] * sz, _route[k + 1] * sz, col, 1.5, true)
	for k: int in range(upto):
		_topo.draw_line(_route[k] * sz, _route[k + 1] * sz, Color(0.62, 0.4, 0.13), 2.0, true)
	var f: float = _route_t * (n - 1)
	var i0: int = clampi(int(f), 0, n - 2)
	var head: Vector2 = _route[i0].lerp(_route[i0 + 1], f - i0) * sz
	_topo.draw_circle(_route[0] * sz, 4.0, FrontendStyle.INK)
	_topo.draw_arc(_route[n - 1] * sz, 6.0, 0.0, TAU, 24, FrontendStyle.INK, 1.5, true)
	_topo.draw_circle(head, 3.5, Color(0.62, 0.4, 0.13))


func _process(delta: float) -> void:
	_elapsed += delta
	var m: float = FrontendStyle.motion_scale()
	_plate.pivot_offset = size * Vector2(0.62, 0.55)
	_plate.scale = Vector2.ONE * (1.02 + 0.05 * clampf(_elapsed / (FADE_IN_SEC + HOLD_SEC), 0.0, 1.0) * m)
	if _phase == 1:
		_route_t = minf(_route_t + delta / HOLD_SEC, 1.0)
		_update_readouts()
		if _elapsed > SKIP_AFTER_SEC:
			_skip_hint.modulate.a = minf(_skip_hint.modulate.a + delta * 2.0, 1.0)
		if _route_t >= 1.0:
			_begin_fade_out()
	if _topo != null:
		_topo.queue_redraw()


func _update_readouts() -> void:
	var t: float = ease(_route_t, -1.8)
	_odo_label.text = "%.1f km" % (float(info.get("distance_km", 0.0)) * t)
	var start_h: float = float(info.get("start_hour", 0.0))
	var hrs: float = float(info.get("minutes", 0.0)) / 60.0 * t
	var h: float = fposmod(start_h + hrs, 24.0)
	_clock_label.text = "%02d:%02d" % [int(h), int(fposmod(h, 1.0) * 60.0)]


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
