class_name TitleScreen
extends Control
## Title / Start (Stage 9, the author's custom design): the misty moose lake drifts
## almost imperceptibly while viewfinder brackets hunt and lock onto the moose (gold
## on lock, with the focus-motor sound). Left column: live reserve facts, the shield
## logo, the WILD FRAME wordmark and "Every frame is earned." Any key proceeds.

signal proceed

const PLATE_SIZE := Vector2(1920.0, 1080.0)
## Moose head and forequarters in plate pixels (focus target for the brackets).
const SUBJECT_RECT := Rect2(1260.0, 360.0, 340.0, 330.0)

var _plate: TextureRect
var _reticle: Control
var _prompt: HBoxContainer
var _copy: VBoxContainer
var _drift: float = 0.0
var _lock_t: float = 0.0
var _locked: bool = false
var _elapsed: float = 0.0
var _leaving: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_plate = FrontendStyle.plate(FrontendStyle.art("title_moose_clean.jpg"))
	_plate.pivot_offset = size * 0.5
	add_child(_plate)
	add_child(FrontendStyle.scrim(Color(FrontendStyle.INK, 0.42), Color(FrontendStyle.INK, 0.0), Vector2(0.0, 0.5), Vector2(0.5, 0.5)))
	add_child(FrontendStyle.grain_overlay(0.3, 0.04))
	_reticle = Control.new()
	_reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reticle.draw.connect(_draw_reticle)
	add_child(FrontendStyle.full_rect(_reticle))
	_build_copy()
	_build_footer()
	resized.connect(func() -> void: _plate.pivot_offset = size * 0.5)
	_intro()


func _build_copy() -> void:
	_copy = VBoxContainer.new()
	_copy.add_theme_constant_override(&"separation", 14)
	_copy.anchor_left = 0.082
	_copy.anchor_top = 0.26
	_copy.anchor_right = 0.6
	_copy.anchor_bottom = 0.26
	_copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_copy.add_child(FrontendStyle.label(facts_line(FrontendStyle.reserve_facts()), FrontendStyle.FONT_MONO, 13, FrontendStyle.BRASS, 2))
	var mark: TextureRect = FrontendStyle.logo(76.0)
	mark.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_copy.add_child(mark)
	_copy.add_child(FrontendStyle.wordmark(84, 4))
	_copy.add_child(FrontendStyle.label("Every frame is earned.", FrontendStyle.FONT_BODY_ITALIC, 22, FrontendStyle.PAPER))
	_copy.modulate.a = 0.0
	add_child(_copy)


## "NORTHERN BOREAL RESERVE · 16.8 KM² · 18 SPECIES" from live layout + catalogue values.
static func facts_line(facts: Dictionary) -> String:
	return "NORTHERN BOREAL RESERVE  ·  %s KM²  ·  %d SPECIES" % [
		String.num(float(facts.get("area_km2", 0.0)), 1), int(facts.get("species", 0))]


func _build_footer() -> void:
	_prompt = HBoxContainer.new()
	_prompt.add_theme_constant_override(&"separation", 12)
	_prompt.anchor_left = 0.082
	_prompt.anchor_top = 0.86
	_prompt.anchor_right = 0.5
	_prompt.anchor_bottom = 0.86
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dot := ColorRect.new()
	dot.color = FrontendStyle.BRASS
	dot.custom_minimum_size = Vector2(6, 6)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_prompt.add_child(dot)
	_prompt.add_child(FrontendStyle.label("PRESS ANY KEY TO BEGIN", FrontendStyle.FONT_UI_MEDIUM, 15, FrontendStyle.PAPER, 2))
	_prompt.modulate.a = 0.0
	add_child(_prompt)
	var ver: Label = FrontendStyle.label("v%s" % AppConfig.PROJECT_VERSION, FrontendStyle.FONT_MONO, 11, Color(FrontendStyle.PAPER, 0.5))
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.offset_left = -240
	ver.offset_top = -40
	ver.offset_right = -32
	ver.offset_bottom = -24
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(ver)


func _intro() -> void:
	var tw: Tween = create_tween()
	tw.tween_property(_copy, "modulate:a", 1.0, 1.4).set_delay(0.3)
	tw.parallel().tween_property(_copy, "offset_top", 0.0, 1.4).from(12.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(0.3)
	tw.tween_property(_prompt, "modulate:a", 1.0, 0.8)


func _process(delta: float) -> void:
	_elapsed += delta
	var m: float = FrontendStyle.motion_scale()
	_drift += delta
	_plate.scale = Vector2.ONE * (1.035 + 0.015 * sin(_drift * 0.11) * m)
	_plate.position.x = 6.0 * sin(_drift * 0.07) * m
	if _elapsed > 1.2 and not _locked:
		_lock_t = minf(_lock_t + delta / 1.1, 1.0)
		if _lock_t >= 1.0:
			_locked = true
			FrontendStyle.cue(&"focus")
	if _elapsed > 2.4 and not _leaving:
		_prompt.modulate.a = 0.55 + 0.45 * (0.5 + 0.5 * cos(_elapsed * 2.2)) if m > 0.0 else 1.0
	_reticle.queue_redraw()


## Maps plate pixels to screen through the cover-crop and the drift transform.
func plate_to_screen(p: Vector2) -> Vector2:
	var s: float = maxf(size.x / PLATE_SIZE.x, size.y / PLATE_SIZE.y)
	var off: Vector2 = (size - PLATE_SIZE * s) * 0.5
	var local: Vector2 = off + p * s
	var pivot: Vector2 = size * 0.5
	return pivot + (local - pivot) * _plate.scale.x + Vector2(_plate.position.x, 0.0)


func _draw_reticle() -> void:
	if _elapsed < 1.2:
		return
	var a: Vector2 = plate_to_screen(SUBJECT_RECT.position)
	var b: Vector2 = plate_to_screen(SUBJECT_RECT.end)
	var t: float = ease(_lock_t, 0.35)
	# Hunt: the box starts 40% larger and wobbles, then contracts onto the subject.
	var grow: float = (1.0 - t) * 0.4 + sin(_elapsed * 19.0) * 0.015 * (1.0 - t)
	var c: Vector2 = (a + b) * 0.5
	var half: Vector2 = (b - a) * 0.5 * (1.0 + grow)
	var col: Color = FrontendStyle.BRASS if _locked else Color(FrontendStyle.PAPER, 0.7)
	col.a *= 1.0 if not _leaving else 0.0
	var arm: float = minf(half.x, half.y) * 0.2
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var corner: Vector2 = c + Vector2(half.x * sx, half.y * sy)
			_reticle.draw_line(corner, corner - Vector2(arm * sx, 0.0), col, 1.5, true)
			_reticle.draw_line(corner, corner - Vector2(0.0, arm * sy), col, 1.5, true)


func _unhandled_input(event: InputEvent) -> void:
	if _leaving or _elapsed < 0.4:
		return
	var go: bool = (event is InputEventKey and event.is_pressed() and not event.is_echo()) \
		or (event is InputEventMouseButton and event.is_pressed()) \
		or (event is InputEventJoypadButton and event.is_pressed())
	if go:
		get_viewport().set_input_as_handled()
		_leave()


func _leave() -> void:
	_leaving = true
	FrontendStyle.cue(&"shutter")
	proceed.emit()
