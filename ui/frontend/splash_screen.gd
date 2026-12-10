class_name SplashScreen
extends Control
## Splash (Stage 9, the author's custom design): a six-bladed iris opens over the
## dawn stag in time with a real shutter sound, then the shield logo, the WILD FRAME
## wordmark over a gold hairline, "A WILDLIFE PHOTOGRAPHY SIMULATION" and an
## "INITIALIZING WILDERNESS..." line whose gold underline fills as the splash plays.
## Any key / click skips once the iris has started. Emits `finished`.

signal finished

const TOTAL_SEC: float = 5.6

var _iris: TextureRect
var _iris_mat: ShaderMaterial
var _wordmark: VBoxContainer
var _init_fill: ColorRect
var _init_label: Label
var _done: bool = false
var _elapsed: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = FrontendStyle.INK
	add_child(FrontendStyle.full_rect(bg))
	_iris = FrontendStyle.plate(FrontendStyle.art("splash_stag_clean.jpg"))
	_iris_mat = FrontendStyle.shader_material("aperture_iris.gdshader")
	_iris.material = _iris_mat
	add_child(_iris)
	add_child(FrontendStyle.scrim(Color(FrontendStyle.INK, 0.0), Color(FrontendStyle.INK, 0.72), Vector2(0.5, 0.5), Vector2(0.5, 1.0)))
	add_child(FrontendStyle.grain_overlay(0.5, 0.045))
	_build_wordmark()
	_fit_iris()
	_play()


func _build_wordmark() -> void:
	_wordmark = VBoxContainer.new()
	_wordmark.alignment = BoxContainer.ALIGNMENT_CENTER
	_wordmark.add_theme_constant_override(&"separation", 10)
	_wordmark.anchor_left = 0.5
	_wordmark.anchor_right = 0.5
	_wordmark.anchor_top = 0.58
	_wordmark.anchor_bottom = 0.58
	_wordmark.offset_left = -300
	_wordmark.offset_right = 300
	_wordmark.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_wordmark.modulate.a = 0.0
	_wordmark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mark: TextureRect = FrontendStyle.logo(132.0)
	mark.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_wordmark.add_child(mark)
	var title: Label = FrontendStyle.wordmark(64, 4)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wordmark.add_child(title)
	var rule := ColorRect.new()
	rule.color = FrontendStyle.BRASS_DIM
	rule.custom_minimum_size = Vector2(520, 1)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_wordmark.add_child(rule)
	var sub: Label = FrontendStyle.label("A WILDLIFE PHOTOGRAPHY SIMULATION", FrontendStyle.FONT_UI_MEDIUM, 17, FrontendStyle.PAPER, 2)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wordmark.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 36)
	_wordmark.add_child(gap)
	_init_label = FrontendStyle.label("INITIALIZING WILDERNESS...", FrontendStyle.FONT_UI_MEDIUM, 15, FrontendStyle.PAPER_DIM, 2)
	_init_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wordmark.add_child(_init_label)
	var track := ColorRect.new()
	track.color = Color(FrontendStyle.PAPER, 0.14)
	track.custom_minimum_size = Vector2(320, 1)
	track.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_init_fill = ColorRect.new()
	_init_fill.color = FrontendStyle.BRASS
	_init_fill.anchor_bottom = 1.0
	track.add_child(_init_fill)
	_wordmark.add_child(track)
	add_child(_wordmark)


func _fit_iris() -> void:
	# Shader UVs follow texture pixels even when the plate is cover-cropped, so the iris
	# stays circular with the plate's own aspect (16:9).
	if _iris_mat != null:
		_iris_mat.set_shader_parameter(&"aspect", 1920.0 / 1080.0)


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
	tw.parallel().tween_property(_wordmark, "offset_top", 0.0, 0.9).from(16.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_method(_set_init_progress, 0.0, 1.0, 1.4).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(_finish)


func _set_aperture(v: float) -> void:
	_iris_mat.set_shader_parameter(&"aperture", v)


func _set_init_progress(v: float) -> void:
	var track: Control = _init_fill.get_parent() as Control
	_init_fill.size = Vector2(track.custom_minimum_size.x * v, 1.0)
	_init_label.text = "INITIALIZING WILDERNESS" + ".".repeat(1 + int(v * 9.0) % 3)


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
