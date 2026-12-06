class_name Stage4PhotographyMain
extends Node3D
## Stage 4 playable reserve + optical photography bootstrapper (`core/bootstrap/`,
## PLAN.md §5, §13 Stage 4, §21, §23). Assembles `ReserveWorld`, `WildlifeSpawnManager`,
## `PlayerController`, `CameraSystem`, `PlayerFoleyController`, `PlayerHud`,
## `CameraViewfinderHud`, `GpsMapPanel`, and `PhotoGalleryPanel`.

var reserve_world: ReserveWorld
var wildlife_manager: WildlifeSpawnManager
var player: PlayerController
var camera_system: CameraSystem
var foley: PlayerFoleyController
var hud_layer: CanvasLayer
var hud: PlayerHud
var viewfinder_hud: CameraViewfinderHud
var gps_map: GpsMapPanel
var gallery_panel: PhotoGalleryPanel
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

	camera_system = CameraSystem.new()
	camera_system.name = "CameraSystem"
	camera_system.source_camera = player.camera_rig.camera
	add_child(camera_system)

	foley = PlayerFoleyController.new()
	foley.name = "PlayerFoleyController"
	add_child(foley)

	hud_layer = CanvasLayer.new()
	hud_layer.name = "HudLayer"
	add_child(hud_layer)

	var hud_scene: PackedScene = load("res://ui/hud/player_hud.tscn") as PackedScene
	hud = hud_scene.instantiate() as PlayerHud
	hud.suppress_camera_stub_overlay = true
	hud_layer.add_child(hud)

	var vf_scene: PackedScene = load("res://ui/camera/camera_viewfinder_hud.tscn") as PackedScene
	viewfinder_hud = vf_scene.instantiate() as CameraViewfinderHud
	hud_layer.add_child(viewfinder_hud)

	var map_scene: PackedScene = load("res://ui/map/gps_map_panel.tscn") as PackedScene
	gps_map = map_scene.instantiate() as GpsMapPanel
	hud_layer.add_child(gps_map)

	var gal_scene: PackedScene = load("res://ui/gallery/photo_gallery_panel.tscn") as PackedScene
	gallery_panel = gal_scene.instantiate() as PhotoGalleryPanel
	gallery_panel.favorite_toggle_callback = Callable(camera_system.gallery_store, "toggle_favorite")
	gallery_panel.delete_photo_callback = Callable(camera_system.gallery_store, "delete_photo")
	gallery_panel.load_initial_records(camera_system.gallery_store.records)
	hud_layer.add_child(gallery_panel)

	var yaw_deg: float = fposmod(-rad_to_deg(player.camera_rig.yaw_rad), 360.0) if player.camera_rig != null else 0.0
	Signals.player_heading_changed.emit(yaw_deg, player.global_position)

	if OS.get_cmdline_user_args().has("--smoke-boot"):
		print("[Stage4PhotographyMain] 4x4 km reserve + wildlife AI + photography optics booted cleanly under Godot %s." % Engine.get_version_info().get("string", "unknown"))
		shutdown_cleanly()
		get_tree().quit(0)


func shutdown_cleanly() -> void:
	if foley != null and foley.has_method(&"_stop_and_release_voices"):
		foley.call(&"_stop_and_release_voices")
	if wildlife_manager != null:
		wildlife_manager.clear_all_creatures()
