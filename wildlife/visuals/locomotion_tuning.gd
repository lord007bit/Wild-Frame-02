class_name LocomotionTuning
extends RefCounted
## Per-species gait selection and clip playback rates (playtest #28).
## Before: every species used the roe deer's reference speeds (1.65 / 3.9 / 9.2 m/s) to
## scale its walk/trot/run clips, so a moose or a hare slid its feet, and the gait
## thresholds had no hysteresis, so walk and trot flickered and restarted clips.
## Now each clip's sync speed is the species' own gait speed (what the AI actually moves
## at), kept inside a size-plausible band (Froude scaling from shoulder height), and
## gait changes need a margin past the boundary before they switch back.

const GRAVITY: float = 9.81
## Froude numbers (v² / g·h) bounding plausible walk / trot / run speeds.
const FROUDE_WALK: Vector2 = Vector2(0.08, 0.6)
const FROUDE_TROT: Vector2 = Vector2(0.5, 3.5)
const FROUDE_RUN: Vector2 = Vector2(2.5, 40.0)
const HYSTERESIS: float = 0.12
const PLAYBACK_MIN: float = 0.55
const PLAYBACK_MAX: float = 1.7

const GAIT_IDLE: StringName = &"idle"
const GAIT_WALK: StringName = &"walk"
const GAIT_TROT: StringName = &"trot"
const GAIT_RUN: StringName = &"run"


## Clip sync speeds (m/s): x = walk, y = trot, z = run.
static func sync_speeds(species: SpeciesResource) -> Vector3:
	if species == null:
		return Vector3(1.65, 3.9, 9.2)
	var h: float = maxf(species.shoulder_height_m, 0.08)
	var walk: float = _froude_clamp(species.walk_speed_mps, h, FROUDE_WALK)
	var trot: float = maxf(_froude_clamp(species.trot_speed_mps, h, FROUDE_TROT), walk * 1.4)
	var run: float = maxf(_froude_clamp(species.flee_speed_mps, h, FROUDE_RUN), trot * 1.3)
	return Vector3(walk, trot, run)


## Gait for `speed` given the previous gait, with hysteresis around each boundary.
static func select_gait(prev_gait: StringName, speed: float, sync: Vector3) -> StringName:
	var idle_walk: float = maxf(0.32, sync.x * 0.35)
	var walk_trot: float = sqrt(sync.x * sync.y)
	var trot_run: float = sqrt(sync.y * sync.z)
	var bounds: Array[float] = [idle_walk, walk_trot, trot_run]
	var gaits: Array[StringName] = [GAIT_IDLE, GAIT_WALK, GAIT_TROT, GAIT_RUN]
	var cur: int = maxi(gaits.find(prev_gait), 0)
	# Step up while above the next boundary (+margin), down while below the lower one (-margin).
	while cur < 3 and speed > bounds[cur] * (1.0 + HYSTERESIS):
		cur += 1
	while cur > 0 and speed < bounds[cur - 1] * (1.0 - HYSTERESIS):
		cur -= 1
	return gaits[cur]


## Playback rate that keeps the feet planted for `gait` at `speed`.
static func playback_rate(gait: StringName, speed: float, sync: Vector3) -> float:
	var ref: float = 0.0
	match gait:
		GAIT_WALK:
			ref = sync.x
		GAIT_TROT:
			ref = sync.y
		GAIT_RUN:
			ref = sync.z
	if ref <= 0.0:
		return 1.0
	return clampf(speed / ref, PLAYBACK_MIN, PLAYBACK_MAX)


static func _froude_clamp(speed: float, h: float, froude: Vector2) -> float:
	var lo: float = sqrt(froude.x * GRAVITY * h)
	var hi: float = sqrt(froude.y * GRAVITY * h)
	return clampf(speed, lo, hi)
