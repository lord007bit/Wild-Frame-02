extends Node
## Central typed EventBus (`Signals` autoload) decoupling WILD FRAME domains.
## Systems emit and subscribe here rather than reaching across sibling folders.

# World, time & weather
signal day_phase_changed(new_phase: StringName, hour_24: float)
signal weather_changed(weather_id: StringName, intensity: float)
signal wind_changed(wind_direction_xz: Vector2, wind_speed_mps: float)
signal region_entered(region_id: StringName, world_position: Vector3)
signal poi_discovered(poi_id: StringName, display_name: String, icon_kind: StringName, world_position: Vector3)
signal streaming_cells_changed(active_cell_count: int, center_cell: Vector2i)
signal map_toggled(is_open: bool)

# Player presence, movement, stamina & acoustics
signal player_state_changed(previous_state: StringName, new_state: StringName)
signal player_stamina_changed(current_stamina: float, max_stamina: float, is_exhausted: bool)
signal player_noise_level_changed(ambient_loudness: float, stance_id: StringName, surface_id: StringName)
signal footstep_triggered(world_position: Vector3, surface_id: StringName, gait_id: StringName, loudness: float)
signal noise_emitted(world_position: Vector3, loudness: float, source_tag: StringName)
signal equipment_changed(equipment_id: StringName, is_raised: bool)
signal tripod_state_changed(is_deployed: bool, world_position: Vector3)
signal breath_hold_changed(is_holding: bool, remaining_ratio: float)
signal interaction_prompt_changed(prompt_text: String, target_id: StringName, can_interact: bool)
signal interaction_performed(target_id: StringName, interaction_kind: StringName, world_position: Vector3)
signal player_heading_changed(yaw_degrees: float, world_position: Vector3)

# Wildlife perception & AI
signal wildlife_alerted(creature_id: int, species_id: StringName, alert_state: StringName, world_position: Vector3)
signal wildlife_observed(species_id: StringName, behavior_tag: StringName, distance_m: float)

# Photography & progression
signal camera_settings_changed(settings_snapshot: Dictionary)
signal camera_af_updated(locked: bool, focus_distance_m: float, norm_point: Vector2, subject_species: StringName)
signal camera_shutter_fired(is_burst_frame: bool, shutter_s: float, focal_mm: float)
signal camera_dial_adjusted(control_name: StringName)
signal camera_lens_zoomed(focal_mm: float)
signal photo_captured(photo_id: StringName, species_id: StringName, score: float)
signal photo_evaluated(photo_record: Resource)
signal gallery_toggled(is_open: bool)
signal assignment_updated(assignment_id: StringName, completed: bool)

# Stage 5 — Field Guide, Assignments, Economy, Unlocks, Tracking & Save/Load
signal field_guide_toggled(is_open: bool)
signal field_guide_tab_changed(tab_id: StringName)
signal species_discovered(species_id: StringName, discovery_source: StringName)
signal species_entry_updated(species_id: StringName, best_score: float, photo_count: int)
signal photo_pinned_to_guide(species_id: StringName, photo_id: StringName)
signal assignment_completed(assignment_id: StringName, credits_awarded: int, reputation_awarded: int)
signal economy_changed(credits: int, reputation: int, rank_title: String)
signal gear_unlocked(item_id: StringName, category: StringName)
signal gear_equipped(item_id: StringName, category: StringName)
signal portable_blind_changed(is_deployed: bool, world_position: Vector3)
signal wildlife_call_used(target_species_id: StringName, world_position: Vector3, effective_radius_m: float)
## Audible call/whistle (#11): `call_id` is the gear item, or `&"hand_whistle"` with none equipped.
signal wildlife_call_sounded(call_id: StringName, world_position: Vector3)
signal tracking_clue_inspected(
	clue_id: StringName,
	species_id: StringName,
	clue_kind: StringName,
	age_minutes: float,
	heading_xz: Vector2
)
signal hud_toast_requested(message: String)
signal ui_feedback_requested(cue_id: StringName)
signal save_completed(slot_id: StringName, schema_version: int)
signal load_completed(slot_id: StringName, schema_version: int)

# Stage 6 — Immersion: Day-Night, Weather, Spatial Wildlife Audio & Atmosphere
signal atmosphere_updated(snapshot: Dictionary)
signal thunder_triggered(intensity: float, delay_sec: float)
signal wildlife_vocalized(
	creature_id: int,
	species_id: StringName,
	cue_kind: StringName,
	world_position: Vector3,
	loudness: float
)
signal wildlife_motion_sfx(
	creature_id: int,
	species_id: StringName,
	motion_kind: StringName,
	world_position: Vector3,
	loudness: float
)
signal acoustic_landmark_triggered(
	landmark_id: StringName,
	species_tag: StringName,
	world_position: Vector3
)

# Stage 7 — Visual & Art Pass: Safari Cruiser fast travel, vehicle hide, spotting scopes
signal vehicle_travel_completed(
	destination_poi_id: StringName,
	deck_world_position: Vector3,
	distance_m: float,
	travel_hours: float
)
signal vehicle_hide_changed(is_occupied: bool, world_position: Vector3)
signal spotting_scope_used(scope_id: StringName, world_position: Vector3, scan_radius_m: float)

# --- Stage 8: front-end, drivable cruiser, content expansion ---
signal settings_changed(settings_snapshot: Dictionary)
signal game_world_ready(scene_name: StringName)
signal pause_menu_toggled(is_open: bool)
signal vehicle_drive_state_changed(is_driving: bool, speed_mps: float)
signal rare_encounter_started(encounter_id: StringName, display_name: String, world_position: Vector3)
signal rare_encounter_photographed(encounter_id: StringName, photo_id: StringName)
signal secret_discovered(secret_id: StringName, display_name: String, world_position: Vector3)
signal field_modifiers_changed(modifiers: Dictionary)

# --- Playtest sprint: interactions, seats, optics, blind, flashlight ---------------
## A seat/viewing-port prop asks the player to sit: camera eye transform (world), where
## to stand up, how far the head may turn from the seat's forward (deg), and a kind tag.
signal seat_requested(eye_world: Transform3D, exit_world: Vector3, yaw_limit_deg: float, seat_kind: StringName)
signal player_seat_changed(is_seated: bool, seat_kind: StringName)
## Fixed optics (tower telescope): eye transform, pan/tilt limits (deg), zoom range (x).
signal optics_view_requested(scope_id: StringName, eye_world: Transform3D, pan_limit_deg: float, tilt_limit_deg: float, zoom_min: float, zoom_max: float)
signal optics_view_changed(is_active: bool, scope_id: StringName, magnification: float)
signal item_picked_up(item_id: StringName, display_name: String, world_position: Vector3)
signal door_toggled(door_id: StringName, is_open: bool, world_position: Vector3)
signal poi_inspected(poi_id: StringName, world_position: Vector3)
signal flashlight_toggled(is_on: bool)
## Pop-up blind placement: progression asks (centre ahead of the player, yaw with the
## door facing back toward them); the world validates ground/slope/water/overlap and
## answers with the final grounded centre or a reason it cannot be pitched there.
signal portable_blind_deploy_requested(center: Vector3, yaw_rad: float)
signal portable_blind_placement_resolved(ok: bool, center: Vector3, yaw_rad: float, reason: String)
