extends RefCounted
## Stage 4 — Photography System (Core) test suite (`PLAN.md` §5, §13 Stage 4, §21, §23).
## Proves optical camera math, pixel-level image differences across all 6 settings
## (`WB`, `Exposure`, `Focus`, `Aperture/DoF`, `Shutter/Motion Blur`, `ISO Grain`),
## ground-truth `0–100` scoring + specific teaching tips, burst + gallery disk
## persistence, Stage 4 SVG/GLB/Foley assets, and `Stage4PhotographyMain` integration.

const TEST_GALLERY_DIR: String = "user://test_stage4_gallery"


func run(runner: SceneTree) -> void:
	_test_camera_spec_and_optical_laws(runner)
	await _test_pixel_wb_exposure_and_focus(runner)
	await _test_pixel_dof_motion_and_iso(runner)
	await _test_ground_truth_scoring_and_tips(runner)
	await _test_burst_and_gallery_disk_roundtrip(runner)
	await _test_stage4_assets_and_full_main_integration(runner)
	_cleanup_test_gallery()
	_restore_clock_defaults()


func _test_camera_spec_and_optical_laws(runner: SceneTree) -> void:
	var zoom_spec: CameraSpec = CameraCatalog.create_camera_spec(CameraCatalog.LENS_100_400)
	var prime_spec: CameraSpec = CameraCatalog.create_camera_spec(CameraCatalog.LENS_600_F4)
	var wide_spec: CameraSpec = CameraCatalog.create_camera_spec(CameraCatalog.LENS_24_105)

	# 1. Exact pinhole FOV law: hFOV = 2*atan(36/(2*f))
	runner.assert_approx(wide_spec.horizontal_fov_deg(24.0, 500.0), 73.74, 0.25, "24 mm full-frame hFOV ≈ 73.7°")
	runner.assert_approx(wide_spec.horizontal_fov_deg(50.0, 500.0), 39.60, 0.25, "50 mm full-frame hFOV ≈ 39.6°")
	runner.assert_approx(zoom_spec.horizontal_fov_deg(400.0, 500.0), 5.15, 0.15, "400 mm full-frame hFOV ≈ 5.15°")
	runner.assert_true(prime_spec.vertical_fov_deg(600.0, 500.0) < zoom_spec.vertical_fov_deg(400.0, 500.0), "600 mm prime narrows vFOV beyond 400 mm")

	# 2. Exposure triangle monotonicity
	var g_base: float = CameraOpticsMath.compute_exposure_gain_ratio(0.001, 5.6, 400, 0.0, 12.8)
	var g_slow_shutter: float = CameraOpticsMath.compute_exposure_gain_ratio(0.002, 5.6, 400, 0.0, 12.8)
	var g_high_iso: float = CameraOpticsMath.compute_exposure_gain_ratio(0.001, 5.6, 800, 0.0, 12.8)
	var g_plus_ev: float = CameraOpticsMath.compute_exposure_gain_ratio(0.001, 5.6, 400, 1.0, 12.8)
	runner.assert_approx(g_slow_shutter / g_base, 2.0, 0.02, "Doubling shutter time doubles sensor exposure")
	runner.assert_approx(g_high_iso / g_base, 2.0, 0.02, "Doubling ISO doubles sensor gain")
	runner.assert_approx(g_plus_ev / g_base, 2.0, 0.02, "+1.0 EV compensation doubles exposure gain")

	# 3. Thin-lens Circle of Confusion & Motion/Shake blur
	var coc_exact: float = CameraOpticsMath.compute_coc_mm(400.0, 4.0, 30.0, 30.0)
	var coc_f4_bg: float = CameraOpticsMath.compute_coc_mm(400.0, 4.0, 30.0, 90.0)
	var coc_f16_bg: float = CameraOpticsMath.compute_coc_mm(400.0, 16.0, 30.0, 90.0)
	runner.assert_eq(coc_exact, 0.0, "Zero CoC at exact focal plane")
	runner.assert_true(coc_f4_bg > coc_f16_bg * 3.5, "f/4.0 produces ~4x larger background CoC than f/16")

	var mb_fast: float = CameraOpticsMath.compute_subject_motion_blur_px(400.0, 1.0 / 2000.0, 9.0, 26.0, 320)
	var mb_slow: float = CameraOpticsMath.compute_subject_motion_blur_px(400.0, 1.0 / 15.0, 9.0, 26.0, 320)
	runner.assert_true(mb_fast < 1.0 and mb_slow > 10.0, "1/2000 s freezes 9 m/s wildlife while 1/15 s smears >10 px")

	var shk_tripod: float = CameraOpticsMath.compute_handheld_shake_blur_px(600.0, 1.0 / 30.0, false, 5.0, true, false)
	var shk_raw: float = CameraOpticsMath.compute_handheld_shake_blur_px(600.0, 1.0 / 60.0, false, 5.0, false, false)
	var shk_stab: float = CameraOpticsMath.compute_handheld_shake_blur_px(600.0, 1.0 / 60.0, true, 5.0, false, true)
	runner.assert_eq(shk_tripod, 0.0, "Planted tripod eliminates handheld camera shake")
	runner.assert_true(shk_raw > shk_stab + 3.0, "Optical IS + breath-hold damps handheld 600 mm shake")


func _test_pixel_wb_exposure_and_focus(runner: SceneTree) -> void:
	var rig: Dictionary = await _create_isolated_photo_studio(runner, 28.0)
	var studio: Node3D = rig["studio"] as Node3D
	var cam_sys: CameraSystem = rig["camera"] as CameraSystem

	GameClock.set_time_hours(10.0)
	GameClock.set_weather(&"clear", 0.0)
	cam_sys.equip_lens(CameraCatalog.LENS_100_400)
	cam_sys.set_focal_length_mm(350.0)
	cam_sys.tripod_deployed = true
	cam_sys.perform_autofocus()

	# 1. White Balance pixel test: Tungsten (3200K) vs Shade (7500K)
	cam_sys.set_wb_preset(&"tungsten")
	var rec_tungsten: PhotoRecord = cam_sys.capture_photo(0)
	cam_sys.set_wb_preset(&"shade")
	var rec_shade: PhotoRecord = cam_sys.capture_photo(0)
	var rb_tungsten: float = _mean_r_over_b(rec_tungsten.captured_image)
	var rb_shade: float = _mean_r_over_b(rec_shade.captured_image)
	runner.assert_true(rb_shade > rb_tungsten * 1.35, "7500K Shade WB produces measurably warmer R/B pixel ratio than 3200K Tungsten")
	cam_sys.set_wb_preset(&"daylight")

	# 2. Exposure Triangle pixel test: Underexposed vs Balanced vs Overexposed
	cam_sys.set_aperture_f(16.0)
	cam_sys.set_shutter_speed_sec(1.0 / 4000.0)
	cam_sys.set_iso_value(100)
	cam_sys.set_ev_compensation(-1.0)
	var rec_dark: PhotoRecord = cam_sys.capture_photo(0)

	cam_sys.set_aperture_f(5.6)
	cam_sys.set_shutter_speed_sec(1.0 / 1000.0)
	cam_sys.set_iso_value(400)
	cam_sys.set_ev_compensation(0.0)
	var rec_bal: PhotoRecord = cam_sys.capture_photo(0)

	cam_sys.set_aperture_f(4.5)
	cam_sys.set_shutter_speed_sec(1.0 / 15.0)
	cam_sys.set_iso_value(6400)
	cam_sys.set_ev_compensation(2.0)
	var rec_over: PhotoRecord = cam_sys.capture_photo(0)

	runner.assert_true(rec_dark.mean_luminance < rec_bal.mean_luminance - 0.15, "Underexposed settings darken captured image pixels")
	runner.assert_true(rec_over.mean_luminance > rec_bal.mean_luminance + 0.20, "Overexposed settings brighten & clip captured image pixels")
	runner.assert_true(rec_over.clip_ratio > rec_bal.clip_ratio + 0.10, "Severe overexposure increases highlight clip ratio")

	# 3. Focus pixel test: AF locked on deer (28m) vs Manual Misfocus (4.5m)
	cam_sys.set_aperture_f(4.5)
	cam_sys.set_shutter_speed_sec(1.0 / 1000.0)
	cam_sys.set_iso_value(400)
	cam_sys.set_ev_compensation(0.0)
	cam_sys.af_mode = &"af_s"
	cam_sys.perform_autofocus()
	var rec_focused: PhotoRecord = cam_sys.capture_photo(0)

	cam_sys.set_focus_distance_manual_m(4.5)
	var rec_misfocus: PhotoRecord = cam_sys.capture_photo(0)
	runner.assert_true(
		rec_focused.subject_edge_sharpness > rec_misfocus.subject_edge_sharpness * 1.40,
		"Misfocused capture blurs subject pixels (focused=%.4f vs misfocus=%.4f)" % [rec_focused.subject_edge_sharpness, rec_misfocus.subject_edge_sharpness]
	)
	studio.free()
	await runner.process_frame


func _test_pixel_dof_motion_and_iso(runner: SceneTree) -> void:
	var rig: Dictionary = await _create_isolated_photo_studio(runner, 28.0)
	var studio: Node3D = rig["studio"] as Node3D
	var cam_sys: CameraSystem = rig["camera"] as CameraSystem
	var deer: Creature = rig["deer"] as Creature

	GameClock.set_time_hours(10.0)
	GameClock.set_weather(&"clear", 0.0)
	cam_sys.tripod_deployed = true

	# 4. Depth-of-Field pixel test: 600mm f/4.0 (creamy bokeh) vs 600mm f/22 (deep focus)
	cam_sys.equip_lens(CameraCatalog.LENS_600_F4)
	cam_sys.af_mode = &"af_s"
	cam_sys.perform_autofocus()
	cam_sys.set_aperture_f(4.0)
	cam_sys.set_shutter_speed_sec(1.0 / 2000.0)
	cam_sys.set_iso_value(400)
	var rec_dof_shallow: PhotoRecord = cam_sys.capture_photo(0)

	cam_sys.set_aperture_f(22.0)
	cam_sys.set_shutter_speed_sec(1.0 / 60.0)
	cam_sys.set_iso_value(400)
	var rec_dof_deep: PhotoRecord = cam_sys.capture_photo(0)
	runner.assert_true(
		rec_dof_shallow.bg_edge_sharpness < rec_dof_deep.bg_edge_sharpness * 0.85,
		"f/4.0 blurs background treeline more strongly than f/22 deep focus"
	)

	# 5. Motion Blur pixel test: Running deer (9.2 m/s lateral) at 1/2000s vs 1/15s
	deer.velocity_xz = Vector2(9.2, 0.0)
	cam_sys.set_aperture_f(4.0)
	cam_sys.set_iso_value(400)
	cam_sys.set_shutter_speed_sec(1.0 / 2000.0)
	var rec_freeze: PhotoRecord = cam_sys.capture_photo(0)

	cam_sys.set_shutter_speed_sec(1.0 / 15.0)
	cam_sys.set_ev_compensation(-3.0)
	var rec_smear: PhotoRecord = cam_sys.capture_photo(0)
	runner.assert_true(
		rec_freeze.subject_edge_sharpness > rec_smear.subject_edge_sharpness * 1.25,
		"Slow 1/15 s shutter visibly motion-smears running wildlife vs 1/2000 s"
	)
	deer.velocity_xz = Vector2.ZERO
	cam_sys.set_ev_compensation(0.0)

	# 6. ISO Sensor Grain pixel test: ISO 100 vs ISO 12800 at matched exposure
	cam_sys.set_aperture_f(8.0)
	cam_sys.set_shutter_speed_sec(1.0 / 125.0)
	cam_sys.set_iso_value(100)
	var rec_iso100: PhotoRecord = cam_sys.capture_photo(0)

	cam_sys.set_aperture_f(16.0)
	cam_sys.set_shutter_speed_sec(1.0 / 4000.0)
	cam_sys.set_iso_value(12800)
	var rec_iso12800: PhotoRecord = cam_sys.capture_photo(0)
	runner.assert_true(
		rec_iso12800.sky_noise_stddev > rec_iso100.sky_noise_stddev * 4.0,
		"ISO 12800 injects >4x higher high-frequency pixel grain than ISO 100"
	)

	studio.free()
	await runner.process_frame


func _test_ground_truth_scoring_and_tips(runner: SceneTree) -> void:
	var rig: Dictionary = await _create_isolated_photo_studio(runner, 38.0)
	var studio: Node3D = rig["studio"] as Node3D
	var cam_sys: CameraSystem = rig["camera"] as CameraSystem
	var deer: Creature = rig["deer"] as Creature

	# Position deer near right rule-of-thirds intersection, golden dawn, active herding
	GameClock.set_time_hours(6.4)
	GameClock.set_weather(&"clear", 0.0)
	deer.position = Vector3(0.32, 0.0, -38.0)
	deer.current_behavior_tag = &"herd"
	await runner.physics_frame

	cam_sys.equip_lens(CameraCatalog.LENS_600_F4)
	cam_sys.tripod_deployed = true
	cam_sys.set_aperture_f(4.0)
	cam_sys.set_shutter_speed_sec(1.0 / 1000.0)
	cam_sys.set_iso_value(800)
	cam_sys.set_wb_preset(&"auto")
	cam_sys.set_ev_compensation(0.0)
	cam_sys.af_mode = &"af_s"
	cam_sys.perform_autofocus()

	var hero_shot: PhotoRecord = cam_sys.capture_photo(0)
	runner.assert_true(hero_shot.total_score >= 78.0, "Well-operated golden-hour telephoto portrait scores >=78 (got %.1f)" % hero_shot.total_score)
	runner.assert_true(hero_shot.badge_tier == &"gold" or hero_shot.badge_tier == &"diamond", "Hero capture earns Gold or Diamond badge")
	runner.assert_true(hero_shot.star_rating >= 4, "Hero capture earns 4-5 stars")

	# Misfocus failure mode + diagnostic tip
	cam_sys.set_focus_distance_manual_m(5.0)
	var misfocus_shot: PhotoRecord = cam_sys.capture_photo(0)
	runner.assert_true(misfocus_shot.total_score < hero_shot.total_score - 20.0, "Severe misfocus drops total score by >20 pts")
	runner.assert_true(_tips_contain(misfocus_shot.tips, "focus"), "Misfocused shot generates explicit focus tip")

	# Motion blur failure mode + diagnostic tip
	cam_sys.af_mode = &"af_s"
	cam_sys.perform_autofocus()
	deer.velocity_xz = Vector2(9.4, 0.0)
	cam_sys.set_shutter_speed_sec(1.0 / 15.0)
	cam_sys.set_iso_value(100)
	var blur_shot: PhotoRecord = cam_sys.capture_photo(0)
	runner.assert_true(_tips_contain(blur_shot.tips, "motion blur"), "Slow-shutter action shot generates motion-blur tip")
	deer.velocity_xz = Vector2.ZERO

	# Disturbance / spooked penalty + ethics tip
	deer.alert_hsm.force_flee(deer.species, deer.get_instance_id(), deer.global_position)
	cam_sys.set_shutter_speed_sec(1.0 / 1000.0)
	cam_sys.set_iso_value(800)
	var spooked_shot: PhotoRecord = cam_sys.capture_photo(0)
	runner.assert_true(spooked_shot.disturbance_penalty >= 14.0, "Spooked fleeing wildlife applies disturbance penalty")
	runner.assert_true(_tips_contain(spooked_shot.tips, "spooked"), "Spooked shot teaches downwind/crouched fieldcraft")

	# Occlusion failure mode: place cover boulder between camera and deer
	var boulder := StaticBody3D.new()
	boulder.collision_layer = AppConfig.LAYER_ENVIRONMENT_STATIC
	var b_col := CollisionShape3D.new()
	var b_box := BoxShape3D.new()
	b_box.size = Vector3(5.0, 5.0, 1.5)
	b_col.shape = b_box
	boulder.add_child(b_col)
	boulder.position = Vector3(0.0, 1.2, -16.0)
	studio.add_child(boulder)
	await runner.physics_frame
	await runner.physics_frame

	var occ_shot: PhotoRecord = cam_sys.capture_photo(0)
	runner.assert_true(occ_shot.subject.is_occluded, "Cover rock between lens and deer marks subject occluded")
	runner.assert_true(occ_shot.total_score <= 42.0 and _tips_contain(occ_shot.tips, "occluded"), "Occluded capture caps score and advises repositioning")

	studio.free()
	await runner.process_frame


func _test_burst_and_gallery_disk_roundtrip(runner: SceneTree) -> void:
	var rig: Dictionary = await _create_isolated_photo_studio(runner, 32.0)
	var studio: Node3D = rig["studio"] as Node3D
	var cam_sys: CameraSystem = rig["camera"] as CameraSystem

	cam_sys.gallery_store.clear_all()
	cam_sys.perform_autofocus()
	var t0_usec: int = Time.get_ticks_usec()
	var burst_shots: Array[PhotoRecord] = cam_sys.capture_burst_immediate(3, 0.16)
	var ms_per_shot: float = float(Time.get_ticks_usec() - t0_usec) / 3000.0
	print("  [Perf] CameraSystem capture + post-FX + evaluator + disk save: %.2f ms / frame" % ms_per_shot)
	runner.assert_eq(burst_shots.size(), 3, "3-frame burst produces 3 sequential PhotoRecords")
	runner.assert_eq(burst_shots[2].burst_index, 2, "Burst frame indices increment cleanly (0, 1, 2)")
	runner.assert_true(FileAccess.file_exists(burst_shots[0].image_path), "Captured PNG written to gallery directory")
	runner.assert_true(FileAccess.file_exists(burst_shots[0].thumb_path), "160x90 thumbnail PNG written to gallery directory")

	var fav_id: StringName = burst_shots[1].photo_id
	var fav_now: bool = cam_sys.gallery_store.toggle_favorite(fav_id)
	runner.assert_true(fav_now, "toggle_favorite marks burst frame #1 as favorite")

	# Reload into fresh store instance to prove atomic JSON round-trip
	var reloaded := PhotoGalleryStore.new()
	reloaded.configure(TEST_GALLERY_DIR)
	runner.assert_eq(reloaded.records.size(), 3, "Reloaded gallery_index.json restores all 3 burst captures")

	var found_fav: bool = false
	for r: PhotoRecord in reloaded.records:
		if r.photo_id == fav_id and r.is_favorite:
			found_fav = true
	runner.assert_true(found_fav, "Favorite state survives disk serialization round-trip")

	reloaded.delete_photo(burst_shots[0].photo_id)
	runner.assert_eq(reloaded.records.size(), 2, "delete_photo removes frame and updates JSON index")

	studio.free()
	await runner.process_frame


func _test_stage4_assets_and_full_main_integration(runner: SceneTree) -> void:
	# 1. Verify all 9 Stage 4 camera & badge SVGs load cleanly
	var icon_names: Array[String] = [
		"badge_bronze.svg", "badge_silver.svg", "badge_gold.svg", "badge_diamond.svg",
		"hud_af_brackets.svg", "hud_battery.svg", "hud_histogram.svg", "hud_metering_mode.svg", "hud_sd_card.svg",
	]
	for ic: String in icon_names:
		var tex: Texture2D = load("res://ui/icons/camera/" + ic) as Texture2D
		runner.assert_true(tex != null, "Stage 4 vector icon loads as Texture2D: %s" % ic)

	# 2. Verify all 6 optimized custom 3D equipment GLBs load cleanly
	var glb_paths: Array[String] = [
		"res://player/models/harrier_m1_camera_body.glb",
		"res://player/models/lens_100_400mm.glb",
		"res://player/models/lens_600mm_f4.glb",
		"res://player/models/binoculars_10x42.glb",
		"res://player/models/tripod.glb",
		"res://world/landmarks/photographer_backpack.glb",
	]
	for gp: String in glb_paths:
		var ps: PackedScene = load(gp) as PackedScene
		runner.assert_true(ps != null, "Stage 4 custom 3D gear GLB loads as PackedScene: %s" % gp)

	# 3. Full Stage4PhotographyMain end-to-end boot, raise viewfinder, AF, shutter & gallery review
	var main_packed: PackedScene = load("res://core/bootstrap/stage4_photography_main.tscn") as PackedScene
	runner.assert_true(main_packed != null, "stage4_photography_main.tscn loads cleanly")
	var main_inst: Stage4PhotographyMain = main_packed.instantiate() as Stage4PhotographyMain
	runner.root.add_child(main_inst)
	await runner.physics_frame
	await runner.physics_frame

	main_inst.camera_system.gallery_store.configure(TEST_GALLERY_DIR)
	main_inst.camera_system.gallery_store.clear_all()

	# Place player in open meadow clearing and spawn a Grey Heron 32m ahead along sightline
	var meadow_xz := Vector2(-140.0, -90.0)
	var p_y: float = main_inst.reserve_world.sample_ground_height(meadow_xz.x, meadow_xz.y) + 0.12
	main_inst.player.global_position = Vector3(meadow_xz.x, p_y, meadow_xz.y)
	var p_pos: Vector3 = main_inst.player.global_position
	var h_y: float = main_inst.wildlife_manager.sample_ground_height(p_pos.x, p_pos.z - 32.0)
	var spawned: Array[Creature] = main_inst.wildlife_manager.spawn_species_group(&"grey_heron", Vector2(p_pos.x, p_pos.z - 32.0), 1, 444)
	spawned[0].auto_tick_in_physics = false
	spawned[0].global_position = Vector3(p_pos.x, h_y, p_pos.z - 32.0)
	var eye_y: float = p_pos.y + 1.64
	var target_y: float = h_y + 0.45
	main_inst.player.camera_rig.yaw_rad = 0.0
	main_inst.player.camera_rig.pitch_rad = atan2(target_y - eye_y, 32.0)
	main_inst.camera_system.set_focal_length_mm(100.0)
	await runner.physics_frame

	main_inst.player.camera_rig.equipment_rig.set_requested_equipment(PlayerEquipmentRig.EQUIP_CAMERA, p_pos)
	for _i: int in range(20):
		main_inst.player.step_simulation(1.0 / 60.0)
	runner.assert_true(main_inst.viewfinder_hud.is_viewfinder_active, "Raising Harrier M1 activates CameraViewfinderHud")

	var af_d: float = main_inst.camera_system.perform_autofocus()
	runner.assert_true(af_d > 20.0 and af_d < 45.0, "CameraSystem AF raycast locks onto Grey Heron (~32 m, got %.1f m)" % af_d)

	var captured: PhotoRecord = main_inst.camera_system.trigger_shutter_release()
	runner.assert_eq(captured.subject.species_id, &"grey_heron", "Captured PhotoRecord identifies framed Grey Heron")
	runner.assert_true(main_inst.foley.shutter_play_count >= 1, "PlayerFoleyController plays 48 kHz mechanical shutter sound")
	runner.assert_eq(main_inst.gallery_panel.photos.size(), 1, "PhotoGalleryPanel receives evaluated PhotoRecord via Signals")

	main_inst.camera_system.set_gallery_open(true)
	runner.assert_true(main_inst.gallery_panel.visible, "Toggling gallery opens PhotoGalleryPanel lightbox")
	main_inst.camera_system.set_gallery_open(false)

	main_inst.shutdown_cleanly()
	main_inst.free()
	await runner.create_timer(0.08).timeout


func _create_isolated_photo_studio(runner: SceneTree, subj_dist_m: float) -> Dictionary:
	var studio := Node3D.new()
	runner.root.add_child(studio)

	var cam_sys := CameraSystem.new()
	cam_sys.storage_dir = TEST_GALLERY_DIR
	cam_sys.position = Vector3(0.0, 0.65, 0.0)
	studio.add_child(cam_sys)

	var sp: SpeciesResource = SpeciesCatalog.create_species_resource(&"roe_deer")
	var deer := Creature.new()
	deer.auto_tick_in_physics = false
	deer.setup_creature(sp, Vector3(0.0, 0.0, -subj_dist_m), 505)
	studio.add_child(deer)

	await runner.physics_frame
	await runner.physics_frame
	return {"studio": studio, "camera": cam_sys, "deer": deer}


func _mean_r_over_b(img: Image) -> float:
	var sum_r: float = 0.0
	var sum_b: float = 0.0
	for y: int in range(0, img.get_height(), 4):
		for x: int in range(0, img.get_width(), 4):
			var c: Color = img.get_pixel(x, y)
			sum_r += c.r
			sum_b += c.b
	return sum_r / maxf(sum_b, 0.0001)


func _tips_contain(tips: PackedStringArray, needle_lower: String) -> bool:
	for t: String in tips:
		if t.to_lower().contains(needle_lower):
			return true
	return false


func _cleanup_test_gallery() -> void:
	var store := PhotoGalleryStore.new()
	store.configure(TEST_GALLERY_DIR)
	store.clear_all()
	var abs_dir: String = ProjectSettings.globalize_path(TEST_GALLERY_DIR)
	if FileAccess.file_exists(TEST_GALLERY_DIR.path_join("gallery_index.json")):
		DirAccess.remove_absolute(abs_dir.path_join("gallery_index.json"))
	DirAccess.remove_absolute(abs_dir)


func _restore_clock_defaults() -> void:
	if GameClock != null:
		GameClock.set_time_hours(6.5)
		GameClock.set_weather(&"clear", 0.0)
		GameClock.set_wind(Vector2(0.707107, 0.707107), 3.2)
