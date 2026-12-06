class_name SurfaceAcousticProfile
extends Resource
## Acoustic, traction, and decal properties for one ground surface material.

@export var surface_id: StringName = &"grass"
@export var display_name: String = "Meadow grass"
@export var walk_noise_multiplier: float = 1.0
@export var stealth_noise_multiplier: float = 0.9
@export var sprint_noise_multiplier: float = 1.05
@export var speed_multiplier: float = 1.0
@export var leaves_footprint_decal: bool = true
@export var decal_tint: Color = Color(0.10, 0.11, 0.09, 0.36)


func noise_multiplier_for_gait(gait_id: StringName) -> float:
	if gait_id == &"crouch" or gait_id == &"careful":
		return stealth_noise_multiplier
	if gait_id == &"sprint":
		return sprint_noise_multiplier
	return walk_noise_multiplier
