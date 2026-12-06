extends Node
## Central typed EventBus (`Signals` autoload) decoupling WILD FRAME domains.
## Systems emit and subscribe here rather than reaching across sibling folders.

# World, time & weather
signal day_phase_changed(new_phase: StringName, hour_24: float)
signal weather_changed(weather_id: StringName, intensity: float)
signal region_entered(region_id: StringName, world_position: Vector3)

# Player presence, movement & acoustics
signal noise_emitted(world_position: Vector3, loudness: float, source_tag: StringName)
signal equipment_changed(equipment_id: StringName, is_raised: bool)

# Wildlife perception & AI
signal wildlife_alerted(creature_id: int, species_id: StringName, alert_state: StringName, world_position: Vector3)
signal wildlife_observed(species_id: StringName, behavior_tag: StringName, distance_m: float)

# Photography & progression
signal photo_captured(photo_id: StringName, species_id: StringName, score: float)
signal assignment_updated(assignment_id: StringName, completed: bool)
