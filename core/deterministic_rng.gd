extends Node
## Seeded multi-stream RNG (`DeterministicRng` autoload) for reproducible world
## placement, wildlife decisions, weather transitions, and headless tests.

const DEFAULT_MASTER_SEED: int = 20261205

var _master_seed: int = DEFAULT_MASTER_SEED
var _streams: Dictionary = {}


func _ready() -> void:
	set_master_seed(DEFAULT_MASTER_SEED)


func set_master_seed(new_seed: int) -> void:
	_master_seed = new_seed
	_streams.clear()


func get_master_seed() -> int:
	return _master_seed


func stream(stream_name: StringName) -> RandomNumberGenerator:
	if _streams.has(stream_name):
		return _streams[stream_name] as RandomNumberGenerator
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var derived_seed: int = int((_master_seed * 1103515245 + String(stream_name).hash()) & 0x7FFFFFFFFFFFFFFF)
	rng.seed = derived_seed
	_streams[stream_name] = rng
	return rng


func randf_range_stream(stream_name: StringName, min_val: float, max_val: float) -> float:
	return stream(stream_name).randf_range(min_val, max_val)


func randi_range_stream(stream_name: StringName, min_val: int, max_val: int) -> int:
	return stream(stream_name).randi_range(min_val, max_val)
