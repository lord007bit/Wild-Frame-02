class_name SpottingScopeProp
extends InteractableProp
## Fixed tower/overlook spotting telescope (`res://world/props/`, PLAN.md §6, §13 Stage 7).
## `[E] Scan` performs a long-range stationary sweep: emits `Signals.spotting_scope_used`
## so `WildlifeSpawnManager` identifies the nearest individual of each species in range
## (logged to the Field Guide exactly like a binocular sighting).

const SCAN_RADIUS_M: float = 320.0
const SCOPE_EYE_HEIGHT_M: float = 1.36

var scans_performed: int = 0


func on_player_interact(actor: Node3D) -> void:
	super.on_player_interact(actor)
	scans_performed += 1
	var eye: Vector3 = global_position + Vector3(0.0, SCOPE_EYE_HEIGHT_M, 0.0)
	Signals.spotting_scope_used.emit(interact_id, eye, SCAN_RADIUS_M)
	Signals.hud_toast_requested.emit("Scanning the reserve through the spotting telescope…")
