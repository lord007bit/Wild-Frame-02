# WILD FRAME — Stage 4 Completion Report (`0.5.0-stage4`)

**Stage:** Stage 4 — Photography System (The Core) (`PLAN.md` §§5, 13, 21.1–21.3, 23)  
**Engine & Addons:** Godot `4.7.2-stable` (`Forward+`), `Terrain3D v1.1.0-stable`, `LimboAI v1.8.1`, `Phantom Camera v0.12.1.1`  
**Branch:** `arena/77fe31a4-wild-frame-02`  
**Verification Verdict:** **PASS (`322 / 322` headless assertions across 5 suites, `64` `.gd` files with `0` convention violations, `0` warnings, `0` errors, `0` RID/Object leaks)**

---

## 1. Stage 4 Acceptance Criteria Matrix (`PLAN.md` §13 Stage 4 & §21)

| # | `PLAN.md` Stage 4 Requirement | Implementation | Headless Verification Evidence |
| :- | :--- | :--- | :--- |
| **1** | **Data-driven camera & lens optical model (`CameraSpec` / `CameraCatalog`: full-frame FOV, EV100 exposure triangle, thin-lens DoF CoC, motion blur, ISO Gaussian grain, Kelvin white balance, AF-S/AF-C/MF, IS, burst)** | `data/photography/{camera_spec,camera_catalog,photo_subject_info,photo_record}.gd`, `photography/optics/camera_optics_math.gd`, and `photography/camera_system.gd` (`Harrier M1` `36×24 mm` body + `100–400mm f/4.5–5.6` zoom & `600mm f/4` prime). | Verified exact `vFOV = 2·atan(24/(2·f))` (`13.69°` at `100 mm`, `2.29°` at `600 mm`), variable aperture ramp (`f/4.5 → f/5.6`), thin-lens `CoC`, EV100 exposure stops, Tanner-Helland Kelvin RGB gains, AF-S/AF-C/MF focus locking, IS + tripod + breath-hold stabilization, and 3-frame burst capture. |
| **2** | **Capture pipeline (`SubViewport → Image` + live viewfinder) with §21.2 ordered post-processing chain emitting `PhotoRecord` + EXIF + thumbnail + subject record** | `photography/pipeline/{scene_frame_synthesizer,optical_post_processor}.gd`, `photography/shaders/viewfinder_post.gdshader`, and `photography/storage/photo_gallery_store.gd`. | Scripted pixel-level assertions prove captured `Image` pixels materially change across **White Balance** (`7500K` vs `3200K` R/B ratio), **Exposure** (`+2 EV` vs `-2 EV` luminance & clipping), **Focus** (`30 m` sharp vs `4 m` misfocused edge gradient), **Aperture DoF** (`f/4` bokeh vs `f/16` deep DoF), **Shutter Motion Blur** (`1/2000 s` freeze vs `1/15 s` smear), and **ISO Grain** (`ISO 12800 > 4× ISO 100` sky noise). |
| **3** | **Quiet-chrome `CameraViewfinderHud` + `PhotoGalleryPanel` + 20 integrated Stage 4 3D/SVG/WAV assets** | `ui/camera/camera_viewfinder_hud.{tscn,gd}`, `ui/gallery/photo_gallery_panel.{tscn,gd}`, `player/player_equipment_rig.gd`, `world/pois/poi_builder.gd`, and `audio/player_foley_controller.gd`. | Verified all `9` `#FFFFFF` SVGs (`ui/icons/camera/`), `6` PBR `.glb` models (`28.09 MB → 15.18 MB`), and `5` `48 kHz` camera `.wav`s load with `0` warnings; raising `Harrier M1` activates viewfinder, plays shutter/AF/zoom/dial Foley, and persists PNG + `160×90` thumb + atomic `gallery_index.json` (with favorite/delete round-trip). |
| **4** | **`PhotoEvaluator` (`0–100` score, `1–5` stars, Bronze..Diamond badge & specific actionable teaching tips)** | `photography/evaluation/photo_evaluator.gd` (`focus /20 + sharpness /25 + exposure /15 + composition /20 + subject /20 - disturbance_penalty`). | Verified golden-hour `600mm f/4` rule-of-thirds portrait earns `>= 78` (`Gold`/`Diamond`, `4–5 ★`), while misfocus (`>20 pt` drop), slow-shutter motion blur, high-ISO grain, spooked wildlife (`>= 14 pt` disturbance penalty), and rock occlusion (`<= 42 pt` cap) emit exact diagnostic fieldcraft tips. |

---

## 2. Integrated Stage 4 User-Uploaded Assets (`b9d343f`) & DSP Foley

1. **6 PBR 3D Equipment & Landmark Models (`28.09 MB → 15.18 MB`, `-46%`, `<=1024px` Lanczos PBR textures):**
   - `res://player/models/harrier_m1_camera_body.glb` (`4.73 MB`, normalized `0.10×` to `17.8 cm` full-frame body width in `PlayerEquipmentRig`).
   - `res://player/models/lens_100_400mm.glb` (`2.19 MB`, `1:1` flange-mounted zoom barrel; swaps live on `[L]`).
   - `res://player/models/lens_600mm_f4.glb` (`0.93 MB`, `1:1` super-telephoto prime barrel; swaps live on `[L]`).
   - `res://player/models/binoculars_10x42.glb` (`0.73 MB`, mounted on `[B]` binoculars viewmodel socket).
   - `res://player/models/tripod.glb` (`3.81 MB`, `1.48 m` carbon-fiber tripod planted in world space on `[T]`).
   - `res://world/landmarks/photographer_backpack.glb` (`2.79 MB`, placed on the `ranger_camp` cabin porch in `PoiBuilder`).
2. **9 Viewfinder & Rating Badge Vector Icons (`res://ui/icons/camera/*.svg`):**
   - `hud_af_brackets.svg`, `hud_battery.svg`, `hud_histogram.svg`, `hud_metering_mode.svg`, `hud_sd_card.svg`, `badge_bronze.svg`, `badge_silver.svg`, `badge_gold.svg`, `badge_diamond.svg` — normalized from `stroke="currentColor"` to `#FFFFFF` so Godot `4.7.2` `thorvg` rasterizes crisp tintable white strokes/fills.
3. **5 Mechanical Camera Foley Sounds (`48 kHz` Mono `16-bit PCM` `.wav` in `res://audio/sfx/equipment/`):**
   - `camera_shutter_single_mono_48k.wav`, `camera_shutter_burst_mono_48k.wav`, `camera_autofocus_motor_normalized_mono_48k.wav`, `camera_command_dial_clicks_mono_48k.wav`, and `camera_zoom_lens_servo_mono_48k.wav` wired in `PlayerFoleyController` via `Signals.camera_*` and emitting acoustic `Signals.noise_emitted` into the Stage 3 wildlife perception loop.

---

## 3. Architecture & Domain Isolation Highlights

- **Strict Zero-Coupling Domain Boundaries (`wf-godot-conventions`):**
  - `photography/` imports **zero** scripts from `player/`, `world/`, `wildlife/`, `ui/`, or `audio/`.
  - `CameraSystem` discovers `LAYER_PHOTO_SUBJECT` colliders via 3D physics/scene queries, reads `SpeciesResource` (`data/wildlife/`), and communicates with `PlayerEquipmentRig`, `PlayerFoleyController`, `CameraViewfinderHud`, and `PhotoGalleryPanel` exclusively via `Signals` and `PhotoRecord` (`data/photography/`).
- **Dual Desktop-GPU + Deterministic Headless Capture Pipeline:**
  - On desktop `Forward+` GPU, `CameraSystem` binds `OpticalCaptureViewport` (`SubViewport`) to the active reserve `World3D` with `CameraAttributesPractical` optical DoF and `viewfinder_post.gdshader` live viewfinder grading.
  - Under `--headless` (`Dummy` renderer), `SceneFrameSynthesizer` projects live 3D camera frustum depth & `PhotoSubjectInfo` silhouettes directly into `OpticalPostProcessor`, executing the identical §21.2 optical chain (`WB → EV → thin-lens CoF DoF → directional motion/shake blur → ISO Gaussian grain → jitter`) so automated CI tests verify real pixel physics without a GPU display server.

---

## 4. Verification & Benchmark Log

Executed via `./scripts/run_tests.sh`:

```text
[1/4] Checking GDScript conventions...
[OK] GDScript conventions verified (64 project .gd file(s), 0 violations).
[2/4] Using Godot binary: 4.7.2.stable.custom_build
[3/4] Running headless main scene smoke test...
[Stage4PhotographyMain] 4x4 km reserve + wildlife AI + photography optics booted cleanly under Godot 4.7.2-stable (custom_build).
[4/4] Running headless unit & addon verification suite...
=== WILD FRAME Headless Test Runner ===
Engine: Godot 4.7.2-stable (custom_build) (headless)
-- Running res://tests/test_stage0_foundations.gd
-- Running res://tests/test_stage1_fp_core.gd
-- Running res://tests/test_stage2_world_terrain.gd
-- Running res://tests/test_stage3_wildlife_ai.gd
  [Perf] WildlifeSpawnManager (68 active agents): 0.329 ms / physics frame
-- Running res://tests/test_stage4_photography.gd
  [Perf] CameraSystem capture + post-FX + evaluator + disk save: 346.87 ms / frame

[PASSED] All 322 assertion(s) across 5 suite(s) succeeded.
```

- **Assertion Breakdown:** Stage 0 (`54`) + Stage 1 (`78`) + Stage 2 (`61`) + Stage 3 (`69`) + Stage 4 (`60`) = **`322 / 322` passed**.
- **Stderr / Leaks:** `0` script errors, `0` engine/GLTF warnings, `0` orphaned nodes/RIDs at exit.

---

## 5. Pre-Stage 5 (`Progression & Gameplay Loop`) 4B Asset Readiness & Reminder

Per your standing **Pre-Stage 4B Asset Reminder** rule (`ASSET_AUDIT_REPORT.md` §7 mapped to canonical `PLAN.md` §13 **Stage 5 — Progression & Gameplay Loop: Field Guide, Photo Assignments, Gear Unlocks & Save/Load**):

### Already 100% Ready in Workspace (No Upload Required to Start Stage 5)
- **Rating Medals & Camera/Map Icons:** Bronze, Silver, Gold, and Diamond badges (`ui/icons/camera/badge_*.svg`) + map/POI icons (`ui/icons/map/*.svg`) are already integrated.
- **UI Body & Telemetry Fonts (`SIL OFL 1.1`):** `Inter-Regular.ttf`, `Inter-Medium.ttf`, and `JetBrainsMono-Regular.ttf` are already wired in `ui/theme/wf_theme.tres`.
- **Pack/Paper Foley Audio (`48 kHz` `.wav`):** `backpack_zipper_open_close_mono_48k.wav` and `paper_map_unfold_and_fold_mono_48k.wav` are already imported in `audio/sfx/equipment/`.

### Optional 4B Assets You May Provide Before Stage 5 (Or Let Us Use Clean Fallbacks)
1. **Naturalist Field Guide Serif Font (`.ttf` / `.otf`, `SIL OFL 1.1`):**
   - *Items:* `Lora` or `Newsreader` (`Regular` & `Italic`) for Field Guide species ecology prose and assignment notes (`assets_research.md` §6).
   - *Fallback if not uploaded:* Clean `Inter-Regular` / `Inter-Medium` typographic hierarchy already in `wf_theme.tres`.
2. **Subtle Field Guide & Progression UI SFX (`4–6` short `48 kHz` `.wav`s, `CC0` / `CC-BY`):**
   - *Items:* Soft journal page turn, tab switch, photo pin-to-guide, and species-discovery / assignment-complete chime (e.g., `Kenney UI Audio` CC0).
   - *Fallback if not uploaded:* Re-use subtle pitch-shaped `paper_map_unfold_and_fold` / `camera_command_dial_clicks` micro-slices on the `SFX` bus.
3. **Species Silhouette / Stamp Vector Icons (`.svg`):**
   - *Items:* Undiscovered species silhouettes (`roe_deer`, `red_fox`, `european_hare`, `grey_heron`) and completed-assignment stamp icon.
   - *Fallback if not uploaded:* Author crisp `1.75px` `#FFFFFF` monochrome SVGs in `ui/icons/guide/` matching `unslop` quiet-chrome rules.

---

## 6. Stage Gate — Awaiting Your Review & Authorization

**Stage 4 (`Photography System — The Core`) is complete and verified.**  
Per `PLAN.md` §13 & §23 and your explicit stage-gate instruction, work has **STOPPED** immediately upon Stage 4 completion. Please review `docs/STAGE_4_REPORT.md` (and `docs/STAGE_4_REPORT.review.html`) and let me know:
1. Any optical, UI, or scoring adjustments you would like on Stage 4;
2. Whether you wish to upload any optional Stage 5 Field Guide/UI assets first, or **authorize proceeding to Stage 5 — Progression & Gameplay Loop**.
