extends Node
## Central immutable runtime configuration, collision bitmasks, quality presets,
## and Stage 1 comfort/accessibility toggles (PLAN.md §18).

const PROJECT_VERSION: String = "0.6.0-stage5"
const PINNED_GODOT_MAJOR: int = 4
const PINNED_GODOT_MINOR: int = 7

# Physics 3D collision layer bitmasks (matches project.godot layer_names/3d_physics)
const LAYER_TERRAIN: int = 1 << 0
const LAYER_ENVIRONMENT_STATIC: int = 1 << 1
const LAYER_PLAYER: int = 1 << 2
const LAYER_WILDLIFE: int = 1 << 3
const LAYER_INTERACTABLE: int = 1 << 4
const LAYER_WATER: int = 1 << 5
const LAYER_PHOTO_SUBJECT: int = 1 << 6
const LAYER_TRIGGER_ZONE: int = 1 << 7

const MIN_COMFORT_FOV_DEG: float = 18.0
const MIN_OPTICAL_TELEPHOTO_VFOV_DEG: float = 2.0
const MAX_COMFORT_FOV_DEG: float = 95.0

enum QualityPreset {
	LOW = 0,
	MEDIUM = 1,
	HIGH = 2,
	ULTRA = 3,
}

var quality_preset: QualityPreset = QualityPreset.HIGH
var headless_mode: bool = false

# Comfort & accessibility flags (PLAN.md §18)
var base_fov_deg: float = 68.0
var head_bob_enabled: bool = true
var stamina_enabled: bool = true
var reduced_motion: bool = false
var mouse_sensitivity: float = 0.0022


func _ready() -> void:
	headless_mode = DisplayServer.get_name() == "headless"


func set_quality_preset(preset: QualityPreset) -> void:
	quality_preset = preset


func set_base_fov_deg(fov_deg: float) -> void:
	base_fov_deg = clampf(fov_deg, 55.0, MAX_COMFORT_FOV_DEG)
