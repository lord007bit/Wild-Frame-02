class_name SpeciesResource
extends Resource
## Data-driven ecological, sensory, locomotion, circadian, and Field Guide
## naturalist profile for a reserve wildlife species (`data/wildlife/`,
## PLAN.md §4.1, §7.1, §8.3, §20, §22).

@export var species_id: StringName = &"roe_deer"
@export var common_name: String = "Roe Deer"
@export var scientific_name: String = "Capreolus capreolus"
@export var diet_type: StringName = &"grazer"

# Taxonomic & Field Guide notes (Stage 5)
@export var taxonomic_order: String = "Artiodactyla"
@export var taxonomic_family: String = "Cervidae"
@export var conservation_status: String = "Least Concern (IUCN)"
@export var active_hours_summary: String = "Crepuscular (05:00–08:30, 17:30–21:00)"
@export var track_description: String = "Narrow cloven heart-shaped hoofprint (4.5 cm); cylindrical dark pellets."
@export var field_notes: String = "Browses woodland edges and dewy clearings; barks sharply when wind-scented."
@export var base_photo_credits: int = 45
@export var has_rigged_glb: bool = true

# Physical dimensions & visual palette
@export var body_length_m: float = 1.18
@export var shoulder_height_m: float = 0.76
@export var primary_coat_color: Color = Color(0.54, 0.36, 0.22, 1.0)
@export var secondary_coat_color: Color = Color(0.84, 0.80, 0.72, 1.0)

# Locomotion
@export var walk_speed_mps: float = 1.65
@export var trot_speed_mps: float = 3.6
@export var flee_speed_mps: float = 9.4
@export var turn_rate_rad: float = 4.2
@export var zig_zag_flee: bool = false

# Social & habitat ecology
@export var preferred_biomes: Array[StringName] = [&"mixed_woodland", &"dense_forest"]
@export var is_herding: bool = true
@export var is_flocking: bool = false
@export var water_affinity: float = 0.45
@export var group_size_min: int = 2
@export var group_size_max: int = 4
@export var home_radius_m: float = 65.0
@export var rarity_weight: float = 1.0

# Circadian activity curve (0.0 = asleep/roosting .. 1.0 = peak foraging)
@export var dawn_activity: float = 1.0
@export var day_activity: float = 0.60
@export var dusk_activity: float = 1.0
@export var night_activity: float = 0.35

# Multi-modal perception & temperament
@export var sight_range_m: float = 58.0
@export var sight_fov_deg: float = 230.0
@export var hearing_sensitivity: float = 1.05
@export var scent_range_m: float = 46.0
@export var curiosity: float = 0.25
@export var comfort_distance_m: float = 34.0
@export var curious_threshold: float = 0.20
@export var suspicious_threshold: float = 0.40
@export var alert_threshold: float = 0.62
@export var flee_threshold: float = 0.82


func activity_for_phase(phase_id: StringName) -> float:
	match phase_id:
		&"dawn":
			return dawn_activity
		&"day":
			return day_activity
		&"dusk":
			return dusk_activity
		&"night":
			return night_activity
		_:
			return day_activity
