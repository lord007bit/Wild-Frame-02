class_name PlayerMovementConfig
extends Resource
## Tunable first-person movement, stamina, breath-hold, camera feel, slope,
## mantle, and acoustic emission parameters (PLAN.md §3.1, §3.2, §18).

# Horizontal movement speeds (m/s)
@export var walk_speed: float = 4.2
@export var sprint_speed: float = 6.8
@export var crouch_speed: float = 2.05
@export var careful_speed: float = 1.65
@export var photo_move_speed: float = 1.85
@export var binoculars_move_speed: float = 2.15

# Acceleration & air physics
@export var ground_accel: float = 14.5
@export var ground_decel: float = 18.0
@export var air_control_accel: float = 4.2
@export var jump_velocity: float = 4.5
@export var gravity_mps2: float = 9.8

# Capsule & stance dimensions (meters)
@export var capsule_radius: float = 0.34
@export var standing_height: float = 1.78
@export var crouching_height: float = 1.12
@export var standing_eye_height: float = 1.64
@export var crouching_eye_height: float = 1.00
@export var stance_lerp_speed: float = 11.0

# Terrain-aware slope & kinematic mantle parameters
@export var max_slope_deg: float = 42.0
@export var floor_snap_length: float = 0.28
@export var uphill_min_speed_scale: float = 0.68
@export var mantle_min_height: float = 0.38
@export var mantle_max_height: float = 1.25
@export var mantle_forward_probe: float = 0.78
@export var mantle_duration_sec: float = 0.30

# Stamina model
@export var max_stamina: float = 100.0
@export var sprint_drain_per_sec: float = 18.0
@export var recover_idle_per_sec: float = 22.0
@export var recover_walk_per_sec: float = 12.0
@export var recover_crouch_per_sec: float = 18.0
@export var exhaustion_recover_threshold: float = 25.0

# Breath-hold & weapon/optics steadiness (PLAN.md §18)
@export var breath_hold_max_sec: float = 4.0
@export var breath_recover_per_sec: float = 1.25
@export var base_sway_deg: float = 0.16
@export var exhausted_sway_multiplier: float = 2.6
@export var breath_hold_sway_multiplier: float = 0.18

# Head-bob, landing dip, look-ahead & peek lean
@export var bob_freq_per_mps: float = 1.85
@export var bob_amp_vertical_m: float = 0.026
@export var bob_amp_horizontal_m: float = 0.015
@export var landing_dip_max_m: float = 0.13
@export var look_ahead_deg: float = 1.5
@export var lean_offset_m: float = 0.32
@export var lean_roll_deg: float = 7.0

# Acoustic emission base loudness [0.0 .. 1.0] & step strides (meters)
@export var noise_idle: float = 0.02
@export var noise_crouch: float = 0.08
@export var noise_careful: float = 0.13
@export var noise_walk: float = 0.42
@export var noise_sprint: float = 0.85
@export var noise_landing_scale: float = 0.75
@export var stride_walk_m: float = 1.75
@export var stride_sprint_m: float = 2.25
@export var stride_crouch_m: float = 1.35
@export var stride_careful_m: float = 1.25
