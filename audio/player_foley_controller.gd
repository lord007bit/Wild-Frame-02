class_name PlayerFoleyController
extends Node3D
## Spatial 3D Foley & footstep playback controller (`res://audio/`).
## Subscribes to `Signals` events from `player/` so `player/` and `audio/` stay
## 100% decoupled. Routes all `AudioStreamPlayer3D` voices to the `Equipment` bus.

const EQUIPMENT_BUS: StringName = &"Equipment"
const STEP_SLICE_DURATION_SEC: float = 0.40

const FOOTSTEP_PATHS: Dictionary = {
	&"grass": "res://audio/sfx/footsteps/footsteps_long_grass_mono_48k.wav",
	&"leaves": "res://audio/sfx/footsteps/footsteps_dry_leaves_litter_mono_48k.wav",
	&"gravel": "res://audio/sfx/footsteps/footsteps_gravel_trail_mono_48k.wav",
	&"rock": "res://audio/sfx/footsteps/footsteps_solid_rock_stone_mono_48k.wav",
	&"mud": "res://audio/sfx/footsteps/footsteps_mud_mono_48k.wav",
	&"water_shallow": "res://audio/sfx/footsteps/footsteps_shallow_water_wading_mono_48k.wav",
	&"wood": "res://audio/sfx/footsteps/footsteps_wood_planks_tower_mono_48k.wav",
}

const EQUIP_RUSTLE_PATH: String = "res://audio/sfx/equipment/camera_strap_cloth_rustle_mono_48k.wav"
const BINOCULARS_PATH: String = "res://audio/sfx/equipment/binoculars_raise_and_focus_mono_48k.wav"
const TRIPOD_PATH: String = "res://audio/sfx/equipment/tripod_deploy_and_lock_mono_48k.wav"
const BREATH_PATH: String = "res://audio/sfx/equipment/player_breath_hold_and_release_mono_48k.wav"
const SHUTTER_SINGLE_PATH: String = "res://audio/sfx/equipment/camera_shutter_single_mono_48k.wav"
const SHUTTER_BURST_PATH: String = "res://audio/sfx/equipment/camera_shutter_burst_mono_48k.wav"
const AF_MOTOR_PATH: String = "res://audio/sfx/equipment/camera_autofocus_motor_normalized_mono_48k.wav"
const DIAL_CLICK_PATH: String = "res://audio/sfx/equipment/camera_command_dial_clicks_mono_48k.wav"
const ZOOM_SERVO_PATH: String = "res://audio/sfx/equipment/camera_zoom_lens_servo_mono_48k.wav"
const CAMERA_HANDLING_PATH: String = "res://audio/sfx/equipment/camera_handling_raise_mono_48k.wav"
const FOCUS_RING_PATH: String = "res://audio/sfx/equipment/camera_manual_focus_ring_mono_48k.wav"
const BACKPACK_ZIP_PATH: String = "res://audio/sfx/equipment/backpack_zip_mono_48k.wav"

var footstep_streams: Dictionary = {}
var last_played_surface_id: StringName = &""
var last_played_stream: AudioStream = null
var last_played_volume_db: float = -80.0
var footstep_play_count: int = 0
var equipment_play_count: int = 0

var _step_voices: Array[AudioStreamPlayer3D] = []
var _step_timers: Array[float] = [0.0, 0.0]
var _next_voice_idx: int = 0
var _equip_voice: AudioStreamPlayer3D
var _breath_voice: AudioStreamPlayer3D
var _rustle_stream: AudioStream
var _bino_stream: AudioStream
var _tripod_stream: AudioStream
var _breath_stream: AudioStream
var _shutter_single_stream: AudioStream
var _shutter_burst_stream: AudioStream
var _af_motor_stream: AudioStream
var _dial_click_stream: AudioStream
var _zoom_servo_stream: AudioStream
var _handling_stream: AudioStream
var _focus_ring_stream: AudioStream
var _backpack_zip_stream: AudioStream
var _was_holding_breath: bool = false
var shutter_play_count: int = 0


func _ready() -> void:
	_load_streams()
	_create_voices()
	_connect_signals()


func _exit_tree() -> void:
	_disconnect_signals()
	_stop_and_release_voices()


func _process(delta: float) -> void:
	for i: int in range(_step_voices.size()):
		if _step_timers[i] > 0.0:
			_step_timers[i] -= delta
			if _step_timers[i] <= 0.0 and _step_voices[i].playing:
				_step_voices[i].stop()


func get_all_voice_buses() -> Array[StringName]:
	var buses: Array[StringName] = []
	for v: AudioStreamPlayer3D in _step_voices:
		buses.append(v.bus)
	if _equip_voice != null:
		buses.append(_equip_voice.bus)
	if _breath_voice != null:
		buses.append(_breath_voice.bus)
	return buses


func _on_footstep_triggered(
	world_pos: Vector3,
	surface_id: StringName,
	_gait_id: StringName,
	loudness: float
) -> void:
	var key: StringName = surface_id if footstep_streams.has(surface_id) else &"grass"
	var stream: AudioStream = footstep_streams.get(key, null) as AudioStream
	if stream == null or _step_voices.is_empty():
		return

	var idx: int = _next_voice_idx
	_next_voice_idx = (_next_voice_idx + 1) % _step_voices.size()
	var voice: AudioStreamPlayer3D = _step_voices[idx]

	voice.global_position = world_pos
	voice.stream = stream
	voice.pitch_scale = DeterministicRng.randf_range_stream(&"audio", 0.94, 1.06)
	var clamped_loudness: float = clampf(loudness, 0.04, 1.35)
	voice.volume_db = lerpf(-20.0, 0.0, clampf(clamped_loudness / 1.0, 0.0, 1.0))

	var length_sec: float = maxf(stream.get_length(), 0.5)
	var max_start: float = maxf(0.0, length_sec - STEP_SLICE_DURATION_SEC - 0.1)
	var start_offset: float = DeterministicRng.randf_range_stream(&"audio", 0.0, max_start)
	voice.play(start_offset)
	_step_timers[idx] = STEP_SLICE_DURATION_SEC

	last_played_surface_id = key
	last_played_stream = stream
	last_played_volume_db = voice.volume_db
	footstep_play_count += 1


func _on_equipment_changed(equipment_id: StringName, is_raised: bool) -> void:
	if _equip_voice == null:
		return
	var chosen: AudioStream = _rustle_stream
	if equipment_id == &"binoculars" and is_raised and _bino_stream != null:
		chosen = _bino_stream
	elif equipment_id == &"camera" and is_raised and _handling_stream != null:
		chosen = _handling_stream
	if chosen == null:
		return
	_equip_voice.stream = chosen
	_equip_voice.volume_db = -6.0 if is_raised else -8.5
	_equip_voice.pitch_scale = 1.0 if is_raised else 0.93
	_equip_voice.play(0.0)
	equipment_play_count += 1


func _on_tripod_state_changed(is_deployed: bool, world_pos: Vector3) -> void:
	if _equip_voice == null or _tripod_stream == null:
		return
	_equip_voice.global_position = world_pos
	_equip_voice.stream = _tripod_stream
	_equip_voice.volume_db = -3.5 if is_deployed else -6.0
	_equip_voice.pitch_scale = 1.0 if is_deployed else 1.08
	_equip_voice.play(0.0)
	equipment_play_count += 1


func _on_breath_hold_changed(is_holding: bool, _remaining_ratio: float) -> void:
	if _breath_voice == null or _breath_stream == null:
		return
	if is_holding and not _was_holding_breath:
		_breath_voice.stream = _breath_stream
		_breath_voice.volume_db = -9.0
		_breath_voice.play(0.0)
	elif not is_holding and _was_holding_breath:
		# Jump to soft exhale segment (~3.4s into the 5.2s clip)
		_breath_voice.stream = _breath_stream
		_breath_voice.volume_db = -10.5
		_breath_voice.play(3.4)
	_was_holding_breath = is_holding


func _load_streams() -> void:
	for surf_key: Variant in FOOTSTEP_PATHS.keys():
		var sname: StringName = StringName(str(surf_key))
		var path: String = str(FOOTSTEP_PATHS[surf_key])
		var s: AudioStream = load(path) as AudioStream
		if s != null:
			footstep_streams[sname] = s

	_rustle_stream = load(EQUIP_RUSTLE_PATH) as AudioStream
	_bino_stream = load(BINOCULARS_PATH) as AudioStream
	_tripod_stream = load(TRIPOD_PATH) as AudioStream
	_breath_stream = load(BREATH_PATH) as AudioStream
	_shutter_single_stream = load(SHUTTER_SINGLE_PATH) as AudioStream
	_shutter_burst_stream = load(SHUTTER_BURST_PATH) as AudioStream
	_af_motor_stream = load(AF_MOTOR_PATH) as AudioStream
	_dial_click_stream = load(DIAL_CLICK_PATH) as AudioStream
	_zoom_servo_stream = load(ZOOM_SERVO_PATH) as AudioStream
	_handling_stream = load(CAMERA_HANDLING_PATH) as AudioStream
	_focus_ring_stream = load(FOCUS_RING_PATH) as AudioStream
	_backpack_zip_stream = load(BACKPACK_ZIP_PATH) as AudioStream


func _create_voices() -> void:
	for i: int in range(2):
		var v: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		v.name = "FootstepVoice%d" % i
		v.bus = EQUIPMENT_BUS
		v.max_distance = 22.0
		v.unit_size = 2.5
		add_child(v)
		_step_voices.append(v)

	_equip_voice = AudioStreamPlayer3D.new()
	_equip_voice.name = "EquipmentVoice"
	_equip_voice.bus = EQUIPMENT_BUS
	_equip_voice.max_distance = 14.0
	add_child(_equip_voice)

	_breath_voice = AudioStreamPlayer3D.new()
	_breath_voice.name = "BreathVoice"
	_breath_voice.bus = EQUIPMENT_BUS
	_breath_voice.max_distance = 6.0
	add_child(_breath_voice)


func _on_camera_shutter_fired(is_burst: bool, _shutter_s: float, _focal_mm: float) -> void:
	if _equip_voice == null:
		return
	var s: AudioStream = _shutter_burst_stream if is_burst and _shutter_burst_stream != null else _shutter_single_stream
	if s == null:
		return
	_equip_voice.stream = s
	_equip_voice.volume_db = -3.0
	_equip_voice.pitch_scale = DeterministicRng.randf_range_stream(&"audio", 0.98, 1.03)
	_equip_voice.play(0.0)
	shutter_play_count += 1
	equipment_play_count += 1


func _on_camera_af_updated(_locked: bool, _dist_m: float, _pt: Vector2, _sp: StringName) -> void:
	if _equip_voice == null or _af_motor_stream == null or _equip_voice.playing:
		return
	_equip_voice.stream = _af_motor_stream
	_equip_voice.volume_db = -11.0
	_equip_voice.pitch_scale = 1.0
	_equip_voice.play(0.0)
	equipment_play_count += 1


func _on_camera_dial_adjusted(control_name: StringName) -> void:
	if _equip_voice == null:
		return
	# Lens swaps come out of the pack; manual focus turns the ring (no restart mid-turn).
	if control_name == &"lens" and _backpack_zip_stream != null:
		_play_equip_once(_backpack_zip_stream, -8.0)
		return
	if control_name == &"focus_ring" and _focus_ring_stream != null:
		if not (_equip_voice.playing and _equip_voice.stream == _focus_ring_stream):
			_play_equip_once(_focus_ring_stream, -12.0)
		return
	if _dial_click_stream == null:
		return
	_equip_voice.stream = _dial_click_stream
	_equip_voice.volume_db = -9.5
	_equip_voice.pitch_scale = DeterministicRng.randf_range_stream(&"audio", 0.95, 1.05)
	_equip_voice.play(0.0)
	equipment_play_count += 1


func _play_equip_once(stream: AudioStream, volume_db: float) -> void:
	_equip_voice.stream = stream
	_equip_voice.volume_db = volume_db
	_equip_voice.pitch_scale = 1.0
	_equip_voice.play(0.0)
	equipment_play_count += 1


func _on_camera_lens_zoomed(_focal_mm: float) -> void:
	if _equip_voice == null or _zoom_servo_stream == null or _equip_voice.playing:
		return
	_equip_voice.stream = _zoom_servo_stream
	_equip_voice.volume_db = -12.0
	_equip_voice.pitch_scale = 1.0
	_equip_voice.play(0.0)


func _connect_signals() -> void:
	Signals.footstep_triggered.connect(_on_footstep_triggered)
	Signals.equipment_changed.connect(_on_equipment_changed)
	Signals.tripod_state_changed.connect(_on_tripod_state_changed)
	Signals.breath_hold_changed.connect(_on_breath_hold_changed)
	Signals.camera_shutter_fired.connect(_on_camera_shutter_fired)
	Signals.camera_af_updated.connect(_on_camera_af_updated)
	Signals.camera_dial_adjusted.connect(_on_camera_dial_adjusted)
	Signals.camera_lens_zoomed.connect(_on_camera_lens_zoomed)


func _disconnect_signals() -> void:
	if Signals.footstep_triggered.is_connected(_on_footstep_triggered):
		Signals.footstep_triggered.disconnect(_on_footstep_triggered)
	if Signals.equipment_changed.is_connected(_on_equipment_changed):
		Signals.equipment_changed.disconnect(_on_equipment_changed)
	if Signals.tripod_state_changed.is_connected(_on_tripod_state_changed):
		Signals.tripod_state_changed.disconnect(_on_tripod_state_changed)
	if Signals.breath_hold_changed.is_connected(_on_breath_hold_changed):
		Signals.breath_hold_changed.disconnect(_on_breath_hold_changed)
	if Signals.camera_shutter_fired.is_connected(_on_camera_shutter_fired):
		Signals.camera_shutter_fired.disconnect(_on_camera_shutter_fired)
	if Signals.camera_af_updated.is_connected(_on_camera_af_updated):
		Signals.camera_af_updated.disconnect(_on_camera_af_updated)
	if Signals.camera_dial_adjusted.is_connected(_on_camera_dial_adjusted):
		Signals.camera_dial_adjusted.disconnect(_on_camera_dial_adjusted)
	if Signals.camera_lens_zoomed.is_connected(_on_camera_lens_zoomed):
		Signals.camera_lens_zoomed.disconnect(_on_camera_lens_zoomed)


func _stop_and_release_voices() -> void:
	for v: AudioStreamPlayer3D in _step_voices:
		v.stop()
		v.stream = null
	if _equip_voice != null:
		_equip_voice.stop()
		_equip_voice.stream = null
	if _breath_voice != null:
		_breath_voice.stop()
		_breath_voice.stream = null
	last_played_stream = null
	footstep_streams.clear()
	_rustle_stream = null
	_bino_stream = null
	_tripod_stream = null
	_breath_stream = null
	_shutter_single_stream = null
	_shutter_burst_stream = null
	_af_motor_stream = null
	_dial_click_stream = null
	_zoom_servo_stream = null
