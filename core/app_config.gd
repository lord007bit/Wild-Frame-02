extends Node
## Central immutable runtime configuration, collision bitmasks, and quality presets.

const PROJECT_VERSION: String = "0.1.0-stage0"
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

enum QualityPreset {
	LOW = 0,
	MEDIUM = 1,
	HIGH = 2,
	ULTRA = 3,
}

var quality_preset: QualityPreset = QualityPreset.HIGH
var headless_mode: bool = false


func _ready() -> void:
	headless_mode = DisplayServer.get_name() == "headless"


func set_quality_preset(preset: QualityPreset) -> void:
	quality_preset = preset
