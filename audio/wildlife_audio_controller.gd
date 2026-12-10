class_name WildlifeAudioController
extends Node3D
## 3D spatial wildlife audio controller + circadian bird acoustic landmark beacons
## routing all 51 curated `48 kHz` Mono `.wav` clips (36 Stage 6 + 15 Stage 7) for
## all 18 rigged species onto the `Wildlife` bus
## (`res://audio/wildlife_audio_controller.gd`, PLAN.md §10, §13 Stage 6–7, §23).
## Gracefully no-ops (`skipped_missing_cue_count`) when a species/cue combination
## has no assigned clip yet (zero runtime warnings or errors).

const WILDLIFE_SFX_DIR: String = "res://audio/sfx/wildlife/"
const VOICE_POOL_SIZE: int = 10
const MAX_AUDIBLE_DIST_M: float = 145.0

const CLIP_FILES: Dictionary = {
	&"red_deer_stag_bellow": WILDLIFE_SFX_DIR + "red_deer_stag_bellow.wav",
	&"red_deer_stag_bark": WILDLIFE_SFX_DIR + "red_deer_stag_bark.wav",
	&"red_deer_hoofsteps_forest": WILDLIFE_SFX_DIR + "red_deer_hoofsteps_forest.wav",
	&"red_deer_brush_rustle": WILDLIFE_SFX_DIR + "red_deer_brush_rustle.wav",
	&"roe_deer_bark": WILDLIFE_SFX_DIR + "roe_deer_bark.wav",
	&"roe_deer_hoofsteps": WILDLIFE_SFX_DIR + "roe_deer_hoofsteps.wav",
	&"roe_deer_contact_call": WILDLIFE_SFX_DIR + "roe_deer_contact_call.wav",
	&"eurasian_moose_grunt": WILDLIFE_SFX_DIR + "eurasian_moose_grunt.wav",
	&"eurasian_moose_footsteps": WILDLIFE_SFX_DIR + "eurasian_moose_footsteps.wav",
	&"eurasian_moose_shallow_water_wading": WILDLIFE_SFX_DIR + "eurasian_moose_shallow_water_wading.wav",
	&"wild_boar_grunt": WILDLIFE_SFX_DIR + "wild_boar_grunt.wav",
	&"wild_boar_snort": WILDLIFE_SFX_DIR + "wild_boar_snort.wav",
	&"wild_boar_footsteps_forest": WILDLIFE_SFX_DIR + "wild_boar_footsteps_forest.wav",
	&"wild_boar_wallow": WILDLIFE_SFX_DIR + "wild_boar_wallow.wav",
	&"red_fox_bark": WILDLIFE_SFX_DIR + "red_fox_bark.wav",
	&"red_fox_yip": WILDLIFE_SFX_DIR + "red_fox_yip.wav",
	&"red_fox_footsteps": WILDLIFE_SFX_DIR + "red_fox_footsteps.wav",
	&"red_fox_brush_rustle": WILDLIFE_SFX_DIR + "red_fox_brush_rustle.wav",
	&"eurasian_lynx_raspy_call": WILDLIFE_SFX_DIR + "eurasian_lynx_raspy_call.wav",
	&"eurasian_lynx_growl": WILDLIFE_SFX_DIR + "eurasian_lynx_growl.wav",
	&"eurasian_lynx_footsteps": WILDLIFE_SFX_DIR + "eurasian_lynx_footsteps.wav",
	&"european_hare_distress_call": WILDLIFE_SFX_DIR + "european_hare_distress_call.wav",
	&"european_hare_hop_movement": WILDLIFE_SFX_DIR + "european_hare_hop_movement.wav",
	&"european_hare_forage": WILDLIFE_SFX_DIR + "european_hare_forage.wav",
	&"grey_heron_call": WILDLIFE_SFX_DIR + "grey_heron_call.wav",
	&"grey_heron_wingbeats": WILDLIFE_SFX_DIR + "grey_heron_wingbeats.wav",
	&"grey_heron_wading_splash": WILDLIFE_SFX_DIR + "grey_heron_wading_splash.wav",
	&"mallard_drake_quack": WILDLIFE_SFX_DIR + "mallard_drake_quack.wav",
	&"mallard_duck_calls": WILDLIFE_SFX_DIR + "mallard_duck_calls.wav",
	&"mallard_wingbeats": WILDLIFE_SFX_DIR + "mallard_wingbeats.wav",
	&"mallard_water_splash": WILDLIFE_SFX_DIR + "mallard_water_splash.wav",
	&"white_tailed_eagle_call": WILDLIFE_SFX_DIR + "white_tailed_eagle_call.wav",
	&"white_tailed_eagle_wingbeats": WILDLIFE_SFX_DIR + "white_tailed_eagle_wingbeats.wav",
	&"white_tailed_eagle_landing": WILDLIFE_SFX_DIR + "white_tailed_eagle_landing.wav",
	&"woodland_european_robin_call": WILDLIFE_SFX_DIR + "woodland_european_robin_call.wav",
	&"woodland_great_spotted_woodpecker_drumming": WILDLIFE_SFX_DIR + "woodland_great_spotted_woodpecker_drumming.wav",
	&"woodland_tawny_owl_call": WILDLIFE_SFX_DIR + "woodland_tawny_owl_call.wav",
	&"wetland_kingfisher_call": WILDLIFE_SFX_DIR + "wetland_kingfisher_call.wav",
	&"wetland_swan_call": WILDLIFE_SFX_DIR + "wetland_swan_call.wav",
	&"wetland_kingfisher_flight": WILDLIFE_SFX_DIR + "wetland_kingfisher_flight.wav",
	&"woodland_european_robin_alarm_call": WILDLIFE_SFX_DIR + "woodland_european_robin_alarm_call.wav",
	&"woodland_great_spotted_woodpecker_call": WILDLIFE_SFX_DIR + "woodland_great_spotted_woodpecker_call.wav",
	&"woodland_tawny_owl_alarm_call": WILDLIFE_SFX_DIR + "woodland_tawny_owl_alarm_call.wav",
	&"red_squirrel_alarm_chatter": WILDLIFE_SFX_DIR + "red_squirrel_alarm_chatter.wav",
	&"red_squirrel_branch_movement": WILDLIFE_SFX_DIR + "red_squirrel_branch_movement.wav",
	&"red_squirrel_footsteps": WILDLIFE_SFX_DIR + "red_squirrel_footsteps.wav",
	&"eurasian_otter_chirp": WILDLIFE_SFX_DIR + "eurasian_otter_chirp.wav",
	&"eurasian_otter_diving_splash": WILDLIFE_SFX_DIR + "eurasian_otter_diving_splash.wav",
	&"eurasian_otter_water_movement": WILDLIFE_SFX_DIR + "eurasian_otter_water_movement.wav",
	&"european_badger_digging": WILDLIFE_SFX_DIR + "european_badger_digging.wav",
	&"european_badger_footsteps": WILDLIFE_SFX_DIR + "european_badger_footsteps.wav",
	&"european_badger_growl": WILDLIFE_SFX_DIR + "european_badger_growl.wav",
	&"common_frog_croak": WILDLIFE_SFX_DIR + "common_frog_croak.wav",
	&"common_frog_wetland_call": WILDLIFE_SFX_DIR + "common_frog_wetland_call.wav",
}

const SPECIES_CLIP_TABLE: Dictionary = {
	&"red_deer": {
		&"call": &"red_deer_stag_bellow",
		&"alarm": &"red_deer_stag_bark",
		&"footsteps": &"red_deer_hoofsteps_forest",
		&"brush": &"red_deer_brush_rustle",
	},
	&"roe_deer": {
		&"call": &"roe_deer_contact_call",
		&"alarm": &"roe_deer_bark",
		&"footsteps": &"roe_deer_hoofsteps",
	},
	&"eurasian_moose": {
		&"call": &"eurasian_moose_grunt",
		&"alarm": &"eurasian_moose_grunt",
		&"footsteps": &"eurasian_moose_footsteps",
		&"water": &"eurasian_moose_shallow_water_wading",
	},
	&"wild_boar": {
		&"call": &"wild_boar_grunt",
		&"alarm": &"wild_boar_snort",
		&"footsteps": &"wild_boar_footsteps_forest",
		&"forage": &"wild_boar_wallow",
	},
	&"red_fox": {
		&"call": &"red_fox_yip",
		&"alarm": &"red_fox_bark",
		&"footsteps": &"red_fox_footsteps",
		&"brush": &"red_fox_brush_rustle",
	},
	&"eurasian_lynx": {
		&"call": &"eurasian_lynx_raspy_call",
		&"alarm": &"eurasian_lynx_growl",
		&"footsteps": &"eurasian_lynx_footsteps",
	},
	# Hares are near-silent; their calm cue is the Stage 9 foraging foley.
	&"european_hare": {
		&"call": &"european_hare_forage",
		&"alarm": &"european_hare_distress_call",
		&"footsteps": &"european_hare_hop_movement",
	},
	&"grey_heron": {
		&"call": &"grey_heron_call",
		&"alarm": &"grey_heron_call",
		&"wingbeats": &"grey_heron_wingbeats",
		&"water": &"grey_heron_wading_splash",
	},
	&"mallard": {
		&"call": &"mallard_drake_quack",
		&"alarm": &"mallard_duck_calls",
		&"wingbeats": &"mallard_wingbeats",
		&"water": &"mallard_water_splash",
	},
	&"white_tailed_eagle": {
		&"call": &"white_tailed_eagle_call",
		&"alarm": &"white_tailed_eagle_call",
		&"wingbeats": &"white_tailed_eagle_wingbeats",
		&"landing": &"white_tailed_eagle_landing",
	},
	&"common_kingfisher": {
		&"call": &"wetland_kingfisher_call",
		&"alarm": &"wetland_kingfisher_call",
		&"wingbeats": &"wetland_kingfisher_flight",
	},
	# Hoots/alarm from the Stage 6 owl recordings (Strix aluco) stand in for Bubo bubo.
	&"eurasian_eagle_owl": {
		&"call": &"woodland_tawny_owl_call",
		&"alarm": &"woodland_tawny_owl_alarm_call",
	},
	&"european_robin": {
		&"call": &"woodland_european_robin_call",
		&"alarm": &"woodland_european_robin_alarm_call",
	},
	&"great_spotted_woodpecker": {
		&"call": &"woodland_great_spotted_woodpecker_drumming",
		&"alarm": &"woodland_great_spotted_woodpecker_call",
	},
	&"red_squirrel": {
		&"call": &"red_squirrel_alarm_chatter",
		&"alarm": &"red_squirrel_alarm_chatter",
		&"footsteps": &"red_squirrel_footsteps",
		&"brush": &"red_squirrel_branch_movement",
	},
	&"eurasian_otter": {
		&"call": &"eurasian_otter_chirp",
		&"alarm": &"eurasian_otter_diving_splash",
		&"water": &"eurasian_otter_water_movement",
	},
	&"european_badger": {
		&"call": &"european_badger_digging",
		&"alarm": &"european_badger_growl",
		&"footsteps": &"european_badger_footsteps",
	},
	&"common_frog": {
		&"call": &"common_frog_wetland_call",
		&"alarm": &"common_frog_croak",
	},
}

const LANDMARK_DEFINITIONS: Array[Dictionary] = [
	{
		"id": &"landmark_robin_woodland",
		"species_tag": &"european_robin",
		"clip": &"woodland_european_robin_call",
		"pos": Vector3(-42.0, 21.0, -34.0),
		"phases": [&"dawn", &"day"],
		"period": Vector2(9.0, 18.0),
	},
	{
		"id": &"landmark_woodpecker_pines",
		"species_tag": &"great_spotted_woodpecker",
		"clip": &"woodland_great_spotted_woodpecker_drumming",
		"pos": Vector3(-395.0, 34.0, -640.0),
		"phases": [&"dawn", &"day"],
		"period": Vector2(14.0, 26.0),
	},
	{
		"id": &"landmark_owl_old_growth",
		"species_tag": &"tawny_owl",
		"clip": &"woodland_tawny_owl_call",
		"pos": Vector3(-265.0, 28.0, -310.0),
		"phases": [&"dusk", &"night"],
		"period": Vector2(12.0, 24.0),
	},
	{
		"id": &"landmark_kingfisher_ford",
		"species_tag": &"common_kingfisher",
		"clip": &"wetland_kingfisher_call",
		"pos": Vector3(1055.0, 16.5, 118.0),
		"phases": [&"dawn", &"day", &"dusk"],
		"period": Vector2(11.0, 22.0),
	},
	{
		"id": &"landmark_swan_mirror_lake",
		"species_tag": &"mute_swan",
		"clip": &"wetland_swan_call",
		"pos": Vector3(845.0, 15.2, -985.0),
		"phases": [&"dawn", &"day", &"dusk"],
		"period": Vector2(15.0, 28.0),
	},
]

var observer_pos: Vector3 = Vector3.ZERO
var played_cue_count: int = 0
var skipped_missing_cue_count: int = 0
var landmark_trigger_count: int = 0
var last_played_clip_key: StringName = &""
var last_played_world_pos: Vector3 = Vector3.ZERO

var _streams: Dictionary = {}
var _voice_pool: Array[AudioStreamPlayer3D] = []
var _voice_cursor: int = 0
var _landmark_timers: PackedFloat32Array = PackedFloat32Array()
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 6082026
	_load_streams()
	_build_voice_pool()
	_init_landmark_timers()
	_connect_signals()


func _exit_tree() -> void:
	_disconnect_signals()
	for p: AudioStreamPlayer3D in _voice_pool:
		if p != null:
			p.stop()
			p.stream = null
	_voice_pool.clear()
	_streams.clear()


func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	tick_acoustic_landmarks(delta)


static func resolve_species_clip_key(species_id: StringName, cue_kind: StringName) -> StringName:
	var smap: Dictionary = SPECIES_CLIP_TABLE.get(species_id, {}) as Dictionary
	if cue_kind == &"forage" and not smap.has(&"forage"):
		cue_kind = &"call"
	if smap.is_empty() or not smap.has(cue_kind):
		return &""
	return smap[cue_kind] as StringName


func play_species_cue_3d(
	species_id: StringName,
	cue_kind: StringName,
	world_pos: Vector3,
	loudness: float = 0.75
) -> bool:
	var clip_key: StringName = resolve_species_clip_key(species_id, cue_kind)
	if clip_key == &"" or not _streams.has(clip_key):
		skipped_missing_cue_count += 1
		return false
	if observer_pos != Vector3.ZERO and world_pos.distance_to(observer_pos) > MAX_AUDIBLE_DIST_M:
		return false
	return _dispatch_3d_clip(clip_key, world_pos, loudness, _rng.randf_range(0.93, 1.07))


func trigger_landmark_by_id(landmark_id: StringName) -> bool:
	for def: Dictionary in LANDMARK_DEFINITIONS:
		if (def["id"] as StringName) == landmark_id:
			var clip_key: StringName = def["clip"] as StringName
			var pos: Vector3 = def["pos"] as Vector3
			var sp_tag: StringName = def["species_tag"] as StringName
			var ok: bool = _dispatch_3d_clip(clip_key, pos, 0.80, _rng.randf_range(0.95, 1.05))
			if ok:
				landmark_trigger_count += 1
				Signals.acoustic_landmark_triggered.emit(landmark_id, sp_tag, pos)
			return ok
	return false


func tick_acoustic_landmarks(delta: float) -> void:
	var phase_id: StringName = GameClock.get_phase() if GameClock != null else &"dawn"
	var w_id: StringName = GameClock.weather_id if GameClock != null else &"clear"
	if w_id == &"storm":
		return
	for i: int in range(LANDMARK_DEFINITIONS.size()):
		_landmark_timers[i] -= delta
		if _landmark_timers[i] > 0.0:
			continue
		var def: Dictionary = LANDMARK_DEFINITIONS[i]
		var period: Vector2 = def["period"] as Vector2
		_landmark_timers[i] = _rng.randf_range(period.x, period.y)
		var phases: Array = def["phases"]
		if not phases.has(phase_id):
			continue
		var pos: Vector3 = def["pos"] as Vector3
		if observer_pos == Vector3.ZERO or pos.distance_to(observer_pos) <= 260.0:
			trigger_landmark_by_id(def["id"] as StringName)


func get_loaded_clip_count() -> int:
	return _streams.size()


func _dispatch_3d_clip(
	clip_key: StringName,
	world_pos: Vector3,
	loudness: float,
	pitch: float
) -> bool:
	var stream: AudioStream = _streams.get(clip_key) as AudioStream
	if stream == null or _voice_pool.is_empty():
		return false
	var voice: AudioStreamPlayer3D = _voice_pool[_voice_cursor]
	_voice_cursor = (_voice_cursor + 1) % _voice_pool.size()

	var dist: float = world_pos.distance_to(observer_pos)
	var w_id: StringName = GameClock.weather_id if GameClock != null else &"clear"
	var weather_hf_muffle: float = 0.72 if (w_id == &"rain" or w_id == &"fog" or w_id == &"storm") else 1.0

	voice.global_position = world_pos
	voice.stream = stream
	voice.pitch_scale = pitch
	voice.volume_db = lerpf(-15.0, 0.0, clampf(loudness, 0.1, 1.0))
	voice.attenuation_filter_cutoff_hz = clampf(
		lerpf(16500.0, 2300.0, clampf(dist / MAX_AUDIBLE_DIST_M, 0.0, 1.0)) * weather_hf_muffle,
		1400.0,
		18000.0
	)
	if not AppConfig.headless_mode:
		voice.play()

	played_cue_count += 1
	last_played_clip_key = clip_key
	last_played_world_pos = world_pos
	return true


func _load_streams() -> void:
	_streams.clear()
	for key_v: Variant in CLIP_FILES.keys():
		var key: StringName = key_v as StringName
		var path: String = str(CLIP_FILES[key])
		if ResourceLoader.exists(path):
			var s: AudioStream = load(path) as AudioStream
			if s != null:
				_streams[key] = s


func _build_voice_pool() -> void:
	_voice_pool.clear()
	var bus_name: StringName = &"Wildlife" if AudioServer.get_bus_index(&"Wildlife") >= 0 else &"Master"
	for i: int in range(VOICE_POOL_SIZE):
		var p := AudioStreamPlayer3D.new()
		p.name = "WildlifeVoice3D_%d" % i
		p.bus = bus_name
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.unit_size = 9.5
		p.max_distance = MAX_AUDIBLE_DIST_M
		p.panning_strength = 1.0
		add_child(p)
		_voice_pool.append(p)


func _init_landmark_timers() -> void:
	_landmark_timers.resize(LANDMARK_DEFINITIONS.size())
	for i: int in range(LANDMARK_DEFINITIONS.size()):
		var period: Vector2 = LANDMARK_DEFINITIONS[i]["period"] as Vector2
		_landmark_timers[i] = _rng.randf_range(2.5, period.x)


func _connect_signals() -> void:
	Signals.player_heading_changed.connect(_on_player_heading_changed)
	Signals.wildlife_vocalized.connect(_on_wildlife_vocalized)
	Signals.wildlife_motion_sfx.connect(_on_wildlife_motion_sfx)


func _disconnect_signals() -> void:
	if Signals.player_heading_changed.is_connected(_on_player_heading_changed):
		Signals.player_heading_changed.disconnect(_on_player_heading_changed)
	if Signals.wildlife_vocalized.is_connected(_on_wildlife_vocalized):
		Signals.wildlife_vocalized.disconnect(_on_wildlife_vocalized)
	if Signals.wildlife_motion_sfx.is_connected(_on_wildlife_motion_sfx):
		Signals.wildlife_motion_sfx.disconnect(_on_wildlife_motion_sfx)


func _on_player_heading_changed(_yaw_deg: float, world_pos: Vector3) -> void:
	observer_pos = world_pos


func _on_wildlife_vocalized(
	_creature_id: int,
	species_id: StringName,
	cue_kind: StringName,
	world_pos: Vector3,
	loudness: float
) -> void:
	play_species_cue_3d(species_id, cue_kind, world_pos, loudness)


func _on_wildlife_motion_sfx(
	_creature_id: int,
	species_id: StringName,
	motion_kind: StringName,
	world_pos: Vector3,
	loudness: float
) -> void:
	play_species_cue_3d(species_id, motion_kind, world_pos, loudness)
