class_name AmbientSoundscapeController
extends Node
## Multi-stem environmental soundscape mixer routing the 48 kHz `.ogg` loops
## + distant thunder onto the `Ambient` bus
## (`res://audio/ambient_soundscape_controller.gd`, PLAN.md §10, §13 Stage 6, §23).
## Smoothly crossfades 4 simultaneous stems (`circadian`, `wind`, `water`, `rain`)
## from player biome, proximity to lake/river/marsh, time-of-day, and weather.
## A fifth `hearth` stem fades the cabin fireplace in near the Central Ranger Camp.

## Imported (packed into exports) — the old `.gdignore` source folder was never exported.
const AMBIENT_DIR: String = "res://audio/ambience/"

const LOOP_FILES: Dictionary = {
	&"dawn_chorus": AMBIENT_DIR + "forest_dawn_bird_chorus_loop_48k.ogg",
	&"day_forest_birds": AMBIENT_DIR + "forest_birds_and_breeze_loop_48k.ogg",
	&"distant_woodland_birds": AMBIENT_DIR + "distant_woodland_birds_loop_48k.ogg",
	&"summer_cicadas": AMBIENT_DIR + "summer_cicadas_insects_loop_48k.ogg",
	&"night_crickets": AMBIENT_DIR + "night_forest_crickets_loop_48k.ogg",
	&"meadow_wind": AMBIENT_DIR + "open_meadow_wind_loop_48k.ogg",
	&"canopy_wind": AMBIENT_DIR + "wind_forest_canopy_pure_loop_48k.ogg",
	&"reed_wind": AMBIENT_DIR + "wind_tall_grass_reeds_loop_48k.ogg",
	&"storm_wind": AMBIENT_DIR + "storm_wind_heavy_loop_48k.ogg",
	&"lakeshore_lap": AMBIENT_DIR + "calm_lakeshore_water_lapping_loop_48k.ogg",
	&"river_stream": AMBIENT_DIR + "stream_river_ambience_loop_48k.ogg",
	&"open_rain": AMBIENT_DIR + "open_area_rain_stereo_loop_48k.ogg",
	&"canopy_rain": AMBIENT_DIR + "rain_forest_canopy_drip_loop_48k.ogg",
	&"camp_hearth": AMBIENT_DIR + "cabin_fireplace_loop_48k.ogg",
}
const THUNDER_FILE: String = AMBIENT_DIR + "distant_thunder_rumble_48k.ogg"

const CHANNELS: Array[StringName] = [&"circadian", &"wind", &"water", &"rain", &"hearth"]
## Fireplace is audible from the camp cabin's porch and fades out by the pad edge.
const HEARTH_XZ: Vector2 = Vector2(0.0, 0.0)
const HEARTH_FULL_RADIUS_M: float = 9.0
const HEARTH_SILENT_RADIUS_M: float = 34.0
const HEARTH_MAX_GAIN: float = 0.55

var current_biome_id: StringName = &"mixed_woodland"
var observer_pos: Vector3 = Vector3.ZERO
var active_stems: Dictionary = {
	&"circadian": &"",
	&"wind": &"",
	&"water": &"",
	&"rain": &"",
	&"hearth": &"",
}
var current_gains: Dictionary = {
	&"circadian": 0.0,
	&"wind": 0.0,
	&"water": 0.0,
	&"rain": 0.0,
	&"hearth": 0.0,
}
var target_gains: Dictionary = {
	&"circadian": 0.0,
	&"wind": 0.0,
	&"water": 0.0,
	&"rain": 0.0,
	&"hearth": 0.0,
}
var thunder_play_count: int = 0

var _streams: Dictionary = {}
var _thunder_stream: AudioStream
var _channel_players: Dictionary = {}
## Second player per channel: a stem change fades the old loop out on one player while
## the new one fades in on the other (playtest #27: no hard cut between loops).
var _spare_players: Dictionary = {}
var _outgoing_gains: Dictionary = {}
const STEM_CROSSFADE_SEC: float = 3.5
var _thunder_player: AudioStreamPlayer
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 6072026
	_load_streams()
	_build_players()
	_connect_signals()
	evaluate_mix_targets(true)


func _exit_tree() -> void:
	_disconnect_signals()
	for ch: Variant in _channel_players.keys():
		for p: AudioStreamPlayer in [_channel_players[ch] as AudioStreamPlayer, _spare_players.get(ch) as AudioStreamPlayer]:
			if p != null:
				p.stop()
				p.stream = null
	_spare_players.clear()
	_outgoing_gains.clear()
	if _thunder_player != null:
		_thunder_player.stop()
		_thunder_player.stream = null
	_channel_players.clear()
	_streams.clear()
	_thunder_stream = null


func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	evaluate_mix_targets(false)
	_step_channel_fades(delta)


func evaluate_mix_targets(instant: bool = false) -> void:
	var phase_id: StringName = GameClock.get_phase() if GameClock != null else &"dawn"
	var w_id: StringName = GameClock.weather_id if GameClock != null else &"clear"
	var w_int: float = GameClock.weather_intensity if GameClock != null else 0.0
	var wind_spd: float = GameClock.wind_speed_mps if GameClock != null else 3.2

	var bio: Array = _select_circadian_stem(current_biome_id, phase_id, w_id, w_int)
	var wnd: Array = _select_wind_stem(current_biome_id, w_id, w_int, wind_spd)
	var wat: Array = _select_water_stem(observer_pos, w_id)
	var prc: Array = _select_rain_stem(current_biome_id, w_id, w_int)

	_assign_stem_target(&"circadian", bio[0] as StringName, float(bio[1]), instant)
	_assign_stem_target(&"wind", wnd[0] as StringName, float(wnd[1]), instant)
	_assign_stem_target(&"water", wat[0] as StringName, float(wat[1]), instant)
	_assign_stem_target(&"rain", prc[0] as StringName, float(prc[1]), instant)
	var hearth_gain: float = hearth_gain_at(observer_pos)
	_assign_stem_target(&"hearth", &"camp_hearth", hearth_gain, instant)


## Linear fireplace gain from the observer's distance to the camp cabin.
static func hearth_gain_at(pos: Vector3) -> float:
	var d: float = Vector2(pos.x, pos.z).distance_to(HEARTH_XZ)
	var t: float = clampf((HEARTH_SILENT_RADIUS_M - d) / (HEARTH_SILENT_RADIUS_M - HEARTH_FULL_RADIUS_M), 0.0, 1.0)
	return t * HEARTH_MAX_GAIN


func get_mix_snapshot() -> Dictionary:
	return {
		"loaded_loop_count": _streams.size(),
		"has_thunder_stream": _thunder_stream != null,
		"biome_id": current_biome_id,
		"active_stems": active_stems.duplicate(),
		"current_gains": current_gains.duplicate(),
		"target_gains": target_gains.duplicate(),
		"thunder_play_count": thunder_play_count,
	}


func _select_circadian_stem(
	biome_id: StringName,
	phase_id: StringName,
	w_id: StringName,
	w_int: float
) -> Array:
	var storm_duck: float = 1.0
	if w_id == &"storm":
		storm_duck = lerpf(0.45, 0.12, w_int)
	elif w_id == &"rain":
		storm_duck = lerpf(0.75, 0.35, w_int)

	if phase_id == &"night":
		return [&"night_crickets", 0.58 * storm_duck]
	if phase_id == &"dawn":
		return [&"dawn_chorus", 0.68 * storm_duck]
	if biome_id == &"grassland" or biome_id == &"rolling_hills":
		if w_id == &"clear" or w_id == &"wind":
			return [&"summer_cicadas", 0.50 * storm_duck]
		return [&"distant_woodland_birds", 0.44 * storm_duck]
	if phase_id == &"dusk":
		return [&"distant_woodland_birds", 0.52 * storm_duck]
	return [&"day_forest_birds", 0.58 * storm_duck]


func _select_wind_stem(
	biome_id: StringName,
	w_id: StringName,
	w_int: float,
	wind_spd: float
) -> Array:
	if w_id == &"storm":
		return [&"storm_wind", clampf(0.58 + w_int * 0.36, 0.45, 0.95)]
	var gain: float = clampf(0.18 + (wind_spd / 13.0) * 0.65, 0.14, 0.86)
	if biome_id == &"marsh_reedbeds" or biome_id == &"wetland_lake":
		return [&"reed_wind", gain]
	if biome_id == &"dense_forest" or biome_id == &"mixed_woodland":
		return [&"canopy_wind", gain]
	return [&"meadow_wind", gain]


func _select_water_stem(pos: Vector3, w_id: StringName) -> Array:
	var xz := Vector2(pos.x, pos.z)
	var lake_edge_d: float = maxf(0.0, xz.distance_to(ReserveLayout.LAKE_CENTER_XZ) - ReserveLayout.LAKE_RADIUS_M)
	var marsh_edge_d: float = maxf(0.0, xz.distance_to(ReserveLayout.MARSH_CENTER_XZ) - ReserveLayout.MARSH_RADIUS_M * 0.75)
	var still_d: float = minf(lake_edge_d, marsh_edge_d)

	var clamped_z: float = clampf(pos.z, -980.0, 1960.0)
	var river_d: float = maxf(0.0, absf(pos.x - ReserveLayout.get_river_center_x(clamped_z)) - 22.0)

	var weather_boost: float = 1.15 if (w_id == &"wind" or w_id == &"storm") else 1.0
	var lake_gain: float = clampf(1.0 - still_d / 180.0, 0.0, 1.0) * 0.64 * weather_boost
	var river_gain: float = clampf(1.0 - river_d / 125.0, 0.0, 1.0) * 0.70

	if river_gain > lake_gain and river_gain > 0.02:
		return [&"river_stream", clampf(river_gain, 0.0, 0.85)]
	if lake_gain > 0.02:
		return [&"lakeshore_lap", clampf(lake_gain, 0.0, 0.82)]
	return [&"lakeshore_lap", 0.0]


func _select_rain_stem(biome_id: StringName, w_id: StringName, w_int: float) -> Array:
	if w_id != &"rain" and w_id != &"storm":
		var idle_stem: StringName = active_stems.get(&"rain", &"open_rain") as StringName
		if idle_stem == &"":
			idle_stem = &"open_rain"
		return [idle_stem, 0.0]
	var gain: float = clampf((0.35 if w_id == &"rain" else 0.58) + w_int * 0.40, 0.25, 0.94)
	if biome_id == &"dense_forest" or biome_id == &"mixed_woodland":
		return [&"canopy_rain", gain]
	return [&"open_rain", gain]


func _assign_stem_target(
	channel: StringName,
	stem_id: StringName,
	gain: float,
	instant: bool
) -> void:
	target_gains[channel] = clampf(gain, 0.0, 1.0)
	var prev_stem: StringName = active_stems.get(channel, &"") as StringName
	if prev_stem != stem_id and stem_id != &"":
		active_stems[channel] = stem_id
		var stream: AudioStream = _streams.get(stem_id) as AudioStream
		if stream != null:
			_swap_in_stem(channel, stream, gain, instant)
	if instant:
		current_gains[channel] = target_gains[channel]
		_apply_player_gain(channel, float(current_gains[channel]))


## Starts `stream` on the channel's spare player and hands the old loop to the fade-out.
func _swap_in_stem(channel: StringName, stream: AudioStream, gain: float, instant: bool) -> void:
	var old_p: AudioStreamPlayer = _channel_players.get(channel) as AudioStreamPlayer
	var new_p: AudioStreamPlayer = _spare_players.get(channel) as AudioStreamPlayer
	if old_p == null:
		return
	var old_gain: float = float(current_gains.get(channel, 0.0))
	if new_p == null or instant or not old_p.playing or old_gain <= 0.01:
		old_p.stream = stream
		if not AppConfig.headless_mode and gain > 0.01:
			old_p.play()
		return
	new_p.stream = stream
	new_p.volume_db = -60.0
	if not AppConfig.headless_mode and gain > 0.01:
		new_p.play()
	_channel_players[channel] = new_p
	_spare_players[channel] = old_p
	_outgoing_gains[channel] = old_gain
	current_gains[channel] = 0.0


func _step_channel_fades(delta: float) -> void:
	for ch: StringName in CHANNELS:
		var cur: float = float(current_gains[ch])
		var tgt: float = float(target_gains[ch])
		var rate: float = 1.0 / STEM_CROSSFADE_SEC if _outgoing_gains.has(ch) else 0.55
		var next_g: float = move_toward(cur, tgt, delta * rate)
		current_gains[ch] = next_g
		_apply_player_gain(ch, next_g)
		if _outgoing_gains.has(ch):
			var out_g: float = move_toward(float(_outgoing_gains[ch]), 0.0, delta / STEM_CROSSFADE_SEC)
			_set_player_gain(_spare_players.get(ch) as AudioStreamPlayer, out_g)
			if out_g <= 0.0:
				_outgoing_gains.erase(ch)
			else:
				_outgoing_gains[ch] = out_g


func _apply_player_gain(channel: StringName, lin_gain: float) -> void:
	_set_player_gain(_channel_players.get(channel) as AudioStreamPlayer, lin_gain)


func _set_player_gain(player: AudioStreamPlayer, lin_gain: float) -> void:
	if player == null:
		return
	if lin_gain <= 0.005:
		player.volume_db = -60.0
		if player.playing:
			player.stop()
		return
	player.volume_db = clampf(linear_to_db(lin_gain), -48.0, 0.0)
	if not AppConfig.headless_mode and player.stream != null and not player.playing:
		player.play()


func _load_streams() -> void:
	_streams.clear()
	for key_v: Variant in LOOP_FILES.keys():
		var key: StringName = key_v as StringName
		var s: AudioStream = _load_ogg_stream(str(LOOP_FILES[key]), true)
		if s != null:
			_streams[key] = s
	_thunder_stream = _load_ogg_stream(THUNDER_FILE, false)


func _load_ogg_stream(res_path: String, should_loop: bool) -> AudioStream:
	var stream: AudioStream = null
	if ResourceLoader.exists(res_path):
		stream = load(res_path) as AudioStream
	else:
		var abs_path: String = ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_path):
			stream = AudioStreamOggVorbis.load_from_file(abs_path)
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = should_loop
	return stream


func _build_players() -> void:
	var bus_name: StringName = &"Ambient" if AudioServer.get_bus_index(&"Ambient") >= 0 else &"Master"
	for ch: StringName in CHANNELS:
		var p := AudioStreamPlayer.new()
		p.name = "AmbientStem_%s" % String(ch)
		p.bus = bus_name
		p.volume_db = -60.0
		add_child(p)
		_channel_players[ch] = p
		var spare := AudioStreamPlayer.new()
		spare.name = "AmbientStem_%s_B" % String(ch)
		spare.bus = bus_name
		spare.volume_db = -60.0
		add_child(spare)
		_spare_players[ch] = spare

	_thunder_player = AudioStreamPlayer.new()
	_thunder_player.name = "ThunderOneShot"
	_thunder_player.bus = bus_name
	_thunder_player.stream = _thunder_stream
	add_child(_thunder_player)


func _connect_signals() -> void:
	Signals.player_heading_changed.connect(_on_player_heading_changed)
	Signals.region_entered.connect(_on_region_entered)
	Signals.weather_changed.connect(_on_weather_or_phase_changed)
	Signals.day_phase_changed.connect(_on_day_phase_changed)
	Signals.thunder_triggered.connect(_on_thunder_triggered)


func _disconnect_signals() -> void:
	if Signals.player_heading_changed.is_connected(_on_player_heading_changed):
		Signals.player_heading_changed.disconnect(_on_player_heading_changed)
	if Signals.region_entered.is_connected(_on_region_entered):
		Signals.region_entered.disconnect(_on_region_entered)
	if Signals.weather_changed.is_connected(_on_weather_or_phase_changed):
		Signals.weather_changed.disconnect(_on_weather_or_phase_changed)
	if Signals.day_phase_changed.is_connected(_on_day_phase_changed):
		Signals.day_phase_changed.disconnect(_on_day_phase_changed)
	if Signals.thunder_triggered.is_connected(_on_thunder_triggered):
		Signals.thunder_triggered.disconnect(_on_thunder_triggered)


func _on_player_heading_changed(_yaw_deg: float, world_pos: Vector3) -> void:
	observer_pos = world_pos
	current_biome_id = ReserveLayout.sample_biome(world_pos.x, world_pos.z)


func _on_region_entered(region_id: StringName, world_pos: Vector3) -> void:
	current_biome_id = region_id
	observer_pos = world_pos


func _on_weather_or_phase_changed(_id: StringName, _val: float) -> void:
	evaluate_mix_targets(false)


func _on_day_phase_changed(_phase: StringName, _hour: float) -> void:
	evaluate_mix_targets(false)


func _on_thunder_triggered(intensity: float, _delay_sec: float) -> void:
	thunder_play_count += 1
	if _thunder_player == null or _thunder_stream == null:
		return
	_thunder_player.pitch_scale = _rng.randf_range(0.88, 1.08)
	_thunder_player.volume_db = lerpf(-11.0, -1.5, clampf(intensity, 0.2, 1.0))
	if not AppConfig.headless_mode:
		_thunder_player.play()
