class_name StructureColliders
extends RefCounted
## Walkable collision, doors, seats and lights for the hand-authored landmark GLBs,
## measured from the shipped meshes (model-local metres; see
## docs/PLAYTEST_AUDIT_REPORT.md #2, #7, #8, X4). Each builder attaches under the node
## whose local space equals the GLB's (the POI root for unscaled models, or the visual
## instance itself for the offset boardwalk spur), so yaw/offsets are inherited.

const WOOD: StringName = &"wood"
const ROCK: StringName = &"rock"
const RAIL_H: float = 1.05


# --- Observation tower ------------------------------------------------------------

static func build_observation_tower(parent: Node3D) -> void:
	# Four corner posts as slim columns above the footings, so the SE footing does not
	# pinch the foot of the lower flight (x 1.9..2.6).
	for p: Vector2 in [Vector2(1.625, -1.975), Vector2(-2.825, -1.975), Vector2(-2.825, 2.475), Vector2(1.625, 2.475)]:
		StructureColliderKit.add_box(parent, "TowerPost", Vector3(p.x, 3.64, p.y), Vector3(0.4, 6.37, 0.4), WOOD)
	# Lower flight: ground at the south foot up to the landing (38.5 deg).
	StructureColliderKit.add_ramp(parent, "TowerStairsLower", Vector3(2.23, -0.2, 2.86), Vector3(2.23, 3.58, -1.87), 0.78, WOOD)
	StructureColliderKit.add_box_minmax(parent, "TowerLanding", Vector3(1.85, 3.36, -3.10), Vector3(3.46, 3.61, -1.85), WOOD)
	# Upper flight: landing back up to the deck-level top landing (40 deg).
	StructureColliderKit.add_ramp(parent, "TowerStairsUpper", Vector3(3.08, 3.61, -2.30), Vector3(3.08, 7.22, 2.0), 0.76, WOOD)
	StructureColliderKit.add_box_minmax(parent, "TowerTopLanding", Vector3(1.73, 6.98, 1.95), Vector3(3.45, 7.22, 2.61), WOOD)
	StructureColliderKit.add_box_minmax(parent, "TowerDeck", Vector3(-3.04, 6.84, -2.20), Vector3(1.84, 7.22, 2.70), WOOD)
	StructureColliderKit.add_box_minmax(parent, "TowerLookoutCabin", Vector3(-2.08, 7.22, -1.23), Vector3(0.89, 9.09, 1.76), WOOD)
	# Deck railing with the stair gap at x = 1.82, z 2.0..2.67.
	StructureColliderKit.add_rail(parent, "DeckRailW", Vector3(-3.02, 7.22, -2.17), Vector3(-3.02, 7.22, 2.67), RAIL_H)
	StructureColliderKit.add_rail(parent, "DeckRailN", Vector3(-3.02, 7.22, -2.17), Vector3(1.82, 7.22, -2.17), RAIL_H)
	StructureColliderKit.add_rail(parent, "DeckRailS", Vector3(-3.02, 7.22, 2.67), Vector3(1.73, 7.22, 2.67), RAIL_H)
	StructureColliderKit.add_rail(parent, "DeckRailE", Vector3(1.82, 7.22, -2.17), Vector3(1.82, 7.22, 1.98), RAIL_H)
	StructureColliderKit.add_rail(parent, "TopLandingRailS", Vector3(1.73, 7.22, 2.64), Vector3(3.45, 7.22, 2.64), RAIL_H)
	StructureColliderKit.add_rail(parent, "TopLandingRailE", Vector3(3.45, 7.22, 1.95), Vector3(3.45, 7.22, 2.64), RAIL_H)
	# Stair handrails: outer sides of both flights plus one shared mid rail (x 2.66).
	# Each corridor is ~0.78 m between rail faces: the GLB's 0.69 m handrail spacing
	# would jam the 0.68 m player capsule, so the guards sit a few cm outside the mesh.
	StructureColliderKit.add_rail(parent, "LowerRailW", Vector3(1.80, 0.0, 2.6), Vector3(1.80, 3.56, -1.87), RAIL_H)
	StructureColliderKit.add_rail(parent, "LowerRailMid", Vector3(2.66, 0.0, 2.6), Vector3(2.66, 3.56, -1.87), RAIL_H)
	StructureColliderKit.add_rail(parent, "UpperRailMid", Vector3(2.66, 3.61, -1.87), Vector3(2.66, 7.22, 1.95), RAIL_H)
	StructureColliderKit.add_rail(parent, "UpperRailE", Vector3(3.50, 3.61, -2.30), Vector3(3.50, 7.22, 2.0), RAIL_H)
	StructureColliderKit.add_rail(parent, "LandingRailE", Vector3(3.46, 3.61, -3.10), Vector3(3.46, 3.61, -1.87), RAIL_H)
	StructureColliderKit.add_rail(parent, "LandingRailN", Vector3(1.85, 3.61, -3.10), Vector3(3.46, 3.61, -3.10), RAIL_H)
	StructureColliderKit.add_rail(parent, "LandingRailW", Vector3(1.86, 3.61, -3.10), Vector3(1.86, 3.61, -1.87), RAIL_H)


# --- Central Ranger Camp cabin ------------------------------------------------------

static func build_camp_cabin(parent: Node3D, visual: Node3D) -> void:
	# Interior floor (foundation top) and the porch deck.
	StructureColliderKit.add_box_minmax(parent, "CabinFloor", Vector3(-4.58, -0.4, -4.47), Vector3(4.34, 0.50, 1.00), WOOD)
	StructureColliderKit.add_box_minmax(parent, "CabinPorchDeck", Vector3(-4.51, -0.4, 1.00), Vector3(4.27, 0.55, 3.53), WOOD)
	# Log walls 0.5..3.6 m: back, sides, and the front wall split around the doorway.
	StructureColliderKit.add_box_minmax(parent, "WallBack", Vector3(-4.47, 0.5, -4.46), Vector3(4.23, 3.6, -4.08), WOOD)
	StructureColliderKit.add_box_minmax(parent, "WallWest", Vector3(-4.47, 0.5, -4.46), Vector3(-4.10, 3.6, 1.30), WOOD)
	StructureColliderKit.add_box_minmax(parent, "WallEast", Vector3(3.86, 0.5, -4.46), Vector3(4.23, 3.6, 1.30), WOOD)
	StructureColliderKit.add_box_minmax(parent, "WallFrontWest", Vector3(-4.47, 0.5, 0.90), Vector3(1.00, 3.6, 1.30), WOOD)
	StructureColliderKit.add_box_minmax(parent, "WallFrontEast", Vector3(2.20, 0.5, 0.90), Vector3(4.23, 3.6, 1.30), WOOD)
	StructureColliderKit.add_box_minmax(parent, "DoorLintel", Vector3(1.00, 2.50, 0.90), Vector3(2.20, 3.6, 1.30), WOOD)
	StructureColliderKit.add_box_minmax(parent, "Chimney", Vector3(-5.22, 0.0, -0.37), Vector3(-3.92, 6.59, 0.75), ROCK)
	StructureColliderKit.add_box_minmax(parent, "Ceiling", Vector3(-4.47, 3.6, -4.46), Vector3(4.23, 3.9, 1.30), WOOD)
	# Porch railing (front, with the stair gap x 0.93..2.29) and the east end.
	StructureColliderKit.add_rail(parent, "PorchRailFrontW", Vector3(-4.49, 0.55, 3.46), Vector3(0.93, 0.55, 3.46), 1.1)
	StructureColliderKit.add_rail(parent, "PorchRailFrontE", Vector3(2.29, 0.55, 3.46), Vector3(4.25, 0.55, 3.46), 1.1)
	StructureColliderKit.add_rail(parent, "PorchRailEast", Vector3(4.20, 0.55, 1.04), Vector3(4.20, 0.55, 3.51), 1.1)
	# Porch steps: 4 x 0.14 m treads -> one gentle ramp.
	StructureColliderKit.add_ramp(parent, "PorchSteps", Vector3(1.61, -0.12, 4.95), Vector3(1.61, 0.55, 3.52), 1.36, WOOD)
	StructureColliderKit.add_box_minmax(parent, "PorchCrates", Vector3(3.31, 0.55, 1.85), Vector3(4.12, 1.37, 3.03), WOOD)
	StructureColliderKit.add_box_minmax(parent, "PorchTable", Vector3(-3.24, 0.55, 1.79), Vector3(-2.64, 1.12, 2.39), WOOD)
	_add_cabin_door(parent, visual)
	_add_porch_chairs(parent)
	_add_cabin_interior_light(parent)


static func _add_cabin_door(parent: Node3D, visual: Node3D) -> void:
	var door := DoorProp.new()
	door.name = "CabinDoor"
	door.door_id = &"ranger_camp_cabin_door"
	door.interact_id = &"ranger_camp_cabin_door"
	door.leaf_size = Vector3(1.15, 1.85, 0.08)
	door.leaf_bottom_y = 0.62
	# Hinge on the strap-hinge side (x 1.03), leaf toward +X, swings inward (-Z).
	door.position = Vector3(1.03, 0.0, 1.11)
	door.open_angle_deg = 100.0
	parent.add_child(door)
	var src: MeshInstance3D = null
	if visual != null:
		src = visual.find_child("Door", true, false) as MeshInstance3D
	door.adopt_leaf_surfaces(src, PackedStringArray(["Trim_Timber"]))


static func _add_porch_chairs(parent: Node3D) -> void:
	# Porch chairs (backrest on +Z); seated eye ~0.75 m above the 0.72 m seat.
	var chairs: Array = [
		["PorchChairA", Vector3(-3.46, 0.0, 2.44), Vector3(-0.75, 0.6, -0.1)],
		["PorchChairB", Vector3(-2.42, 0.0, 2.44), Vector3(0.72, 0.6, -0.1)],
	]
	for spec: Array in chairs:
		var seat := SeatProp.new()
		seat.name = str(spec[0])
		seat.interact_id = StringName(str(spec[0]).to_snake_case())
		seat.prompt_label = "Sit on porch chair"
		seat.seat_kind = &"chair"
		seat.position = spec[1] as Vector3
		# Authored facing the wall (-Z); the head turns far enough to watch the camp.
		seat.eye_local = Vector3(0.0, 1.47, 0.1)
		seat.exit_local = spec[2] as Vector3
		seat.yaw_limit_deg = 160.0
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.58, 0.98, 0.58)
		cs.shape = box
		cs.position = Vector3(0.0, 1.04, 0.0)
		seat.add_child(cs)
		parent.add_child(seat)


static func _add_cabin_interior_light(parent: Node3D) -> void:
	var lamp := OmniLight3D.new()
	lamp.name = "CabinInteriorLamp"
	lamp.position = Vector3(-0.2, 2.9, -1.6)
	lamp.light_color = Color(1.0, 0.82, 0.6)
	lamp.light_energy = 1.1
	lamp.omni_range = 6.5
	lamp.omni_attenuation = 1.4
	lamp.shadow_enabled = false
	lamp.light_bake_mode = Light3D.BAKE_DISABLED
	parent.add_child(lamp)
	var fill := OmniLight3D.new()
	fill.name = "CabinInteriorFill"
	fill.position = Vector3(2.4, 2.2, -3.2)
	fill.light_color = Color(0.92, 0.88, 0.8)
	fill.light_energy = 0.45
	fill.omni_range = 5.0
	fill.shadow_enabled = false
	parent.add_child(fill)


# --- Boardwalk (marsh POI and the lakeshore spur) ---------------------------------

static func build_boardwalk(parent: Node3D) -> void:
	StructureColliderKit.add_box_minmax(parent, "BoardwalkDeck", Vector3(-2.47, 1.0, -10.52), Vector3(2.47, 1.37, 11.68), WOOD)
	# Entry stairs at the -Z end (x -2.54..0.22), extended a little below grade.
	StructureColliderKit.add_ramp(parent, "BoardwalkStairs", Vector3(-1.16, -0.4, -13.23), Vector3(-1.16, 1.37, -10.47), 2.7, WOOD)
	StructureColliderKit.add_rail(parent, "BoardwalkRailW", Vector3(-2.56, 1.37, -10.5), Vector3(-2.56, 1.37, 11.72), RAIL_H)
	StructureColliderKit.add_rail(parent, "BoardwalkRailE", Vector3(2.56, 1.37, -10.5), Vector3(2.56, 1.37, 11.72), RAIL_H)
	StructureColliderKit.add_rail(parent, "BoardwalkRailEntry", Vector3(0.24, 1.37, -10.5), Vector3(2.56, 1.37, -10.5), RAIL_H)


static func build_boardwalk_end_rail(parent: Node3D) -> void:
	StructureColliderKit.add_rail(parent, "BoardwalkRailEnd", Vector3(-2.56, 1.37, 11.72), Vector3(2.56, 1.37, 11.72), RAIL_H)


# --- Mirror Lake photography blind -------------------------------------------------

## Viewing-slot band (y 2.70..2.90 model) — walls are split around it so photos and
## sight lines pass through the real openings.
const SLOT_Y0: float = 2.68
const SLOT_Y1: float = 2.92


## The approach boardwalk (`SPUR_*`) runs inland from the stair gap at deck height and
## covers the blind's own stair flight, so no separate stair collider is needed.
const SPUR_POSITION: Vector3 = Vector3(1.12, 0.08, 12.48)
const SPUR_YAW_RAD: float = PI


static func build_lakeshore_blind(parent: Node3D, visual: Node3D) -> void:
	StructureColliderKit.add_box_minmax(parent, "BlindDeck", Vector3(-1.75, 1.05, -2.31), Vector3(1.75, 1.45, 0.80), WOOD)
	StructureColliderKit.add_box_minmax(parent, "BlindRoof", Vector3(-1.45, 3.5, -2.36), Vector3(1.45, 3.75, 0.45), WOOD)
	# Back (-Z) and front (+Z) walls with two slots each; the front also has the door.
	_slotted_wall_x(parent, "BlindWallBack", -2.12, -2.00, [Vector2(-1.12, -0.58), Vector2(0.48, 1.02)], Vector2.ZERO)
	_slotted_wall_x(parent, "BlindWallFront", 0.11, 0.23, [Vector2(-1.12, -0.58), Vector2(0.48, 1.02)], Vector2(-0.39, 0.39))
	_slotted_wall_z(parent, "BlindWallWest", -1.22, -1.10, [Vector2(-1.92, -1.18), Vector2(-0.82, -0.08)])
	_slotted_wall_z(parent, "BlindWallEast", 1.10, 1.22, [Vector2(-1.92, -1.18), Vector2(-0.82, -0.08)])
	# Deck railing outside the walls (stairs come up on the +Z side, x 0.61..1.63).
	StructureColliderKit.add_rail(parent, "BlindRailW", Vector3(-1.75, 1.45, -2.33), Vector3(-1.75, 1.45, 0.82), 1.0)
	StructureColliderKit.add_rail(parent, "BlindRailE", Vector3(1.75, 1.45, -2.33), Vector3(1.75, 1.45, 0.82), 1.0)
	StructureColliderKit.add_rail(parent, "BlindRailN", Vector3(-1.75, 1.45, -2.33), Vector3(1.75, 1.45, -2.33), 1.0)
	StructureColliderKit.add_rail(parent, "BlindRailS", Vector3(-1.75, 1.45, 0.82), Vector3(0.60, 1.45, 0.82), 1.0)
	_add_blind_door(parent, visual)
	_add_blind_viewing_ports(parent)


static func _slotted_wall_x(parent: Node3D, base: String, z0: float, z1: float, slots: Array, door: Vector2) -> void:
	var x0: float = -1.22
	var x1: float = 1.22
	if door == Vector2.ZERO:
		StructureColliderKit.add_box_minmax(parent, base + "Low", Vector3(x0, 1.45, z0), Vector3(x1, SLOT_Y0, z1), WOOD)
		StructureColliderKit.add_box_minmax(parent, base + "High", Vector3(x0, SLOT_Y1, z0), Vector3(x1, 3.5, z1), WOOD)
	else:
		StructureColliderKit.add_box_minmax(parent, base + "LowL", Vector3(x0, 1.45, z0), Vector3(door.x, SLOT_Y0, z1), WOOD)
		StructureColliderKit.add_box_minmax(parent, base + "LowR", Vector3(door.y, 1.45, z0), Vector3(x1, SLOT_Y0, z1), WOOD)
		StructureColliderKit.add_box_minmax(parent, base + "HighL", Vector3(x0, SLOT_Y1, z0), Vector3(door.x, 3.5, z1), WOOD)
		StructureColliderKit.add_box_minmax(parent, base + "HighR", Vector3(door.y, SLOT_Y1, z0), Vector3(x1, 3.5, z1), WOOD)
		StructureColliderKit.add_box_minmax(parent, base + "DoorHead", Vector3(door.x, 3.28, z0), Vector3(door.y, 3.5, z1), WOOD)
	# Posts between the slots inside the band (and around the door if any).
	var edges: Array[float] = [x0]
	for s: Vector2 in slots:
		edges.append(s.x)
		edges.append(s.y)
	edges.append(x1)
	for i: int in range(0, edges.size(), 2):
		var a: float = edges[i]
		var b: float = edges[i + 1]
		if door != Vector2.ZERO and a < door.y and b > door.x:
			if a < door.x:
				StructureColliderKit.add_box_minmax(parent, base + "Post", Vector3(a, SLOT_Y0, z0), Vector3(door.x, SLOT_Y1, z1), WOOD)
			if b > door.y:
				StructureColliderKit.add_box_minmax(parent, base + "Post", Vector3(door.y, SLOT_Y0, z0), Vector3(b, SLOT_Y1, z1), WOOD)
			continue
		if b - a > 0.01:
			StructureColliderKit.add_box_minmax(parent, base + "Post", Vector3(a, SLOT_Y0, z0), Vector3(b, SLOT_Y1, z1), WOOD)


static func _slotted_wall_z(parent: Node3D, base: String, x0: float, x1: float, slots: Array) -> void:
	var z0: float = -2.12
	var z1: float = 0.23
	StructureColliderKit.add_box_minmax(parent, base + "Low", Vector3(x0, 1.45, z0), Vector3(x1, SLOT_Y0, z1), WOOD)
	StructureColliderKit.add_box_minmax(parent, base + "High", Vector3(x0, SLOT_Y1, z0), Vector3(x1, 3.5, z1), WOOD)
	var edges: Array[float] = [z0]
	for s: Vector2 in slots:
		edges.append(s.x)
		edges.append(s.y)
	edges.append(z1)
	for i: int in range(0, edges.size(), 2):
		if edges[i + 1] - edges[i] > 0.01:
			StructureColliderKit.add_box_minmax(parent, base + "Post", Vector3(x0, SLOT_Y0, edges[i]), Vector3(x1, SLOT_Y1, edges[i + 1]), WOOD)


static func _add_blind_door(parent: Node3D, visual: Node3D) -> void:
	var door := DoorProp.new()
	door.name = "BlindDoor"
	door.door_id = &"lakeshore_blind_door"
	door.interact_id = &"lakeshore_blind_door"
	door.leaf_size = Vector3(0.78, 1.83, 0.07)
	door.leaf_bottom_y = 1.45
	door.position = Vector3(-0.39, 0.0, 0.155)
	door.open_angle_deg = 100.0
	parent.add_child(door)
	if visual != null:
		var parts: Array[Node3D] = []
		for part_name: String in ["Door", "DoorGlass", "Hardware"]:
			var n: Node3D = visual.find_child(part_name, true, false) as Node3D
			if n != null:
				parts.append(n)
		door.adopt_nodes(parts)


## Interior seats at each viewing slot: eye centred in the slot, 0.3 m back from it.
static func _add_blind_viewing_ports(parent: Node3D) -> void:
	var eye_y: float = 2.80
	var ports: Array = [
		["PortBackWest", Vector3(-0.85, 0.0, -1.76), 0.0],
		["PortBackEast", Vector3(0.75, 0.0, -1.76), 0.0],
		["PortWestNorth", Vector3(-0.86, 0.0, -1.55), 90.0],
		["PortWestSouth", Vector3(-0.86, 0.0, -0.45), 90.0],
		["PortEastNorth", Vector3(0.86, 0.0, -1.55), -90.0],
		["PortEastSouth", Vector3(0.86, 0.0, -0.45), -90.0],
	]
	for spec: Array in ports:
		var seat := SeatProp.new()
		seat.name = str(spec[0])
		seat.interact_id = StringName("lakeshore_" + str(spec[0]).to_snake_case())
		seat.prompt_label = "Sit at viewing port"
		seat.seat_kind = &"hide_port"
		seat.blocks_movement = false
		seat.position = spec[1] as Vector3
		seat.rotation.y = deg_to_rad(float(spec[2]))
		seat.eye_local = Vector3(0.0, eye_y, 0.0)
		seat.exit_local = Vector3(0.0, 1.5, 0.45)
		seat.yaw_limit_deg = 38.0
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.5, 0.36, 0.2)
		cs.shape = box
		# A small target right under the slot (the sill), easy to aim at from inside.
		cs.position = Vector3(0.0, 2.5, -0.22)
		seat.add_child(cs)
		parent.add_child(seat)
