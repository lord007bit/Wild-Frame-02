# WILD FRAME — Living Codebase Map

**Stage Status:** Stage 4 — Photography System (`0.5.0-stage4`)  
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
│   ├── deterministic_rng.gd          # `DeterministicRng` autoload — seeded named RNG streams
│   ├── game_clock.gd                 # `GameClock` autoload — 24h clock, dawn/day/dusk/night phases, wind & weather state
│   ├── perf_monitor.gd               # `PerfMonitor` — FPS, frame-ms, draw-call, node-count & static-RAM sampler
│   └── bootstrap/
│       ├── main.tscn / main.gd       # Stage 0 empty lit scene (`MainBootstrap`)
│       ├── stage1_test_arena.tscn/.gd# Stage 1 80m×80m FP proving ground (7 surfaces, slopes, overhang, mantle, props)
│       ├── stage2_reserve_main.tscn/.gd # Stage 2 playable 4×4 km reserve scene (`Stage2ReserveMain`)
│       ├── stage3_wildlife_main.tscn/.gd # Stage 3 playable 4×4 km reserve + live wildlife AI (`Stage3WildlifeMain`)
│       └── stage4_photography_main.tscn/.gd # Stage 4 playable 4×4 km reserve + wildlife AI + Harrier M1 optics (`Stage4PhotographyMain`)
│
├── world/                            # Stage 2 4.096×4.096 km Terrain3D Reserve, Water, Foliage, POIs & Streaming
│   ├── reserve_world.tscn / .gd      # `ReserveWorld` — orchestrates Terrain3D, foliage, water, horizon & streaming
│   ├── terrain/reserve_terrain_generator.gd # `ReserveTerrainGenerator` — 16-region heightmap, 5-layer PBR splat & collision
│   ├── vegetation/reserve_vegetation_distributor.gd # `ReserveVegetationDistributor` — 5 `Terrain3DMeshAsset` slots + LOD2 impostors
│   ├── water/
│   │   ├── reserve_water.gdshader    # Depth-absorption, refraction, Fresnel, flow & shoreline foam spatial shader
│   │   └── reserve_water_system.gd   # `ReserveWaterSystem` — Mirror Lake, East River ribbon, SW Marsh & 3 wading `Area3D`s
│   ├── pois/poi_builder.gd           # `PoiBuilder` — instantiates 9 reserve POIs + grounded colliders + `InteractableProp`s
│   ├── streaming/region_streaming_manager.gd # `RegionStreamingManager` — 16×16 cell (`256m`) hysteresis streamer
│   ├── props/interactable_prop.gd    # `InteractableProp` (`LAYER_INTERACTABLE` trail boards, stations, blinds)
│   ├── landmarks/                    # Game-ready `.glb` landmarks (`ranger_camp_cabin`, `ranger_station_cabin`, `observation_tower`, `lakeshore_blind`, `timber_boardwalk`, `photographer_backpack`)
│   ├── foliage/                      # `english_oak_set` (`ALPHA_MASK`), `nordic_cliff`, pine/oak/shrub/reed/boulder `.glb`s
│   ├── textures/                     # 5 packed `512×512` `RGBA8` `Terrain3D` `Albedo+Height` & `Normal+Roughness` pairs
│   └── blockout_meshes/              # CC0 Kenney Nature Kit `.glb` greybox props
│
├── player/                           # Stage 1–2 First-Person Core & Terrain3D Splat Acoustics (`res://player/`)
│   ├── player.tscn                   # Assembled `CharacterBody3D` first-person rig
│   ├── player_controller.gd          # `PlayerController` — slopes (<=42°), ceiling crouch guard, kinematic mantle
│   ├── player_state_machine.gd       # `PlayerStateMachine` (`idle`, `walk`, `sprint`, `crouch`, `careful`, `air`, `photo`, `binoculars`)
│   ├── player_stamina_breath.gd      # `PlayerStaminaBreath` — sprint stamina hysteresis & ~4s breath-hold sway damping
│   ├── player_surface_noise.gd       # `PlayerSurfaceNoise` — 7-surface ray/water + live `Terrain3D` splat detector
│   ├── player_camera_rig.gd          # `PlayerCameraRig` — head-bob, landing dip, look-ahead, wall-safe lean & telephoto VFOV
│   ├── player_equipment_rig.gd       # `PlayerEquipmentRig` — weighted spring socket, 5 `.glb` viewmodels/tripod & live lens/FOV sync
│   ├── player_interactor.gd          # `PlayerInteractor` — 2.6m context-sensitive `RayCast3D`
│   └── models/                       # 5 optimized `.glb` gear models (`harrier_m1_camera_body`, `lens_100_400mm`, `lens_600mm_f4`, `binoculars_10x42`, `tripod`)
│
├── wildlife/                         # Stage 3 Wildlife AI Foundation (`res://wildlife/`)
│   ├── creature.gd                   # `Creature` (`LAYER_WILDLIFE | LAYER_PHOTO_SUBJECT`) — needs, perception, HSM, BT, boids & motion
│   ├── perception/wildlife_perception.gd # `WildlifePerception` — sight FOV/3D LOS raycast/stance/light/weather, noise, wind plume & trust memory
│   ├── ai/
│   │   ├── creature_alert_hsm.gd     # `CreatureAlertHsm` (`LimboHSM`) — `Calm → Curious → Suspicious → Alert → Flee` + herd alarm
│   │   ├── creature_bt_builder.gd    # `CreatureBtBuilder` — `LimboAI` `BTDynamicSelector` reactive preemption + ecological utility brain
│   │   └── tasks/                    # `BTCondAlertState`, `BTActFleeThreat`, `BTActVigilanceScan`, `BTActInvestigate`, `BTActEcologicalUtility`
│   ├── flocking/boids_steering.gd    # `BoidsSteering` — Reynolds separation, alignment & cohesion in XZ
│   ├── visuals/creature_rig_builder.gd # `CreatureRigBuilder` — articulated quadruped (`roe_deer`, `red_fox`, `european_hare`) & winged `grey_heron` PBR rigs
│   └── spawning/wildlife_spawn_manager.gd # `WildlifeSpawnManager` — biome-weighted 16×16 cell streamer, 3-tier AI LOD (`0.25 ms/frame`) & binocular ID
│
├── photography/                      # Stage 4 Photography System (`res://photography/`)
│   ├── camera_system.gd              # `CameraSystem` — full-frame Harrier M1 + 100-400mm & 600mm f/4, AF-S/AF-C/MF, IS, burst & SubViewport capture
│   ├── optics/camera_optics_math.gd  # `CameraOpticsMath` — thin-lens CoC, EV100 exposure triangle, Tanner-Helland WB, motion/shake blur & ISO sigma
│   ├── shaders/viewfinder_post.gdshader # `viewfinder_post.gdshader` — live viewfinder vignette, WB tint, EV gain & sensor grain
│   ├── pipeline/
│   │   ├── scene_frame_synthesizer.gd # `SceneFrameSynthesizer` — 3D frustum depth/subject mask + deterministic headless frame synthesis
│   │   └── optical_post_processor.gd # `OpticalPostProcessor` — §21.2 chain: WB → EV → DoF → motion/shake blur → ISO grain → jitter
│   ├── evaluation/photo_evaluator.gd # `PhotoEvaluator` — 0–100 score, 1–5 stars, Bronze..Diamond badge & actionable fieldcraft tips
│   └── storage/photo_gallery_store.gd # `PhotoGalleryStore` — PNG + 160×90 thumbnail + atomic `gallery_index.json` persistence
│
├── progression/                      # [Stage 5] Assignments, rewards, unlocks, Field Guide, tracking
├── ui/                               # `unslop`-crafted quiet chrome HUD, Viewfinder, Gallery & GPS map (CC-BY-4.0: @heydamir)
│   ├── theme/wf_theme.tres           # `Inter-Regular`/`Medium` + `JetBrainsMono-Regular` (`MonoLabel`), `#D69A43` accent
│   ├── fonts/                        # SIL OFL 1.1 `Inter-Regular.ttf`, `Inter-Medium.ttf`, `JetBrainsMono-Regular.ttf`
│   ├── icons/map/                    # 6 normalized monochrome 1.75px line SVGs (`camp`, `tower`, `blind`, `overlook`, `player_arrow`, `viewfinder`)
│   ├── icons/camera/                 # 9 normalized `#FFFFFF` SVGs (`hud_af_brackets`, `hud_battery`, `hud_histogram`, `hud_metering_mode`, `hud_sd_card`, `badge_*`)
│   ├── hud/player_hud.tscn / .gd     # `PlayerHud` — compass, stamina/noise hair-bars, binocular optics frame, `[E]` keycap
│   ├── camera/camera_viewfinder_hud.tscn/.gd # `CameraViewfinderHud` — rule-of-thirds, AF reticle, live histogram, EV bar & tabular EXIF strip
│   ├── gallery/photo_gallery_panel.tscn/.gd  # `PhotoGalleryPanel` (`[G]`) — thumbnail filmstrip, lightbox, badge/stars, EXIF, tips & favorite/delete
│   └── map/gps_map_panel.tscn / .gd  # `GpsMapPanel` (`[M]`) — 64×64 fog-of-war topographic map, POI pins & amber player arrow
│
├── audio/                            # Bus hierarchy & spatial 3D Foley controllers (`Equipment` bus)
│   ├── default_bus_layout.tres       # `Master` (limiter), `Music`, `Ambient`, `SFX` (`Wildlife`, `Equipment`), `Voice`
│   ├── player_foley_controller.gd    # `PlayerFoleyController` — 7 surface `.wav` slice voices + gear/breath + 5 camera mechanical voices
│   └── sfx/{footsteps,equipment}/    # 16 imported Mono `48 kHz` `16-bit PCM` `.wav` files
│
├── save/                             # [Stage 5] Versioned `save/v1` atomic persistence & schema migration
├── data/                             # Shared `Resource` & deterministic catalog definitions across domains
│   ├── movement/                     # `PlayerMovementConfig` (`.gd` + `default_movement_config.tres`)
│   ├── surfaces/                     # `SurfaceAcousticProfile` & `SurfaceCatalog` (7 ecological surface specs)
│   ├── world/                        # `ReserveLayout` (`4096m` relief, 9 biomes, trails) & `PoiCatalog` (9 POIs)
│   ├── wildlife/                     # `SpeciesResource` & `SpeciesCatalog` (`roe_deer`, `red_fox`, `european_hare`, `grey_heron`)
│   └── photography/                  # `CameraSpec`, `CameraCatalog`, `PhotoSubjectInfo`, and `PhotoRecord` (`Resource` + EXIF dict)
│
├── addons/                           # Pinned third-party Godot 4.7.2 addons
│   ├── terrain_3d/                   # TokisanGames/Terrain3D v1.1.0-stable (MIT)
│   ├── limboai/                      # limbonaut/limboai v1.8.1 (MIT)
│   └── phantom_camera/               # ramokz/phantom-camera v0.12.1.1 (MIT)
│
├── tests/                            # Headless GDScript test runner & per-stage suites
│   ├── run_tests.gd                  # Async-capable `SceneTree` headless runner (exits non-zero on any failure)
│   ├── test_stage0_foundations.gd    # Engine 4.7.2, autoloads, signals, RNG, clock, buses, lit scene & addons (`54` assertions)
│   ├── test_stage1_fp_core.gd        # 8 FP states, stamina/breath, 7 surfaces + Foley, slopes, anti-clip & HUD (`78` assertions)
│   ├── test_stage2_world_terrain.gd  # 4×4km Terrain3D, 9 biomes, splats, water, foliage LODs, streaming & GPS map (`61` assertions)
│   ├── test_stage3_wildlife_ai.gd    # 4 species, multi-modal perception + LOS/wind/trust, LimboHSM/BT, anti-loop, boids & streaming (`69` assertions)
│   └── test_stage4_photography.gd    # Thin-lens optics, pixel WB/EV/DoF/motion/ISO proofs, 0–100 evaluator + tips, gallery & 20 Stage 4 assets (`60` assertions)
│
├── scripts/                          # Deterministic build, test, hook & asset-hygiene tooling
│   ├── ensure_godot.sh               # Resolves/verifies pinned Godot 4.7.2-stable binary in `.cache/godot/`
│   ├── run_tests.sh                  # Runs GDScript linter + headless import + smoke boot + unit tests
│   ├── install_hooks.sh              # Wires `.githooks/pre-commit` (`karpathy-coder` + `wf-godot-conventions`)
│   └── purge_excluded_assets.sh      # Purges audited Batch 1/2 excluded archives post-merge
│
├── .skills/                          # Installed agent skills + custom `wf-godot-conventions` skill
└── .github/workflows/ci.yml          # Headless CI pipeline on Godot 4.7.2-stable
```

---

## 3. Cross-System Communication Rules

1. **No horizontal coupling:** `player/`, `world/`, `wildlife/`, `photography/`, `progression/`, `ui/`, `audio/`, and `save/` never `preload()` or `load()` scripts from one another.
2. **EventBus + Data Resources:** Cross-domain events flow through typed signals on `Signals` (`res://core/signals.gd`); shared schemas live as `Resource` classes in `res://data/`.
3. **Enforced automatically:** `.skills/wf-godot-conventions/scripts/check_gdscript_conventions.py` runs in `.githooks/pre-commit` and `./scripts/run_tests.sh`.
