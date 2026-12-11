class_name FrontendMain
extends Control
## Stage 8 front-end bootstrapper (main scene). Splash -> Title -> Main Menu with ink
## crossfades, the menu theme on the Music bus over a dawn-chorus bed on the Ambient
## bus, and the shared UI cue player.
## Returning from a game (`SceneDirector.skip_intro`) opens straight on the menu.
## `--smoke-boot` builds every front-end screen, then launches a new game through the
## real `SceneDirector` loading path; the game scene prints the clean-boot line.

const AMBIENT_BED: String = "res://audio/ambience/forest_dawn_bird_chorus_loop_48k.ogg"
const BED_VOLUME_DB: float = -19.0
const CROSSFADE_SEC: float = 0.55

var ui_audio: UiAudioController
var music: MusicController
var current_screen: Control
var _bed: AudioStreamPlayer
var _veil: ColorRect


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().paused = false
	if not AppConfig.headless_mode:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ui_audio = UiAudioController.new()
	ui_audio.name = "UiAudioController"
	add_child(ui_audio)
	music = MusicController.new(MusicController.MODE_FRONTEND)
	music.name = "MusicController"
	add_child(music)
	_start_bed()
	SceneDirector.loading_started.connect(_on_loading_started)
	_veil = ColorRect.new()
	_veil.color = Color(0.055, 0.075, 0.067)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.z_index = 10
	add_child(_veil)
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if OS.get_cmdline_user_args().has("--smoke-boot"):
		_smoke_boot()
		return
	if SceneDirector.skip_intro:
		SceneDirector.skip_intro = false
		show_menu()
	else:
		show_splash()


func _smoke_boot() -> void:
	for screen: Control in [SplashScreen.new(), TitleScreen.new(), MainMenuScreen.new()]:
		add_child(screen)
		screen.queue_free()
	print("[FrontendMain] splash/title/menu built; launching game through SceneDirector.")
	SceneDirector.start_game(&"new")


func show_splash() -> void:
	var s := SplashScreen.new()
	s.finished.connect(show_title)
	_swap_to(s)


func show_title() -> void:
	var t := TitleScreen.new()
	t.proceed.connect(show_menu)
	_swap_to(t)


func show_menu() -> void:
	_swap_to(MainMenuScreen.new())
	_show_graphics_notice(GraphicsSafety.consume_notice())


## One-time note after GraphicsSafety moved the game onto the safe (OpenGL) renderer.
func _show_graphics_notice(text: String) -> void:
	if text.is_empty():
		return
	var note: Label = FrontendStyle.label(text, FrontendStyle.FONT_BODY_ITALIC, 16, FrontendStyle.PAPER)
	note.name = "GraphicsNotice"
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.z_index = 20
	add_child(note)
	note.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	note.custom_minimum_size = Vector2(900.0, 0.0)
	note.position = Vector2((size.x - 900.0) * 0.5, size.y - 120.0)
	var tw: Tween = create_tween()
	tw.tween_interval(12.0)
	tw.tween_property(note, "modulate:a", 0.0, 1.5)
	tw.tween_callback(note.queue_free)


## Ink crossfade: veil up, replace the screen, veil down.
func _swap_to(next: Control) -> void:
	var tw: Tween = create_tween()
	if current_screen != null:
		tw.tween_property(_veil, "color:a", 1.0, CROSSFADE_SEC)
	else:
		_veil.color.a = 1.0
	tw.tween_callback(func() -> void:
		if current_screen != null:
			current_screen.queue_free()
		current_screen = next
		add_child(next)
		move_child(_veil, -1)
	)
	tw.tween_property(_veil, "color:a", 0.0, CROSSFADE_SEC * 1.2)


func _start_bed() -> void:
	var stream: AudioStream = null
	if ResourceLoader.exists(AMBIENT_BED):
		stream = load(AMBIENT_BED) as AudioStream
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	if stream == null:
		return
	_bed = AudioStreamPlayer.new()
	_bed.name = "FrontendAmbientBed"
	_bed.bus = &"Ambient"
	_bed.stream = stream
	_bed.volume_db = -48.0
	add_child(_bed)
	if not AppConfig.headless_mode:
		_bed.play()
		create_tween().tween_property(_bed, "volume_db", BED_VOLUME_DB, 3.0)


## Leaving for the reserve: the menu theme and the dawn bed fade under the loading screen.
func _on_loading_started(_mode: StringName) -> void:
	if music != null:
		music.fade_out(1.6)
	if _bed != null and is_inside_tree():
		create_tween().tween_property(_bed, "volume_db", -60.0, 1.6)


func _exit_tree() -> void:
	if SceneDirector.loading_started.is_connected(_on_loading_started):
		SceneDirector.loading_started.disconnect(_on_loading_started)
	if _bed != null:
		_bed.stop()
