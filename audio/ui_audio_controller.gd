class_name UiAudioController
extends Node
## Non-spatial subtle journal, Field Guide, map, and UI feedback SFX controller
## (`res://audio/`, PLAN.md §9, §13 Stage 5, §23). Routes the 16-bit 48 kHz mono
## `.wav` cues onto the `&"SFX"` bus and releases voices cleanly on exit.

const SFX_BUS: StringName = &"SFX"

const UI_WAV_PATHS: Dictionary = {
	&"dial": "res://audio/sfx/ui/ui_dial_click_slice.wav",
	&"discovery": "res://audio/sfx/ui/ui_discovery_chime.wav",
	&"page": "res://audio/sfx/ui/ui_page_turn.wav",
	&"map": "res://audio/sfx/ui/ui_paper_map_slice.wav",
	&"pin": "res://audio/sfx/ui/ui_photo_pin.wav",
	&"tab": "res://audio/sfx/ui/ui_tab_switch.wav",
	# Stage 8 front-end: real camera mechanics for the splash / menu / loading screens.
	&"tick": "res://audio/sfx/ui/ui_dial_click_slice.wav",
	&"shutter": "res://audio/sfx/equipment/camera_shutter_single_mono_48k.wav",
	&"focus": "res://audio/sfx/equipment/camera_autofocus_motor_normalized_mono_48k.wav",
	&"strap": "res://audio/sfx/equipment/camera_strap_cloth_rustle_mono_48k.wav",
	# Stage 9 custom cues.
	&"species_unlock": "res://audio/sfx/ui/ui_species_unlock.wav",
	&"album_entry": "res://audio/sfx/ui/ui_photo_album_entry.wav",
	&"photo_saved": "res://audio/sfx/ui/ui_photo_captured.wav",
	&"rare_discovery": "res://audio/sfx/ui/ui_rare_animal_discovered.wav",
}

## Burst shots evaluate several frames in a row; the saved-photo chime plays once per burst.
const PHOTO_SAVED_MIN_GAP_MSEC: int = 900

## Per-cue trims for `Signals.ui_feedback_requested` (front-end hover ticks sit low).
const CUE_VOLUME_DB: Dictionary = {
	&"discovery": -6.5,
	&"tick": -14.0,
	&"shutter": -9.0,
	&"focus": -15.0,
	&"strap": -12.0,
	&"species_unlock": -6.0,
	&"album_entry": -8.0,
	&"photo_saved": -13.0,
	&"rare_discovery": -5.0,
}

var streams: Dictionary = {}
var play_count: int = 0
var last_cue_id: StringName = &""

var _voices: Array[AudioStreamPlayer] = []
var _next_idx: int = 0
var _last_photo_saved_msec: int = -100000


func _ready() -> void:
	_load_streams()
	_create_voices()
	_connect_signals()


func _exit_tree() -> void:
	_disconnect_signals()
	_stop_and_release_voices()


func play_cue(cue_id: StringName, volume_db: float = -7.5, pitch_jitter: float = 0.03) -> void:
	var stream: AudioStream = streams.get(cue_id) as AudioStream
	if stream == null or _voices.is_empty():
		return
	var v: AudioStreamPlayer = _voices[_next_idx]
	_next_idx = (_next_idx + 1) % _voices.size()
	v.stream = stream
	v.volume_db = volume_db
	v.pitch_scale = DeterministicRng.randf_range_stream(&"audio", 1.0 - pitch_jitter, 1.0 + pitch_jitter)
	if not AppConfig.headless_mode:
		v.play(0.0)
	last_cue_id = cue_id
	play_count += 1


func _load_streams() -> void:
	for k_v: Variant in UI_WAV_PATHS.keys():
		var cid := StringName(str(k_v))
		var p: String = str(UI_WAV_PATHS[cid])
		if ResourceLoader.exists(p):
			var s: AudioStream = load(p) as AudioStream
			if s != null:
				streams[cid] = s


func _create_voices() -> void:
	for i: int in range(3):
		var v := AudioStreamPlayer.new()
		v.name = "UiSfxVoice%d" % i
		v.bus = SFX_BUS
		add_child(v)
		_voices.append(v)


func _connect_signals() -> void:
	Signals.field_guide_toggled.connect(_on_field_guide_toggled)
	Signals.field_guide_tab_changed.connect(_on_field_guide_tab_changed)
	Signals.map_toggled.connect(_on_map_toggled)
	Signals.gallery_toggled.connect(_on_gallery_toggled)
	Signals.ui_feedback_requested.connect(_on_ui_feedback_requested)
	Signals.photo_evaluated.connect(_on_photo_evaluated)


func _disconnect_signals() -> void:
	if Signals.field_guide_toggled.is_connected(_on_field_guide_toggled):
		Signals.field_guide_toggled.disconnect(_on_field_guide_toggled)
	if Signals.field_guide_tab_changed.is_connected(_on_field_guide_tab_changed):
		Signals.field_guide_tab_changed.disconnect(_on_field_guide_tab_changed)
	if Signals.map_toggled.is_connected(_on_map_toggled):
		Signals.map_toggled.disconnect(_on_map_toggled)
	if Signals.gallery_toggled.is_connected(_on_gallery_toggled):
		Signals.gallery_toggled.disconnect(_on_gallery_toggled)
	if Signals.ui_feedback_requested.is_connected(_on_ui_feedback_requested):
		Signals.ui_feedback_requested.disconnect(_on_ui_feedback_requested)
	if Signals.photo_evaluated.is_connected(_on_photo_evaluated):
		Signals.photo_evaluated.disconnect(_on_photo_evaluated)


func _on_field_guide_toggled(_is_open: bool) -> void:
	play_cue(&"page", -6.5)


func _on_field_guide_tab_changed(_tab_id: StringName) -> void:
	play_cue(&"tab", -8.0)


func _on_map_toggled(_is_open: bool) -> void:
	play_cue(&"map", -7.0)


func _on_gallery_toggled(is_open: bool) -> void:
	if is_open:
		play_cue(&"album_entry", float(CUE_VOLUME_DB[&"album_entry"]))
	else:
		play_cue(&"tab", -8.5)


func _on_photo_evaluated(_record: Resource) -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_photo_saved_msec < PHOTO_SAVED_MIN_GAP_MSEC:
		return
	_last_photo_saved_msec = now
	play_cue(&"photo_saved", float(CUE_VOLUME_DB[&"photo_saved"]), 0.0)


func _on_ui_feedback_requested(cue_id: StringName) -> void:
	play_cue(cue_id, float(CUE_VOLUME_DB.get(cue_id, -8.0)))


func _stop_and_release_voices() -> void:
	for v: AudioStreamPlayer in _voices:
		v.stop()
		v.stream = null
	streams.clear()
