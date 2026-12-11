# WILD FRAME — Living Codebase Map

**Stage Status:** Stage 8 — Content Expansion & Front-End (`0.9.0-stage8`)  
**Pinned Engine:** Godot `4.7.2-stable` (`Forward+`, GDScript-first)  
**Primary Export Target:** Windows Desktop (`x86_64`) + Linux (`x86_64` dev/CI)

---

## 1. Godot 4.7.2 Addon Compatibility Matrix (Verified Stage 0)

Per `PLAN.md` §13, all three adopted core addons were inspected against **Godot `4.7.2-stable`**, compiled/installed from pinned upstream release tags, and verified at runtime in headless Godot `4.7.2-stable`:

| Addon | Pinned Release | License | Minimum Compat | `godot-cpp` Ref | Godot `4.7.2-stable` Verification Result |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Terrain3D** (`TokisanGames/Terrain3D`) | `v1.1.0-stable` (`2026-10-30`) | MIT | `4.5` (`terrain.gdextension`) | `60b5a4196de8` | **PASS (with 1 surgical headless fix)** — Compiled `libterrain.linux.debug.x86_64.so` (`4.0 MB` stripped) cleanly with C++17. During headless `--import` under Godot `4.7.2-stable`, `addons/terrain_3d/src/double_slider.gd:25` threw a typed-int assignment error because `EditorInterface.get_editor_settings()` / `display_scale` evaluates to `Nil` in headless mode; patched with a 3-line null-safe fallback. `Terrain3D`, `Terrain3DMaterial`, `Terrain3DRegion`, and `Terrain3DAssets` register and instantiate cleanly as `Node3D`. |
| **LimboAI** (`limbonaut/limboai`) | `v1.8.1` (`2026-08-20`) | MIT | `4.2` / `4.6` ABI (`limboai.gdextension`) | `5ffd70e34d0a` (`4.6` ABI) | **PASS** — Upstream `v1.8.1` explicitly targets Godot `4.7.2`; compiled `liblimboai.linux.editor.x86_64.so` (`4.0 MB` stripped) cleanly; `BehaviorTree`, `BTPlayer`, `BTSequence`, `LimboHSM`, `LimboState`, and `Blackboard` register in `ClassDB` and execute state/blackboard round-trips in `4.7.2-stable`. |
| **Phantom Camera** (`ramokz/phantom-camera`) | `v0.12.1.1` (`2026-12-02`) | MIT | `4.4+` (Pure GDScript) | N/A (GDScript) | **PASS** — Pure GDScript plugin loads cleanly in `4.7.2-stable` with `PhantomCameraManager` registered in `[autoload]` (`project.godot`) and `addons/phantom_camera/examples/.gdignore` excluding demo scenes; `PhantomCameraHost` mounts on `BootstrapCamera` (`main.tscn`) and `PhantomCamera3D` instantiates cleanly as `Node3D`. |

> **Platform Binary Note:** Linux `x86_64` GDExtension shared libraries (`.so`) are built and committed in `addons/terrain_3d/bin/` and `addons/limboai/bin/` so Linux dev and CI headless tests run out-of-the-box. When building a Windows release package on a workstation or Windows CI runner, extract the corresponding `windows.*.x86_64.dll` binaries from the pinned official release archives (`Terrain3D_v1.1.0-stable.zip` SHA-256 `51b78bc7...` and `limboai+v1.8.1.gdextension-4.6.zip` SHA-256 `0910411f...`).

---

## 2. Repository & `res://` Directory Layout

```text
Wild-Frame-02/
├── project.godot                     # Godot 4.7.2 config, autoloads, input map, 8 named 3D physics layers
├── export_presets.cfg                # Preset 0: Windows Desktop (x86_64, primary) | Preset 1: Linux (x86_64)
├── AGENTS.md                         # Agent schema wiring .skills/, pre-stage 4B checks & human-gate workflow
├── MANIFEST.csv                      # Licensing & provenance manifest (engine, addons, skills; media deferred to Stage 9)
├── ASSET_AUDIT_REPORT.md             # Forensic Batch 1 & 2 asset audit, 32-file 48kHz audio DSP log & 4B stage schedule
│
├── core/                             # App bootstrap & global singletons (Autoloads)
│   ├── signals.gd                    # `Signals` autoload — typed EventBus (world, POI, streaming, player, noise, gear, AI, photo)
│   ├── app_config.gd                 # `AppConfig` autoload — collision layers, presets & comfort/accessibility flags
│   ├── graphics_safety.gd            # `GraphicsSafety` autoload — GPU-driver failure watch → safe (Compatibility) renderer via `user://graphics_override.cfg` + restart, map-load crash sentinel, flushed `user://logs/wildframe_trace.log`
│   ├── render_failure_logger.gd      # `RenderFailureLogger` (Logger) — thread-safe capture of rendering-device resource failures for `GraphicsSafety`
│   ├── deterministic_rng.gd          # `DeterministicRng` autoload — seeded named RNG streams
│   ├── game_clock.gd                 # `GameClock` autoload — 24h clock, dawn/day/dusk/night phases, wind & weather state
│   ├── perf_monitor.gd               # `PerfMonitor` — FPS, frame-ms, draw-call, node-count & static-RAM sampler
│   ├── game_settings.gd              # `GameSettings` autoload — volumes, look, FOV, head bob, reduced motion, window/V-Sync, quality → `user://settings.cfg`
│   ├── scene_director.gd             # `SceneDirector` autoload — launch requests (new/continue/load), threaded loading screen, intermission card, save-slot listing
│   └── bootstrap/
│       ├── main.tscn / main.gd       # Stage 0 empty lit scene (`MainBootstrap`)
│       ├── stage1_test_arena.tscn/.gd# Stage 1 80m×80m FP proving ground (7 surfaces, slopes, overhang, mantle, props)
│       ├── stage2_reserve_main.tscn/.gd # Stage 2 playable 4×4 km reserve scene (`Stage2ReserveMain`)
│       ├── stage3_wildlife_main.tscn/.gd # Stage 3 playable 4×4 km reserve + live wildlife AI (`Stage3WildlifeMain`)
│       ├── stage4_photography_main.tscn/.gd # Stage 4 playable 4×4 km reserve + wildlife AI + Harrier M1 optics (`Stage4PhotographyMain`)
│       ├── stage5_progression_main.tscn/.gd # Stage 5 playable sanctuary + Field Guide + contracts + gear unlocks + save/v1 (`Stage5ProgressionMain`)
│       ├── stage6_immersion_main.tscn/.gd   # Stage 6 full sanctuary + day-night/weather/LUTs + 3D audio (`Stage6ImmersionMain`, `_build_stage_extensions()` hook)
│       ├── stage7_visual_main.tscn/.gd      # Stage 7: 18 species, photoreal flora/landmarks, Safari Cruiser travel/hide (`Stage7VisualMain`)
│       ├── frontend_main.tscn/.gd           # **Main scene** (Stage 8): splash → title → main menu (`FrontendMain`); `--smoke-boot` starts a new game
│       └── stage8_content_main.tscn/.gd     # Stage 8 game scene: pause menu, free driving, rare encounters, secrets, autosave (`Stage8ContentMain`)
│
├── world/                            # Stage 2–7 4.096×4.096 km Terrain3D Reserve, Atmosphere, Weather, Water, Foliage & POIs
│   ├── reserve_world.tscn / .gd      # `ReserveWorld` — orchestrates Terrain3D, foliage, water, horizon, streaming & `DayNightWeatherDirector`
│   ├── atmosphere/
│   │   ├── color_grading_lut_library.gd     # `ColorGradingLutLibrary` — slices & cross-blends 4 `256×16` LUT strips into `ImageTexture3D`
│   │   ├── day_night_weather_director.gd    # `DayNightWeatherDirector` — 24h sun/moon ephemeris, cross-faded HDRI skies, eased weather/fog/LUT, lightning/thunder & rain/mist particles
│   │   ├── render_profile.gd         # `RenderProfile` — AgX/AO/glow base look + per-preset shadow, AO, MSAA & volumetric-fog budgets
│   │   ├── sky_blend.gdshader        # Sky shader: cross-fades two HDRI panoramas and mixes the procedural day/dusk/night palette
│   │   └── hdri/                     # 8 `2048×1024` EXR skies (imported as RGBE9995, ~8 MB each) downsampled from the Poly Haven 4K sources so exports ship them
│   ├── grading/                      # 4 calibrated `256×16` (`16×16×16`) sRGB LUT PNGs (`neutral_daylight`, `crisp_morning_mist`, `warm_golden_hour`, `cool_twilight`)
│   ├── horizon/horizon_ridge_builder.gd # `HorizonRidgeBuilder` — noise-silhouette forested ridges (r 3.4 / 4.2 km) + apron ring, fog-blended
│   ├── horizon/horizon_ridge.gdshader # Horizon ridge shader: tree-line/rock tint, sky-matched haze by distance
│   ├── terrain/reserve_terrain_generator.gd # `ReserveTerrainGenerator` — 16-region heightmap, 6-layer PBR splat (Stage 8 forest moss) & collision
│   ├── vegetation/
│   │   ├── foliage_wind.gdshader     # Global-uniform wind trunk bend + leaf flutter + rain wetness + normal maps; `impostor_mode` camera-facing dithered LOD3 cards
│   │   └── reserve_vegetation_distributor.gd # `ReserveVegetationDistributor` — 9 photoreal `Terrain3DMeshAsset` slots (pine/alder/willow/spindle, reeds/fern/grass, boulders/mossy rocks) + understory pass
│   ├── water/
│   │   ├── reserve_water.gdshader    # Upgraded 3-train Gerstner wind-waves + multi-layer concentric raindrop ripples + depth refraction/foam
│   │   └── reserve_water_system.gd   # `ReserveWaterSystem` — Mirror Lake, East River ribbon, SW Marsh, wading `Area3D`s & live wind/rain uniform sync
│   ├── pois/poi_builder.gd           # `PoiBuilder` — instantiates 9 reserve POIs + grounded colliders + signpost `InteractableProp`s + cairns
│   ├── pois/structure_collider_kit.gd # `StructureColliderKit` — box / stair-ramp (`is_stairs`) / rail collider helpers
│   ├── pois/structure_colliders.gd   # `StructureColliders` — GLB-measured tower, camp cabin (door, chairs, lamps), boardwalk & lakeshore-blind colliders + seats
│   ├── pois/poi_dressing_builder.gd  # `PoiDressingBuilder` — Stage 7 fences, picnic tables, footbridge, oak grove & `SpottingScopeProp`s per POI
│   ├── streaming/region_streaming_manager.gd # `RegionStreamingManager` — 16×16 cell (`256m`) hysteresis streamer
│   ├── props/
│   │   ├── interactable_prop.gd      # `InteractableProp` (`LAYER_INTERACTABLE` trail boards, stations, blinds) with default feedback per kind
│   │   ├── seat_prop.gd              # `SeatProp` — benches, porch chairs, blind viewing ports (`Signals.seat_requested`)
│   │   ├── door_prop.gd              # `DoorProp` — hinged, animated cabin / blind doors
│   │   ├── pickup_prop.gd            # `PickupProp` — collectable items (camp backpack)
│   │   ├── portable_blind.gd         # `PortableBlind` — validated placement, solid shell, door seat (`[P]`, `[E]`)
│   │   ├── tracking_clue_prop.gd     # `TrackingClueProp` — interactive 3D wildlife tracks, scat, rooting & feathers (`[E]`)
│   │   ├── tracking_clue_spawner.gd  # `TrackingClueSpawner` — 18 photoreal soil `Decal` trail clues + hosts the `PortableBlind` (`[P]`)
│   │   ├── safari_cruiser_vehicle.gd # `SafariCruiserVehicle` — Stage 8 drivable kinematics (fence/water/grade/obstacle rules, speed-scaled engine noise), driver-door wheel, route-board fast travel & spotting-deck hide; GLB turned to face -Z, seat in the cab, eased suspension, checked exits
│   │   ├── cruiser_visual_rig.gd     # `CruiserVisualRig` — bone-driven wheel roll, steering knuckles/wheel and body lean from the driving state
│   │   ├── vehicle_camera_rig.gd     # `VehicleCameraRig` — C at the wheel: cabin / chase (occlusion pull-in) / trackside views
│   │   ├── secret_site_dressing.gd   # `SecretSiteDressing` — props & moss for the 7 secret sites
│   │   ├── shaders/moss_cover.gdshader # World-up moss blend for secret-site props
│   │   └── spotting_scope_prop.gd    # `SpottingScopeProp` — `[E]` eyepiece view (4–24×) + long-range sweep → `Signals.spotting_scope_used`
│   ├── landmarks/                    # Game-ready `.glb` landmarks (cabins, tower, blinds, boardwalk, backpack) + Stage 7 `safari_cruiser`, `portable_popup_blind`, `camp_picnic_table_bench`, `tower_spotting_telescope`, `trailhead_signpost`, `wayfinding_cairn`, `wooden_footbridge`, `wooden_trail_fence`
│   ├── foliage/                      # Photoreal `tree_baltic_pine_01`, `tree_black_alder_01`, `tree_goat_willow_01`, `shrub_european_spindle_01`, Megascans reeds/fern/grass/mossy rocks, Poly Haven boulders, `english_oak_set`, `nordic_cliff`
│   ├── textures/clues/               # 4 tracking-clue soil decals + derived normal maps (hoof, paw, bird+feathers, scat/rub)
│   ├── textures/                     # 6 packed `512×512` `RGBA8` `Terrain3D` `Albedo+Height` & `Normal+Roughness` pairs
│   └── blockout_meshes/              # CC0 Kenney Nature Kit `.glb` greybox props
│
├── player/                           # Stage 1–2 First-Person Core & Terrain3D Splat Acoustics (`res://player/`)
│   ├── player.tscn                   # Assembled `CharacterBody3D` first-person rig
│   ├── player_controller.gd          # `PlayerController` — slopes (<=42°), ceiling crouch guard, kinematic mantle
│   ├── player_state_machine.gd       # `PlayerStateMachine` (`idle`, `walk`, `sprint`, `crouch`, `careful`, `air`, `photo`, `binoculars`)
│   ├── player_stamina_breath.gd      # `PlayerStaminaBreath` — sprint stamina hysteresis & ~4s breath-hold sway damping
│   ├── player_surface_noise.gd       # `PlayerSurfaceNoise` — 7-surface ray/water + live `Terrain3D` splat detector
│   ├── player_camera_rig.gd          # `PlayerCameraRig` — head-bob, landing dip, look-ahead, wall-safe lean & telephoto VFOV
│   ├── player_equipment_rig.gd       # `PlayerEquipmentRig` — weighted spring socket, M1/R5 bodies + 3 lens `.glb` viewmodels, tripod & live body/lens/FOV sync
│   ├── player_interactor.gd          # `PlayerInteractor` — 2.6m context-sensitive `RayCast3D` (walls occlude)
│   ├── player_seat_controller.gd     # `PlayerSeatController` — sit/stand, look anchor, telescope zoom
│   ├── tripod_mount.gd / tripod_stand.gd # `TripodMount` — plant + mount camera (pan/tilt head, zero sway), step off, remount via `TripodStand`, announced auto-pack
│   ├── viewmodel/fp_arms.gd          # `FpArms` — procedural sleeved arms + gloves holding the camera / binoculars
│   ├── player_flashlight.gd          # `PlayerFlashlight` — `[R]` head torch (quality-scaled shadows, faint noise)
│   └── models/                       # 7 optimized `.glb` gear models (`harrier_m1_camera_body`, `harrier_r5_mk2_camera_body`, `lens_100_400mm`, `lens_600mm_f4`, `lens_24_105mm`, `binoculars_10x42`, `tripod`)
│
├── wildlife/                         # Stage 3–7 Wildlife AI & All 18 Rigged Hero Species (`res://wildlife/`)
│   ├── creature.gd                   # `Creature` (`LAYER_WILDLIFE | LAYER_PHOTO_SUBJECT`) — needs, weather utility, flight/swim kinematics & acoustic signals; slope-aligned rig, feeler-ray avoidance, smooth water-edge turn
│   ├── models/                       # All 18 repaired `-Z` grounded skeletal `.glb` rigs (Stage 6 ten + `common_kingfisher`, `eurasian_eagle_owl`, `european_robin`, `red_squirrel`, `eurasian_otter`, `european_badger`, `common_frog`, `great_spotted_woodpecker`)
│   ├── perception/wildlife_perception.gd # `WildlifePerception` — sight FOV/3D LOS/blind concealment, weather sight/hearing attenuation, wind plume & trust memory
│   ├── ai/
│   │   ├── creature_alert_hsm.gd     # `CreatureAlertHsm` (`LimboHSM`) — `Calm → Curious → Suspicious → Alert → Flee` + herd alarm
│   │   ├── creature_bt_builder.gd    # `CreatureBtBuilder` — `LimboAI` `BTDynamicSelector` reactive preemption + ecological utility brain
│   │   └── tasks/                    # `BTCondAlertState`, `BTActFleeThreat`, `BTActVigilanceScan`, `BTActInvestigate`, `BTActEcologicalUtility`
│   ├── flocking/boids_steering.gd    # `BoidsSteering` — Reynolds separation, alignment & cohesion in XZ
│   ├── visuals/creature_rig_builder.gd # `CreatureRigBuilder` — all 18 skeletal `.glb` `AnimationPlayer` rigs (incl. avian `Soar`/`flight`, duck `swim`, Stage 8 procedural frog hop & woodpecker drumming); gait hysteresis + per-species playback via `LocomotionTuning`
│   ├── visuals/locomotion_tuning.gd  # `LocomotionTuning` — per-species clip sync speeds (Froude-bounded), gait hysteresis, playback rate
│   └── spawning/wildlife_spawn_manager.gd # `WildlifeSpawnManager` — 18-species biome streamer, 3-tier AI LOD, blind/vehicle-hide concealment, call & spotting-scope routing
│
├── photography/                      # Stage 4 Photography System (`res://photography/`)
│   ├── camera_system.gd              # `CameraSystem` — full-frame Harrier M1 + 100-400mm & 600mm f/4, AF-S/AF-C/MF, IS, burst & on-demand full-res GPU capture (post viewport + 320 px scoring proxy)
│   ├── shaders/capture_post.gdshader # Photo post: display-referred exposure/WB, shake + subject motion blur, grain, vignette
│   ├── optics/camera_optics_math.gd  # `CameraOpticsMath` — thin-lens CoC, EV100 exposure triangle, Tanner-Helland WB, motion/shake blur & ISO sigma
│   ├── shaders/viewfinder_post.gdshader # `viewfinder_post.gdshader` — live viewfinder vignette, WB tint, EV gain & sensor grain
│   ├── pipeline/
│   │   ├── scene_frame_synthesizer.gd # `SceneFrameSynthesizer` — 3D frustum depth/subject mask + deterministic headless frame synthesis
│   │   └── optical_post_processor.gd # `OpticalPostProcessor` — §21.2 chain: WB → EV → DoF → motion/shake blur → ISO grain → jitter
│   ├── evaluation/photo_evaluator.gd # `PhotoEvaluator` — 0–100 score, 1–5 stars, Bronze..Diamond badge & actionable fieldcraft tips
│   └── storage/photo_gallery_store.gd # `PhotoGalleryStore` — PNG + 160×90 thumbnail + atomic `gallery_index.json` persistence
│
├── progression/                      # Stage 5 Progression, Field Guide & Economy (`res://progression/`)
│   ├── field_guide_state.gd          # `FieldGuideState` — 7-species compendium, sightings/tracks/photos, auto & manual pinned plates, log
│   ├── progression_manager.gd        # `ProgressionManager` — contract evaluator, credits/reputation/rank, gear unlocks, fieldcraft modifiers, blind `[P]` & calls `[K]`
│   └── content_director.gd           # `ContentDirector` — rare encounters (phase/weather windows, spawn/despawn, photo bonus) & secret-site hints/discovery
│
├── ui/                               # `unslop`-crafted quiet chrome HUD, Viewfinder, Gallery, Field Guide & GPS map (CC-BY-4.0: @heydamir)
│   ├── theme/wf_theme.tres           # `Inter`, `JetBrainsMono` (`MonoLabel`), `Lora` & `Newsreader` editorial serif variations, `#D69A43` accent
│   ├── fonts/                        # SIL OFL 1.1 `Inter`, `JetBrainsMono`, `Lora` (4 styles), `Newsreader_14pt` (3 styles) + OFL texts
│   ├── icons/map/                    # 6 normalized monochrome 1.75px line SVGs (`camp`, `tower`, `blind`, `overlook`, `player_arrow`, `viewfinder`)
│   ├── icons/camera/                 # 9 normalized `#FFFFFF` SVGs (`hud_af_brackets`, `hud_battery`, `hud_histogram`, `hud_metering_mode`, `hud_sd_card`, `badge_*`)
│   ├── icons/field_guide/            # 19 normalized `#FFFFFF` SVGs (all `18` species silhouettes + `assignment_stamp.svg`)
│   ├── hud/contrast_reticle.gd       # `ContrastReticle` — outlined centre dot, amber focus ring
│   ├── hud/scope_overlay.gd          # `ScopeOverlay` — telescope field stop + zoom readout
│   ├── hud/player_hud.tscn / .gd     # `PlayerHud` — compass + live clock/phase/weather/wind pills, stamina/noise bars, optics & `[E]` keycap
│   ├── camera/camera_viewfinder_hud.tscn/.gd # `CameraViewfinderHud` — EVF exposure preview, rule-of-thirds, AF brackets, live histogram, EV bar & tabular EXIF strip
│   ├── camera/af_bracket_reticle.gd  # `AfBracketReticle` — two-tone drawn AF brackets
│   ├── camera/evf_preview.gdshader   # Live viewfinder exposure / WB simulation (same maths as the photo post)
│   ├── gallery/photo_gallery_panel.tscn/.gd  # `PhotoGalleryPanel` (`[G]`) — filmstrip, lightbox, badge/stars, EXIF, tips, favorite, pin-to-guide & delete
│   ├── field_guide/field_guide_panel.tscn/.gd # `FieldGuidePanel` (`[J]`) — editorial `Species`, `Assignments` (with stamp), and `Field gear & log` tabs
│   ├── map/gps_map_panel.tscn / .gd  # `GpsMapPanel` (`[M]`) — 64×64 fog-of-war topographic map, POI pins & `save/v1` hex serialization
│   └── frontend/                     # Stage 8 front-end: `FrontendStyle` kit, `JournalEntryButton`, splash/title/main-menu/loading/intermission screens, `PauseMenu`, settings & saves panels, 3 shaders, `art/` plates
│
├── audio/                            # Bus hierarchy, multi-stem ambient soundscape & 3D spatial wildlife/Foley controllers
│   ├── default_bus_layout.tres       # `Master` (limiter), `Music`, `Ambient`, `SFX` (`Wildlife`, `Equipment`), `Voice`
│   ├── ambient_soundscape_controller.gd # `AmbientSoundscapeController` — 4 crossfading `Ambient` stems (13 `.ogg` loops + thunder one-shot)
│   ├── ambience/                     # The 14 mastered ambience `.ogg`s (moved in Stage 8 from a `.gdignore` folder so exports ship them)
│   ├── vehicle_audio_controller.gd   # `VehicleAudioController` — cruiser engine + tyre loops (synthesised by `tools/audio/synth_vehicle_engine.py`), pitch/level by speed
│   ├── wildlife_call_audio_controller.gd # `WildlifeCallAudioController` — K call / hand-whistle one-shots (`audio/sfx/calls/`, synthesised by `tools/audio/synth_wildlife_calls.py`)
│   ├── wildlife_audio_controller.gd  # `WildlifeAudioController` — 10-voice 3D `Wildlife` pool, 51 curated `.wav`s, 5 bird landmarks & graceful missing-cue skip
│   ├── player_foley_controller.gd    # `PlayerFoleyController` — 7 surface `.wav` slice voices + gear/breath + 5 camera mechanical voices
│   ├── ui_audio_controller.gd        # `UiAudioController` — 10 `48 kHz` journal/map/discovery + front-end tick/shutter/focus/strap cues on `&"SFX"`
│   └── sfx/{footsteps,equipment,ui,wildlife}/ # 73 imported Mono `48 kHz` `16-bit PCM` `.wav` files
│
├── save/                             # Stage 5 Versioned `save/v1` Persistence (`res://save/`)
│   ├── save_schema_migrator.gd       # `SaveSchemaMigrator` — `v0 → v1` forward schema migrator & non-crashing default filler (+ optional `vehicle` and Stage 8 `content` sections)
│   └── save_manager.gd               # `SaveManager` — atomic `.tmp` → `.bak` → `.json` writer with SHA-256 verification & backup recovery
│
├── data/                             # Shared `Resource` & deterministic catalog definitions across domains
│   ├── movement/                     # `PlayerMovementConfig` (`.gd` + `default_movement_config.tres`)
│   ├── surfaces/                     # `SurfaceAcousticProfile` & `SurfaceCatalog` (7 ecological surface specs)
│   ├── world/                        # `ReserveLayout` (`4096m` relief, 9 biomes, trails) & `PoiCatalog` (9 POIs)
│   ├── wildlife/                     # `SpeciesResource` & `SpeciesCatalog` + `SpeciesSpecsStage7` (all 18 hero species + weather activity curves, taxonomy & track signs)
│   ├── photography/                  # `CameraSpec`, `CameraCatalog` (`M1` & `R5 Mk II` bodies, 3 lenses), `PhotoSubjectInfo`, `PhotoRecord`
│   ├── progression/                  # `AssignmentCatalog` (25 contracts) & `UpgradeCatalog` (17 gear/tool/fieldcraft/guide items + 6 ranks)
│   └── content/                      # `RareEncounterCatalog` (6 rare individuals) & `SecretCatalog` (7 secret sites)
│
├── addons/                           # Pinned third-party Godot 4.7.2 addons (Win x64 / macOS / Linux x64 GDExtension binaries vendored from official releases — see `addons/VENDORED_BINARIES.md`)
│   ├── terrain_3d/                   # TokisanGames/Terrain3D v1.1.0-stable (MIT)
│   ├── limboai/                      # limbonaut/limboai v1.8.1 (MIT)
│   └── phantom_camera/               # ramokz/phantom-camera v0.12.1.1 (MIT)
│
├── tests/                            # Headless GDScript test runner & per-stage suites (~1,270 total assertions)
│   ├── run_tests.gd                  # Async-capable `SceneTree` headless runner (exits non-zero on any failure)
│   ├── test_stage0_foundations.gd    # Engine 4.7.2, autoloads, signals, RNG, clock, buses, lit scene & addons (`54` assertions)
│   ├── test_stage1_fp_core.gd        # 8 FP states, stamina/breath, 7 surfaces + Foley, slopes, anti-clip & HUD (`78` assertions)
│   ├── test_stage2_world_terrain.gd  # 4×4km Terrain3D, 9 biomes, splats, water, foliage LODs, streaming & GPS map (`61` assertions)
│   ├── test_stage3_wildlife_ai.gd    # Multi-modal perception + LOS/wind/trust, LimboHSM/BT, anti-loop, boids & streaming (`69` assertions)
│   ├── test_stage4_photography.gd    # Thin-lens optics, pixel WB/EV/DoF/motion/ISO proofs, 0–100 evaluator + tips, gallery & 20 Stage 4 assets (`60` assertions)
│   ├── test_stage5_progression.gd    # Rigged `.glb` species, Field Guide, contracts, gear/blind/calls, `v0→v1` & `.bak` recovery (`125` assertions)
│   ├── test_stage6_immersion.gd      # All 18 rigged species + SVGs, 24h sky/8 HDRIs/4 LUTs, 6 weathers + thunder, Gerstner/rain water, foliage wind & 3D audio
│   ├── test_stage7_visual_pass.gd    # Stage 7 species GLBs, photoreal flora slots, POI dressing, clue decals, R5/24-105 viewmodel, Safari Cruiser travel/hide/scope & save
│   ├── test_playtest_interactions.gd # Playtest sprint phase 1: E interact, tower climb, benches, backpack, flashlight, telescopes, cabin, boardwalk & blinds
│   ├── test_playtest_vehicle_wildlife.gd # Playtest sprint phase 4: cruiser orientation/suspension/exits/cameras/audio, gait tuning, slope align, feelers, water turn
│   ├── test_playtest_photo_gear.gd   # Playtest sprint phase 3: call audio, WB on N, capture chain/far plane, full-res gallery, live FOV, arms, reticles
│   ├── test_playtest_environment.gd  # Playtest sprint phase 2: horizon ridges, render budgets, continuous sky/sun/LUT, night floor, eased fog, foliage LODs, ambient cross-fade
│   ├── test_release_hardening.gd     # 0.10.1: RD-failure logger, safe-renderer override/restart args, headless no-switch, trace log, renderer setting, foliage tangents
│   └── test_stage8_content.gd        # Catalogs, secrets in world, driving rules, rig states, settings, save summaries, front-end screens, pause/Esc, fieldcraft → perception, save/restore
│
├── scripts/                          # Deterministic build, test, hook & asset-hygiene tooling
│   ├── ensure_godot.sh               # Resolves/verifies pinned Godot 4.7.2-stable binary in `.cache/godot/`
│   ├── run_tests.sh                  # Runs GDScript linter + headless import + smoke boot + unit tests
│   ├── install_hooks.sh              # Wires `.githooks/pre-commit` (`karpathy-coder` + `wf-godot-conventions`)
│   ├── purge_excluded_assets.sh      # Purges audited Batch 1/2 excluded archives post-merge
│   └── release/                      # Release gates: version/preset check, expected-files manifests + checker, smoke-log analyser, rendered Xvfb smoke, Safe Mode launchers
│
├── .skills/                          # Installed agent skills + custom `wf-godot-conventions` skill
└── .github/workflows/                # ci.yml (headless tests + release-config check), release.yml (export, smoke, manifest, publish)
```

---

## 3. Cross-System Communication Rules

1. **No horizontal coupling:** `player/`, `world/`, `wildlife/`, `photography/`, `progression/`, `ui/`, `audio/`, and `save/` never `preload()` or `load()` scripts from one another.
2. **EventBus + Data Resources:** Cross-domain events flow through typed signals on `Signals` (`res://core/signals.gd`); shared schemas live as `Resource` classes in `res://data/`.
3. **Enforced automatically:** `.skills/wf-godot-conventions/scripts/check_gdscript_conventions.py` runs in `.githooks/pre-commit` and `./scripts/run_tests.sh`.
