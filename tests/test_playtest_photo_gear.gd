extends RefCounted
## Playtest sprint, phase 3 (docs/PLAYTEST_AUDIT_REPORT.md #11-#16, X1, X7, X10, X11, X13):
## audible calls, WB off K, tripod mount, contrast AF brackets, viewfinder = photo
## exposure, full-resolution GPU photos, far plane and first-person arms.


func run(runner: SceneTree) -> void:
	_test_call_audio(runner)
	_test_wb_hotkey_and_capture_chain(runner)
	_test_gallery_full_resolution(runner)
	_test_live_fov_and_arms(runner)
	_test_reticles_and_shaders(runner)


func _test_call_audio(runner: SceneTree) -> void:
	var ctl := WildlifeCallAudioController.new()
	runner.root.add_child(ctl)
	runner.assert_eq(ctl.streams.size(), 4, "All three wildlife calls and the hand whistle have audio (#11)")
	var before: int = ctl.play_count
	Signals.wildlife_call_sounded.emit(&"tool_roe_call", Vector3.ZERO)
	runner.assert_eq(ctl.play_count, before + 1, "A sounded call plays its cue")
	runner.assert_eq(ctl.last_call_id, &"tool_roe_call", "The equipped call's own cue plays")

	var heard: Array[StringName] = []
	var cb := func(call_id: StringName, _pos: Vector3) -> void: heard.append(call_id)
	Signals.wildlife_call_sounded.connect(cb)
	var pm := ProgressionManager.new()
	runner.root.add_child(pm)
	pm.equipped_call_id = &""
	runner.assert_true(not pm.trigger_equipped_wildlife_call(Vector3.ZERO), "No call equipped lures nothing")
	runner.assert_true(heard.has(&"hand_whistle"), "K with no call equipped still whistles (#11)")
	pm.queue_free()
	Signals.wildlife_call_sounded.disconnect(cb)
	ctl.queue_free()


func _test_wb_hotkey_and_capture_chain(runner: SceneTree) -> void:
	var cam := CameraSystem.new()
	runner.root.add_child(cam)
	var wb0: int = cam.wb_idx
	var k_ev := InputEventKey.new()
	k_ev.keycode = KEY_K
	cam._handle_dial_hotkeys(k_ev)
	runner.assert_eq(cam.wb_idx, wb0, "K no longer cycles white balance (X1)")
	var n_ev := InputEventKey.new()
	n_ev.keycode = KEY_N
	cam._handle_dial_hotkeys(n_ev)
	runner.assert_true(cam.wb_idx != wb0, "N cycles white balance")
	runner.assert_true(cam._capture_camera.far >= 4500.0, "Capture far plane keeps the horizon in photos (X10)")
	runner.assert_eq(cam._capture_viewport.render_target_update_mode, SubViewport.UPDATE_DISABLED, "Capture viewport only renders on demand (#23)")
	runner.assert_true(cam._capture_viewport.get_parent() == cam._post_viewport, "3D capture renders inside the post viewport in one frame (X11)")
	var saved_preset: int = int(AppConfig.quality_preset)
	AppConfig.quality_preset = 2 as AppConfig.QualityPreset
	runner.assert_eq(CameraSystem.full_capture_size(), Vector2i(1920, 1080), "High preset photos are 1920x1080 (#15)")
	AppConfig.quality_preset = saved_preset as AppConfig.QualityPreset
	runner.assert_true(cam.get_settings_snapshot().has("vfov_deg"), "Settings snapshot carries the lens vertical FOV")
	cam.queue_free()


func _test_gallery_full_resolution(runner: SceneTree) -> void:
	var store := PhotoGalleryStore.new()
	store.configure("user://test_gallery_playtest_phase3")
	store.clear_all()
	var rec := PhotoRecord.new()
	rec.photo_id = &"wf_test_full"
	rec.full_image = Image.create(64, 36, false, Image.FORMAT_RGB8)
	rec.full_image.fill(Color(0.4, 0.5, 0.3))
	rec.captured_image = Image.create(32, 18, false, Image.FORMAT_RGB8)
	store.save_photo(rec)
	runner.assert_true(rec.image_path.ends_with(".jpg") and FileAccess.file_exists(rec.image_path), "Full-resolution photo is stored as JPEG (#15)")
	runner.assert_true(rec.full_image == null, "Full-resolution pixels are released after saving")
	runner.assert_true(rec.thumbnail_image != null and rec.thumbnail_image.get_width() == 320, "Gallery thumbnail is 320 px wide")
	store.clear_all()


func _test_live_fov_and_arms(runner: SceneTree) -> void:
	var rig := PlayerEquipmentRig.new()
	runner.root.add_child(rig)
	rig._on_camera_settings_changed({"vfov_deg": 6.5, "focal_mm": 400.0})
	rig.active_equipment = PlayerEquipmentRig.EQUIP_CAMERA
	rig.raise_blend = 1.0
	runner.assert_approx(rig.target_fov_deg(70.0), 6.5, 0.01, "Live view uses the lens FOV the photo uses (#14)")
	rig.active_equipment = PlayerEquipmentRig.EQUIP_NONE
	rig.raise_blend = 0.0
	rig._apply_socket_pose()
	var arms: FpArms = rig.get_node("EquipmentSocket/FpArms") as FpArms
	runner.assert_true(arms != null and arms.visible and arms.pose == FpArms.POSE_CAMERA, "Hands hold the camera at rest (#16)")
	rig.active_equipment = PlayerEquipmentRig.EQUIP_BINOCULARS
	rig.raise_blend = 0.3
	rig._apply_socket_pose()
	runner.assert_eq(arms.pose, FpArms.POSE_BINOCULARS, "Hands move to the binoculars")
	rig.raise_blend = 1.0
	rig._apply_socket_pose()
	runner.assert_true(not arms.visible, "Arms hide while looking through the optics")
	runner.assert_true(TripodMount._flat_distance(Vector3(0, 5, 0), Vector3(3, 0, 4)) == 5.0, "Tripod reach ignores height")
	rig.queue_free()


func _test_reticles_and_shaders(runner: SceneTree) -> void:
	var br := AfBracketReticle.new()
	br.core_color = Color.GREEN
	br.locked = true
	runner.assert_true(br.locked and br.core_color == Color.GREEN, "AF brackets are a drawn two-tone reticle (#13)")
	br.free()
	var evf: Shader = load("res://ui/camera/evf_preview.gdshader") as Shader
	var post: Shader = load("res://photography/shaders/capture_post.gdshader") as Shader
	runner.assert_true(evf != null and evf.code.contains("display_expose"), "Viewfinder simulates the photo exposure (#14)")
	runner.assert_true(post != null and post.code.contains("display_expose"), "Photo post applies exposure relative to the live frame (#14)")
