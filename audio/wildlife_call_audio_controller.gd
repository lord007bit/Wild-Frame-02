class_name WildlifeCallAudioController
extends Node
## Plays the wildlife call / hand-whistle one-shots (playtest #11). Before this nothing
## voiced `K`: the gear only emitted a gameplay signal and a toast. The cues are
## procedurally synthesised in-repo (`tools/audio/synth_wildlife_calls.py`).

const SFX_BUS: StringName = &"SFX"
const CALL_WAV_PATHS: Dictionary = {
	&"tool_roe_call": "res://audio/sfx/calls/call_roe_fiep.wav",
	&"tool_predator_squeaker": "res://audio/sfx/calls/call_predator_squeaker.wav",
	&"tool_woodland_whistle": "res://audio/sfx/calls/call_songbird_whistle.wav",
	&"hand_whistle": "res://audio/sfx/calls/call_hand_whistle.wav",
}
const CALL_VOLUME_DB: Dictionary = {
	&"tool_roe_call": -6.0,
	&"tool_predator_squeaker": -9.0,
	&"tool_woodland_whistle": -8.0,
	&"hand_whistle": -7.0,
}
## Re-pressing K mid-call restarts the cue, but not faster than this.
const MIN_RETRIGGER_MSEC: int = 250

var streams: Dictionary = {}
var play_count: int = 0
var last_call_id: StringName = &""

var _player: AudioStreamPlayer
var _last_play_msec: int = -100000


func _ready() -> void:
	for k_v: Variant in CALL_WAV_PATHS.keys():
		var path: String = str(CALL_WAV_PATHS[k_v])
		if ResourceLoader.exists(path):
			var s: AudioStream = load(path) as AudioStream
			if s != null:
				streams[k_v as StringName] = s
	_player = AudioStreamPlayer.new()
	_player.name = "WildlifeCallVoice"
	_player.bus = SFX_BUS if AudioServer.get_bus_index(SFX_BUS) >= 0 else &"Master"
	add_child(_player)
	Signals.wildlife_call_sounded.connect(_on_wildlife_call_sounded)


func _exit_tree() -> void:
	if Signals.wildlife_call_sounded.is_connected(_on_wildlife_call_sounded):
		Signals.wildlife_call_sounded.disconnect(_on_wildlife_call_sounded)
	if _player != null:
		_player.stop()
		_player.stream = null
	streams.clear()


## Returns true when a cue was started (or would be, in headless runs).
func play_call(call_id: StringName) -> bool:
	var stream: AudioStream = streams.get(call_id) as AudioStream
	if stream == null:
		stream = streams.get(&"hand_whistle") as AudioStream
	if stream == null or _player == null:
		return false
	var now: int = Time.get_ticks_msec()
	if now - _last_play_msec < MIN_RETRIGGER_MSEC:
		return false
	_last_play_msec = now
	_player.stream = stream
	_player.volume_db = float(CALL_VOLUME_DB.get(call_id, -7.0))
	_player.pitch_scale = DeterministicRng.randf_range_stream(&"audio", 0.97, 1.03)
	if not AppConfig.headless_mode:
		_player.play(0.0)
	last_call_id = call_id
	play_count += 1
	return true


func _on_wildlife_call_sounded(call_id: StringName, _world_position: Vector3) -> void:
	play_call(call_id)
