class_name SplashScreen
extends Control
## Splash: a six-bladed iris opens over the dawn stag in time with a real shutter
## sound, the autofocus motor whirs, and the wordmark is set in quietly beneath a brass
## hairline. Any key / click skips once the iris has started. Emits `finished`.

signal finished

const TOTAL_SEC: float = 5.6

var _iris: TextureRect
var _iris_mat: ShaderMaterial
var _wordmark: VBoxContainer
var _done: bool = false
var _elapsed: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = FrontendStyle.INK
	add_child(FrontendStyle.full_rect(bg))
	_iris = FrontendStyle.plate(FrontendStyle.art("splash_stag.jpg"))
	_iris_mat = FrontendStyle.shader_material("aperture_iris.gdshader")
	_iris.material = _iris_mat
	add_child(_iris)
	add_child(FrontendStyle.scrim(Color(FrontendStyle.INK, 0.0), Color(FrontendStyle.INK, 0.86), Vector2(0.5, 0.55), Vector2(0.5, 1.0)))
	add_child(FrontendStyle.grain_overlay(0.5, 0.045))
	_build_wordmark()
	_fit_iris()
	_play()


func _build_wordmark() -> void:
	_wordmark = VBoxContainer.new()
	_wordmark.alignment = BoxContainer.ALIGNMENT_CENTER
	_wordmark.add_theme_constant_override(&"separation", 12)
	_wordmark.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_wordmark.offset_top = -168
	_wordmark.offset_bottom = -72
	_wordmark.offset_left = -320
	_wordmark.offset_right = 320
	_wordmark.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_wordmark.modulate.a = 0.0
	_wordmark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title: Label = FrontendStyle.label("WILD FRAME", FrontendStyle.FONT_DISPLAY, 34, FrontendStyle.PAPER, 14)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wordmark.add_child(title)
	var rule := ColorRect.new()
	rule.color = FrontendStyle.BRASS
	rule.custom_minimum_size = Vector2(48, 1)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_wordmark.add_child(rule)
	var sub: Label = FrontendStyle.label("A field photography game", FrontendStyle.FONT_BODY_ITALIC, 15, FrontendStyle.PAPER_DIM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wordmark.add_child(sub)
	add_child(_wordmark)


func _fit_iris() -> void:
	# Shader UVs follow texture pixels even when the plate is cover-cropped, so the iris
	# stays circular with the plate's own aspect (3:2).
	if _iris_mat != null:
		_iris_mat.set_shader_parameter(&"aspect", 1920.0 / 1280.0)


func _play() -> void:
	var m: float = FrontendStyle.motion_scale()
	var tw: Tween = create_tween()
	tw.tween_interval(0.45)
	tw.tween_callback(FrontendStyle.cue.bind(&"focus"))
	tw.tween_interval(0.35)
	tw.tween_callback(FrontendStyle.cue.bind(&"shutter"))
	tw.tween_method(_set_aperture, 0.0, 1.0, 1.5 if m > 0.0 else 0.25).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(_set_rotation, -0.5, 0.0, 1.5 if m > 0.0 else 0.25).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(_wordmark, "modulate:a", 1.0, 0.9)
	tw.parallel().tween_property(_wordmark, "offset_top", -176.0, 0.9).from(-160.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.4)
	tw.tween_callback(_finish)


func _set_aperture(v: float) -> void:
	_iris_mat.set_shader_parameter(&"aperture", v)


func _set_rotation(v: float) -> void:
	_iris_mat.set_shader_parameter(&"rotation", v)


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed > TOTAL_SEC + 2.0:
		_finish()


func _unhandled_input(event: InputEvent) -> void:
	if _elapsed < 0.6:
		return
	var skip: bool = (event is InputEventKey and event.is_pressed() and not event.is_echo()) \
		or (event is InputEventMouseButton and event.is_pressed()) \
		or (event is InputEventJoypadButton and event.is_pressed())
	if skip:
		get_viewport().set_input_as_handled()
		_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	finished.emit()
