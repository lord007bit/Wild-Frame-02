class_name Stage3WildlifeMain
extends Node3D
## Stage 3 playable reserve bootstrapper (`core/bootstrap/`, PLAN.md §13 Stage 3).
## Assembles `ReserveWorld` (4x4 km Terrain3D reserve), `WildlifeSpawnManager`
## (4 flagship species with LimboAI BT + LimboHSM + multi-modal perception + boids),
## `PlayerController`, `PlayerFoleyController`, `PlayerHud`, and `GpsMapPanel`.

var reserve_world: ReserveWorld
var wildlife_manager: WildlifeSpawnManager
var player: PlayerController
var foley: PlayerFoleyController
var hud_layer: CanvasLayer
var hud: PlayerHud
var gps_map: GpsMapPanel
var perf_monitor: PerfMonitor


func _ready() -> void:
	perf_monitor = PerfMonitor.new()
	perf_monitor.name = "PerfMonitor"
	add_child(perf_monitor)

	var world_scene: PackedScene = load("res://world/reserve_world.tscn") as PackedScene
	reserve_world = world_scene.instantiate() as ReserveWorld
	add_child(reserve_world)

	wildlife_manager = WildlifeSpawnManager.new()
	wildlife_manager.name = "WildlifeSpawnManager"
	add_child(wildlife_manager)

	var spawn_xz := Vector2(0.0, 14.0)
	var spawn_y: float = reserve_world.sample_ground_height(spawn_xz.x, spawn_xz.y) + 0.12

	var player_scene: PackedScene = load("res://player/player.tscn") as PackedScene
	player = player_scene.instantiate() as PlayerController
	player.position = Vector3(spawn_xz.x, spawn_y, spawn_xz.y)
	add_child(player)

	if reserve_world.terrain != null:
		reserve_world.terrain.set("clipmap_target", player)
		reserve_world.terrain.set("collision_target", player)

	foley = PlayerFoleyController.new()
	foley.name = "PlayerFoleyController"
	add_child(foley)

	hud_layer = CanvasLayer.new()
	hud_layer.name = "HudLayer"
	add_child(hud_layer)

	var hud_scene: PackedScene = load("res://ui/hud/player_hud.tscn") as PackedScene
	hud = hud_scene.instantiate() as PlayerHud
	hud_layer.add_child(hud)

	var map_scene: PackedScene = load("res://ui/map/gps_map_panel.tscn") as PackedScene
	gps_map = map_scene.instantiate() as GpsMapPanel
	hud_layer.add_child(gps_map)

	var yaw_deg: float = fposmod(-rad_to_deg(player.camera_rig.yaw_rad), 360.0) if player.camera_rig != null else 0.0
	Signals.player_heading_changed.emit(yaw_deg, player.global_position)

	if OS.get_cmdline_user_args().has("--smoke-boot"):
		print("[Stage3WildlifeMain] 4x4 km reserve + wildlife AI booted cleanly under Godot %s." % Engine.get_version_info().get("string", "unknown"))
		if foley != null and foley.has_method(&"_stop_and_release_voices"):
			foley.call(&"_stop_and_release_voices")
		wildlife_manager.clear_all_creatures()
		get_tree().quit(0)
