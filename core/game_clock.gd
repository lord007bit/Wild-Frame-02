extends Node
## Simulation clock (`GameClock` autoload) tracking reserve time-of-day (0..24h)
## and emitting `Signals.day_phase_changed` across dawn/day/dusk/night boundaries.

const PHASE_DAWN: StringName = &"dawn"
const PHASE_DAY: StringName = &"day"
const PHASE_DUSK: StringName = &"dusk"
const PHASE_NIGHT: StringName = &"night"

const WEATHER_CLEAR: StringName = &"clear"
const WEATHER_OVERCAST: StringName = &"overcast"
const WEATHER_FOG: StringName = &"fog"
const WEATHER_RAIN: StringName = &"rain"
const WEATHER_WIND: StringName = &"wind"
const WEATHER_STORM: StringName = &"storm"

const ALL_WEATHERS: Array[StringName] = [
	WEATHER_CLEAR,
	WEATHER_OVERCAST,
	WEATHER_FOG,
	WEATHER_RAIN,
	WEATHER_WIND,
	WEATHER_STORM,
]

var hour_24: float = 6.5
## Stage 8: expedition day counter (increments each time the clock wraps past midnight).
var day_index: int = 1
var game_minutes_per_real_second: float = 1.0
var paused: bool = false
var wind_direction_xz: Vector2 = Vector2(0.948683, 0.316228)
var wind_speed_mps: float = 3.2
var wind_gust_mps: float = 0.4
var weather_id: StringName = &"clear"
var weather_intensity: float = 0.0
var _current_phase: StringName = &""


func _ready() -> void:
	_current_phase = compute_phase_for_hour(hour_24)


func _process(delta: float) -> void:
	if paused or delta <= 0.0:
		return
	advance_hours((delta * game_minutes_per_real_second) / 60.0)


func set_time_hours(new_hour_24: float) -> void:
	hour_24 = fposmod(new_hour_24, 24.0)
	_check_phase_transition()


func advance_hours(delta_hours: float) -> void:
	if delta_hours > 0.0:
		day_index += int(floorf((hour_24 + delta_hours) / 24.0))
	hour_24 = fposmod(hour_24 + delta_hours, 24.0)
	_check_phase_transition()


## Stage 8: start a fresh expedition (Day 1, 06:30, calm clear weather).
func reset_for_new_expedition() -> void:
	day_index = 1
	set_time_hours(6.5)
	set_weather(WEATHER_CLEAR, 0.0)


func get_phase() -> StringName:
	return _current_phase


func set_wind(dir_xz: Vector2, speed_mps: float) -> void:
	if dir_xz.length_squared() > 0.0001:
		wind_direction_xz = dir_xz.normalized()
	wind_speed_mps = maxf(0.0, speed_mps)
	Signals.wind_changed.emit(wind_direction_xz, wind_speed_mps)


func set_weather(new_weather_id: StringName, intensity: float = 0.5) -> void:
	weather_id = new_weather_id if not String(new_weather_id).is_empty() else WEATHER_CLEAR
	weather_intensity = clampf(intensity, 0.0, 1.0)
	Signals.weather_changed.emit(weather_id, weather_intensity)


func format_clock_hhmm() -> String:
	var wrapped: float = fposmod(hour_24, 24.0)
	var hh: int = int(floorf(wrapped)) % 24
	var mm: int = int(floorf((wrapped - floorf(wrapped)) * 60.0)) % 60
	return "%02d:%02d" % [hh, mm]


func get_wind_cardinal() -> String:
	var angle_deg: float = fposmod(rad_to_deg(atan2(wind_direction_xz.x, -wind_direction_xz.y)), 360.0)
	var dirs: Array[String] = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
	var idx: int = int(roundf(angle_deg / 45.0)) % 8
	return dirs[idx]


static func compute_phase_for_hour(h: float) -> StringName:
	var wrapped: float = fposmod(h, 24.0)
	if wrapped >= 5.0 and wrapped < 8.0:
		return PHASE_DAWN
	if wrapped >= 8.0 and wrapped < 18.0:
		return PHASE_DAY
	if wrapped >= 18.0 and wrapped < 21.0:
		return PHASE_DUSK
	return PHASE_NIGHT


func _check_phase_transition() -> void:
	var next_phase: StringName = compute_phase_for_hour(hour_24)
	if next_phase != _current_phase:
		_current_phase = next_phase
		Signals.day_phase_changed.emit(_current_phase, hour_24)
