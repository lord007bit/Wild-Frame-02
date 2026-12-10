class_name MusicController
extends Node
## Score playback on the `&"Music"` bus (`res://audio/`, Stage 9).
## Front-end mode loops the cabin theme under the menus. Game mode stays quiet
## except for two moments: the dawn woodland cue when the clock enters dawn, and
## the rare-sighting stinger when a rare encounter begins (it ducks the dawn cue).

const MUSIC_BUS: StringName = &"Music"
const MENU_THEME_PATH: String = "res://audio/music/music_cabin_field_retreat.ogg"
const DAWN_CUE_PATH: String = "res://audio/music/music_dawn_woodland.ogg"
const RARE_STINGER_PATH: String = "res://audio/music/music_rare_sighting.ogg"

const MODE_FRONTEND: StringName = &"frontend"
const MODE_GAME: StringName = &"game"

const MENU_VOLUME_DB: float = -9.0
const DAWN_VOLUME_DB: float = -13.0
const STINGER_VOLUME_DB: float = -7.0
const DUCK_DB: float = -14.0
const SILENT_DB: float = -60.0
const FADE_IN_SEC: float = 3.0
const FADE_OUT_SEC: float = 2.0

var mode: StringName = MODE_GAME
var streams: Dictionary = {}
var last_cue: StringName = &""
var cue_count: int = 0

var _bed: AudioStreamPlayer
var _stinger: AudioStreamPlayer
var _bed_tween: Tween


func _init(p_mode: StringName = MODE_GAME) -> void:
	mode = p_mode


func _ready() -> void:
	streams = {
		&"menu": _load_stream(MENU_THEME_PATH, true),
		&"dawn": _load_stream(DAWN_CUE_PATH, false),
		&"rare": _load_stream(RARE_STINGER_PATH, false),
	}
	_bed = _make_player("MusicBed")
	_stinger = _make_player("MusicStinger")
	_stinger.finished.connect(_on_stinger_finished)
	if mode == MODE_FRONTEND:
		play_cue(&"menu")
	else:
		Signals.day_phase_changed.connect(_on_day_phase_changed)
		Signals.rare_encounter_started.connect(_on_rare_encounter_started)


func _exit_tree() -> void:
	if Signals.day_phase_changed.is_connected(_on_day_phase_changed):
		Signals.day_phase_changed.disconnect(_on_day_phase_changed)
	if Signals.rare_encounter_started.is_connected(_on_rare_encounter_started):
		Signals.rare_encounter_started.disconnect(_on_rare_encounter_started)
	stop_and_release()


## Starts a cue: `menu`/`dawn` fade in on the bed voice, `rare` plays on the stinger voice.
func play_cue(cue_id: StringName) -> bool:
	var stream: AudioStream = streams.get(cue_id) as AudioStream
	if stream == null:
		return false
	last_cue = cue_id
	cue_count += 1
	if cue_id == &"rare":
		_stinger.stream = stream
		_stinger.volume_db = STINGER_VOLUME_DB
		if _bed.playing:
			_fade_bed(DUCK_DB + _bed_target_db(), 0.4)
		if not AppConfig.headless_mode:
			_stinger.play()
		return true
	_bed.stream = stream
	_bed.volume_db = SILENT_DB
	if not AppConfig.headless_mode:
		_bed.play()
	_fade_bed(_bed_target_db(), FADE_IN_SEC)
	return true


## Fades the bed out (used when leaving the menus for a game).
func fade_out(duration: float = FADE_OUT_SEC) -> void:
	if _bed == null:
		return
	_fade_bed(SILENT_DB, duration)


## Stops both voices and drops their streams (game shutdown / scene exit).
func stop_and_release() -> void:
	if _bed_tween != null and _bed_tween.is_valid():
		_bed_tween.kill()
	for p: AudioStreamPlayer in [_bed, _stinger]:
		if p != null:
			p.stop()
			p.stream = null


func _bed_target_db() -> float:
	return MENU_VOLUME_DB if last_cue == &"menu" or mode == MODE_FRONTEND else DAWN_VOLUME_DB


func _fade_bed(target_db: float, duration: float) -> void:
	if _bed_tween != null and _bed_tween.is_valid():
		_bed_tween.kill()
	if not is_inside_tree():
		_bed.volume_db = target_db
		return
	_bed_tween = create_tween()
	_bed_tween.tween_property(_bed, "volume_db", target_db, maxf(duration, 0.01))


func _on_day_phase_changed(new_phase: StringName, _hour: float) -> void:
	if new_phase == GameClock.PHASE_DAWN and not _bed.playing:
		play_cue(&"dawn")


func _on_rare_encounter_started(_encounter_id: StringName, _display_name: String, _pos: Vector3) -> void:
	play_cue(&"rare")


func _on_stinger_finished() -> void:
	if _bed.playing:
		_fade_bed(_bed_target_db(), 1.5)


func _make_player(node_name: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = node_name
	p.bus = MUSIC_BUS
	add_child(p)
	return p


func _load_stream(path: String, looped: bool) -> AudioStream:
	if not ResourceLoader.exists(path):
		push_warning("MusicController: missing %s" % path)
		return null
	var s: AudioStream = load(path) as AudioStream
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = looped
	return s
