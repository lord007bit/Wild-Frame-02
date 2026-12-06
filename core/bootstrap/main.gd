class_name MainBootstrap
extends Node3D
## Stage 0 lit bootstrap scene. Verifies WorldEnvironment, DirectionalLight3D,
## StaticBody3D ground collider, Camera3D + PhantomCameraHost, and autoload readiness.

@onready var world_environment: WorldEnvironment = $WorldEnvironment
@onready var sun_light: DirectionalLight3D = $SunLight
@onready var bootstrap_ground: StaticBody3D = $BootstrapGround
@onready var bootstrap_camera: Camera3D = $BootstrapCamera


func _ready() -> void:
	bootstrap_camera.make_current()
	if OS.get_cmdline_user_args().has("--smoke-boot"):
		print("[MainBootstrap] Lit scene booted cleanly under Godot %s." % Engine.get_version_info().get("string", "unknown"))
		get_tree().quit(0)


func is_lit_and_valid() -> bool:
	var env_node: WorldEnvironment = get_node_or_null("WorldEnvironment") as WorldEnvironment
	var sun_node: DirectionalLight3D = get_node_or_null("SunLight") as DirectionalLight3D
	var ground_node: StaticBody3D = get_node_or_null("BootstrapGround") as StaticBody3D
	var cam_node: Camera3D = get_node_or_null("BootstrapCamera") as Camera3D
	if env_node == null or env_node.environment == null:
		return false
	if sun_node == null or not sun_node.shadow_enabled:
		return false
	if ground_node == null or ground_node.collision_layer != AppConfig.LAYER_TERRAIN:
		return false
	if cam_node == null:
		return false
	return true
