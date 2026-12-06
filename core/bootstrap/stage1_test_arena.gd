class_name Stage1TestArena
extends Node3D
## Stage 1 First-Person Proving Ground (`80m × 80m`).
## Assembles all 7 acoustic surface zones, 18°/32°/52° slope test ramps,
## 1.34m crouch overhang tunnel, 0.72m mantle ledge + 1.90m high wall,
## lean-clip obstacle pillar, Kenney CC0 nature props, Trail Info Board,
## `Player`, `PlayerFoleyController`, and `PlayerHud`.

var player: PlayerController
var foley_controller: PlayerFoleyController
var hud: PlayerHud
var trail_board: InteractableProp


func _ready() -> void:
	_build_arena_geometry()
	_build_scenic_props()
	_spawn_runtime_actors()

	if OS.get_cmdline_user_args().has("--smoke-boot"):
		print("[Stage1TestArena] First-person arena booted cleanly under Godot %s." % Engine.get_version_info().get("string", "unknown"))
		get_tree().quit(0)


func is_arena_valid() -> bool:
	return (
		get_node_or_null("WorldEnvironment") != null
		and get_node_or_null("SunLight") != null
		and player != null
		and foley_controller != null
		and hud != null
		and trail_board != null
	)


func _build_arena_geometry() -> void:
	var geom_root: Node3D = Node3D.new()
	geom_root.name = "ArenaGeometry"
	add_child(geom_root)

	# Base 80m x 80m Meadow Grass ground
	var base_ground: StaticBody3D = _make_static_box(
		"MeadowGround",
		Vector3(0.0, -0.25, 0.0),
		Vector3(80.0, 0.5, 80.0),
		Color(0.22, 0.28, 0.19, 1.0),
		AppConfig.LAYER_TERRAIN,
		SurfaceCatalog.SURFACE_GRASS
	)
	geom_root.add_child(base_ground)

	_build_surface_strips(geom_root)
	_build_slope_ramps(geom_root)
	_build_obstacles_and_interactables(geom_root)


func _build_surface_strips(parent: Node3D) -> void:
	var strips: Array[Dictionary] = [
		{"name": "StripLeaves", "x": -15.0, "surf": SurfaceCatalog.SURFACE_LEAVES, "col": Color(0.36, 0.25, 0.15)},
		{"name": "StripGravel", "x": -9.0, "surf": SurfaceCatalog.SURFACE_GRAVEL, "col": Color(0.42, 0.41, 0.39)},
		{"name": "StripRock", "x": -3.0, "surf": SurfaceCatalog.SURFACE_ROCK, "col": Color(0.33, 0.34, 0.35)},
		{"name": "StripMud", "x": 3.0, "surf": SurfaceCatalog.SURFACE_MUD, "col": Color(0.20, 0.15, 0.11)},
		{"name": "StripWood", "x": 9.0, "surf": SurfaceCatalog.SURFACE_WOOD, "col": Color(0.38, 0.27, 0.17)},
	]
	for item: Dictionary in strips:
		var pad: StaticBody3D = _make_static_box(
			str(item["name"]),
			Vector3(float(item["x"]), 0.02, -6.0),
			Vector3(4.2, 0.04, 6.0),
			item["col"] as Color,
			AppConfig.LAYER_TERRAIN,
			item["surf"] as StringName
		)
		parent.add_child(pad)

	# Shallow stream wading volume at X = +15, Z = -6
	var stream_area: Area3D = Area3D.new()
	stream_area.name = "ShallowStreamVolume"
	stream_area.collision_layer = AppConfig.LAYER_WATER
	stream_area.collision_mask = 0
	stream_area.position = Vector3(15.0, 0.18, -6.0)
	var stream_col: CollisionShape3D = CollisionShape3D.new()
	var stream_box: BoxShape3D = BoxShape3D.new()
	stream_box.size = Vector3(4.2, 0.45, 6.0)
	stream_col.shape = stream_box
	stream_area.add_child(stream_col)

	var water_mesh_inst: MeshInstance3D = MeshInstance3D.new()
	var water_plane: BoxMesh = BoxMesh.new()
	water_plane.size = Vector3(4.2, 0.05, 6.0)
	var water_mat: StandardMaterial3D = StandardMaterial3D.new()
	water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water_mat.albedo_color = Color(0.16, 0.32, 0.36, 0.72)
	water_mat.roughness = 0.12
	water_mesh_inst.mesh = water_plane
	water_mesh_inst.material_override = water_mat
	stream_area.add_child(water_mesh_inst)
	parent.add_child(stream_area)


func _build_slope_ramps(parent: Node3D) -> void:
	# Ramps rise toward -Z (positive X-axis rotation tilts top surface to face +Z/+Y)
	var ramp_specs: Array[Dictionary] = [
		{"name": "Slope18Deg", "x": -12.0, "deg": 18.0, "col": Color(0.30, 0.34, 0.25)},
		{"name": "Slope32Deg", "x": 0.0, "deg": 32.0, "col": Color(0.35, 0.33, 0.24)},
		{"name": "SteepCliff52Deg", "x": 12.0, "deg": 52.0, "col": Color(0.36, 0.28, 0.26)},
	]
	for spec: Dictionary in ramp_specs:
		var deg: float = float(spec["deg"])
		var ramp: StaticBody3D = _make_static_box(
			str(spec["name"]),
			Vector3(float(spec["x"]), 0.9, -20.0),
			Vector3(4.0, 0.5, 8.0),
			spec["col"] as Color,
			AppConfig.LAYER_TERRAIN,
			SurfaceCatalog.SURFACE_ROCK
		)
		ramp.rotation_degrees = Vector3(deg, 0.0, 0.0)
		parent.add_child(ramp)


func _build_obstacles_and_interactables(parent: Node3D) -> void:
	# Crouch tunnel overhang: bottom face at Y = 1.34m (blocks 1.78m standing, clears 1.12m crouched)
	var overhang: StaticBody3D = _make_static_box(
		"CrouchOverhang",
		Vector3(-10.0, 1.59, 8.0),
		Vector3(3.6, 0.50, 4.0),
		Color(0.28, 0.26, 0.24),
		AppConfig.LAYER_ENVIRONMENT_STATIC,
		SurfaceCatalog.SURFACE_ROCK
	)
	parent.add_child(overhang)

	# Mantleable 0.72m rock/log ledge at (0, 0.36, 8) -> top at Y = 0.72m
	var low_ledge: StaticBody3D = _make_static_box(
		"MantleLedgeLow",
		Vector3(0.0, 0.36, 8.0),
		Vector3(3.0, 0.72, 2.6),
		Color(0.32, 0.29, 0.24),
		AppConfig.LAYER_ENVIRONMENT_STATIC,
		SurfaceCatalog.SURFACE_ROCK
	)
	parent.add_child(low_ledge)

	# Non-mantleable 1.90m high wall at (6, 0.95, 8) -> top at Y = 1.90m
	var high_wall: StaticBody3D = _make_static_box(
		"MantleWallTooHigh",
		Vector3(6.0, 0.95, 8.0),
		Vector3(3.0, 1.90, 2.0),
		Color(0.25, 0.25, 0.27),
		AppConfig.LAYER_ENVIRONMENT_STATIC,
		SurfaceCatalog.SURFACE_ROCK
	)
	parent.add_child(high_wall)

	# Wall/trunk lean pillar at (12.38, 1.2, 8.0) -> 0.38m right of X=12.0
	var lean_pillar: StaticBody3D = _make_static_box(
		"LeanTestPillar",
		Vector3(12.48, 1.20, 8.0),
		Vector3(0.40, 2.40, 1.60),
		Color(0.30, 0.24, 0.19),
		AppConfig.LAYER_ENVIRONMENT_STATIC,
		SurfaceCatalog.SURFACE_WOOD
	)
	parent.add_child(lean_pillar)

	# Interactable Trail Info Board at (0, 0, -2.2)
	trail_board = InteractableProp.new()
	trail_board.name = "TrailInfoBoard"
	trail_board.interact_id = &"trail_board_hub"
	trail_board.interact_kind = &"info_board"
	trail_board.prompt_label = "Read reserve trail board"
	trail_board.position = Vector3(0.0, 1.0, -2.2)
	var board_col: CollisionShape3D = CollisionShape3D.new()
	var board_box: BoxShape3D = BoxShape3D.new()
	board_box.size = Vector3(0.9, 1.6, 0.25)
	board_col.shape = board_box
	trail_board.add_child(board_col)
	var board_mesh: MeshInstance3D = MeshInstance3D.new()
	var bmesh: BoxMesh = BoxMesh.new()
	bmesh.size = Vector3(0.85, 0.65, 0.08)
	board_mesh.mesh = bmesh
	board_mesh.position = Vector3(0.0, 0.35, 0.0)
	parent.add_child(trail_board)
	trail_board.add_child(board_mesh)


func _build_scenic_props() -> void:
	var props_root: Node3D = Node3D.new()
	props_root.name = "ScenicBlockoutProps"
	add_child(props_root)

	var placements: Array[Dictionary] = [
		{"path": "res://world/blockout_meshes/sign.glb", "pos": Vector3(0.85, 0.0, -2.2), "scale": 1.6},
		{"path": "res://world/blockout_meshes/tree_cone.glb", "pos": Vector3(-18.0, 0.0, -12.0), "scale": 3.2},
		{"path": "res://world/blockout_meshes/tree_default.glb", "pos": Vector3(18.0, 0.0, -11.0), "scale": 3.0},
		{"path": "res://world/blockout_meshes/rock_largeA.glb", "pos": Vector3(-6.0, 0.0, 12.0), "scale": 2.2},
		{"path": "res://world/blockout_meshes/log_large.glb", "pos": Vector3(-15.0, 0.05, -4.0), "scale": 2.0},
		{"path": "res://world/blockout_meshes/bridge_wood.glb", "pos": Vector3(9.0, 0.04, -9.8), "scale": 2.0},
	]
	for entry: Dictionary in placements:
		var packed: PackedScene = load(str(entry["path"])) as PackedScene
		if packed != null:
			var inst: Node3D = packed.instantiate() as Node3D
			if inst != null:
				inst.position = entry["pos"] as Vector3
				var s: float = float(entry["scale"])
				inst.scale = Vector3(s, s, s)
				props_root.add_child(inst)


func _spawn_runtime_actors() -> void:
	foley_controller = PlayerFoleyController.new()
	foley_controller.name = "PlayerFoleyController"
	add_child(foley_controller)

	var hud_layer: CanvasLayer = CanvasLayer.new()
	hud_layer.name = "HudLayer"
	add_child(hud_layer)
	var hud_packed: PackedScene = load("res://ui/hud/player_hud.tscn") as PackedScene
	if hud_packed != null:
		hud = hud_packed.instantiate() as PlayerHud
		hud_layer.add_child(hud)

	var player_packed: PackedScene = load("res://player/player.tscn") as PackedScene
	if player_packed != null:
		player = player_packed.instantiate() as PlayerController
		player.position = Vector3(0.0, 0.05, 0.0)
		add_child(player)


func _make_static_box(
	node_name: String,
	pos: Vector3,
	box_size: Vector3,
	albedo: Color,
	layer_mask: int,
	surface_id: StringName
) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.collision_layer = layer_mask
	body.collision_mask = 0
	body.set_meta(&"surface_id", surface_id)

	var col: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = box_size
	col.shape = shape
	body.add_child(col)

	var mesh_inst: MeshInstance3D = MeshInstance3D.new()
	var bmesh: BoxMesh = BoxMesh.new()
	bmesh.size = box_size
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.roughness = 0.90
	bmesh.material = mat
	mesh_inst.mesh = bmesh
	body.add_child(mesh_inst)
	return body
