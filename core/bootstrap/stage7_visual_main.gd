class_name Stage7VisualMain
extends Stage6ImmersionMain
## Stage 7 Visual & Art Pass bootstrapper (`res://core/bootstrap/`, PLAN.md §8.3, §13 Stage 7).
## Inherits the full Stage 6 sanctuary and adds:
## - 18 rigged species (8 Stage 7 additions), 51 wildlife `.wav` cues, 18 Field Guide silhouettes
## - Photoreal Baltic pine / black alder / goat willow / spindle flora, Megascans reeds,
##   ferns, grass clumps & mossy rocks, Poly Haven boulders (via `ReserveWorld`)
## - Landmark dressing: signposts, cairns, fences, picnic tables, footbridge, oak grove,
##   interactive spotting telescopes (via `PoiBuilder` / `PoiDressingBuilder`)
## - Persistent interactive `SafariCruiserVehicle`: fast travel between discovered
##   landmarks (costs clock time, flushes wildlife) + elevated spotting deck / vehicle hide
## - Photoreal soil tracking-clue decals and the GLB portable pop-up blind.

const CRUISER_HOME_POI: StringName = &"ranger_camp"

var safari_cruiser: SafariCruiserVehicle


func _build_stage_extensions() -> void:
	safari_cruiser = SafariCruiserVehicle.new()
	safari_cruiser.name = "SafariCruiser"
	safari_cruiser.height_sampler = Callable(reserve_world, "sample_ground_height")
	add_child(safari_cruiser)
	var engine_audio := VehicleAudioController.new()
	engine_audio.name = "VehicleAudio"
	safari_cruiser.add_child(engine_audio)
	safari_cruiser.park_at(CRUISER_HOME_POI)
	Signals.interaction_performed.connect(_on_interaction_performed)


func _exit_tree() -> void:
	super._exit_tree()
	if Signals.interaction_performed.is_connected(_on_interaction_performed):
		Signals.interaction_performed.disconnect(_on_interaction_performed)


func _smoke_boot_message() -> String:
	return "[Stage7VisualMain] 4x4 km reserve + 18 rigged species + photoreal flora/landmarks + Safari Cruiser booted cleanly under Godot %s."


## Drives the cruiser to the next discovered landmark (or `poi_id` if given), advances
## the field clock by the drive time and places the player on the spotting deck.
func drive_safari_cruiser(poi_id: StringName = &"") -> Dictionary:
	if safari_cruiser == null:
		return {"ok": false}
	var dest: StringName = poi_id
	if dest == &"":
		dest = safari_cruiser.pick_next_destination(_discovered_poi_ids())
	if dest == &"":
		Signals.hud_toast_requested.emit("Discover another landmark to unlock a Safari Cruiser route")
		return {"ok": false}
	var res: Dictionary = safari_cruiser.travel_to(dest)
	if not bool(res.get("ok", false)):
		return res
	if GameClock != null:
		GameClock.advance_hours(float(res["hours"]))
	if reserve_world != null and reserve_world.atmosphere_director != null:
		reserve_world.atmosphere_director.evaluate_immediate(0.0)
	board_cruiser_deck()
	var def: Dictionary = PoiCatalog.get_definition(dest)
	Signals.hud_toast_requested.emit("Drove %.1f km to %s (%d min)" % [
		float(res["distance_m"]) / 1000.0, str(def.get("display_name", dest)), roundi(float(res["hours"]) * 60.0)
	])
	return res


func board_cruiser_deck() -> void:
	if safari_cruiser == null or player == null:
		return
	player.global_position = safari_cruiser.get_deck_world_position() + Vector3(0.0, 0.08, 0.0)
	player.velocity = Vector3.ZERO
	var yaw_deg: float = fposmod(-rad_to_deg(player.camera_rig.yaw_rad), 360.0) if player.camera_rig != null else 0.0
	Signals.player_heading_changed.emit(yaw_deg, player.global_position)


func build_full_save_payload() -> Dictionary:
	var payload: Dictionary = super.build_full_save_payload()
	if safari_cruiser != null:
		payload["vehicle"] = {"stop_id": String(safari_cruiser.current_stop_id)}
	return payload


func apply_full_save_payload(payload: Dictionary) -> void:
	super.apply_full_save_payload(payload)
	var migrated: Dictionary = SaveSchemaMigrator.migrate_to_latest(payload)
	var vd: Dictionary = migrated.get("vehicle", {}) as Dictionary
	if safari_cruiser != null:
		var stop := StringName(str(vd.get("stop_id", CRUISER_HOME_POI)))
		safari_cruiser.park_at(stop if PoiCatalog.has_poi(stop) else CRUISER_HOME_POI)


func _discovered_poi_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	if gps_map == null:
		return out
	for pid_v: Variant in gps_map.discovered_pois.keys():
		out.append(StringName(str(pid_v)))
	return out


func _on_interaction_performed(_target_id: StringName, kind: StringName, _world_pos: Vector3) -> void:
	if kind == SafariCruiserVehicle.KIND_DRIVE:
		drive_safari_cruiser()
	elif kind == SafariCruiserVehicle.KIND_DECK:
		board_cruiser_deck()
