# WILD FRAME — Stage 1 Completion Report: First-Person Core & Movement

**Date:** 2026-12-05  
**Branch:** `arena/77fe31a4-wild-frame-02`  
**Stage:** Stage 1 — First-Person Core & Movement (`PLAN.md` §3, §9, §10, §13, §18, §23)  
**Status:** Verified Green — Awaiting Human-Gate Review & Stage 2 Authorization

---

## 1. Objectives & What Was Built

1. **8-State First-Person Controller (`res://player/`, `res://data/movement/`):**
   - `PlayerStateMachine` (`player/player_state_machine.gd`): deterministic transitions across all 8 required states — **`idle`**, **`walk`** (`4.2 m/s`), **`sprint`** (`6.8 m/s`), **`crouch`** (`2.05 m/s`), **`careful`** (`1.65 m/s`), **`air`**, **`photo`** (`1.85 m/s`), and **`binoculars`** (`2.15 m/s`) — backed by tunable `PlayerMovementConfig` (`data/movement/default_movement_config.tres`).
   - `PlayerController` (`player/player_controller.gd` + `player/player.tscn`): smooth ground/air acceleration, terrain-aware uphill speed scaling up to `max_slope_deg = 42°` (`floor_stop_on_slope = true`), steep cliff climb rejection (`> 42°`), 5-ray ceiling headroom lock preventing uncrouch clipping inside low overhangs, and kinematic arc **mantling** (`0.38 m – 1.25 m` ledges with top-headroom verification).

2. **Stamina, Breath-Hold Steadiness & Accessibility (`player/player_stamina_breath.gd`, `core/app_config.gd`):**
   - Sprint stamina (`100` max, `18/s` drain) with exhaustion hysteresis (`is_exhausted` triggers at `0.0`, drops player cleanly to `walk`, and requires recovery to `25.0` before sprinting resumes).
   - **Hold-breath steadiness (`[Alt]` / `hold_breath`):** up to `4.0 s` while aiming camera or binoculars, damping organic 2-harmonic Lissajous breathing sway by **82%** (`0.18×`) before auto-releasing cleanly.
   - Comfort & accessibility flags (`PLAN.md` §18): `AppConfig.base_fov_deg` clamped to `[55°, 95°]` (runtime zoom `[18°, 95°]`), `head_bob_enabled`, `stamina_enabled`, and `reduced_motion`.

3. **Ecological Noise Model, 7-Surface Detection, Decals & Spatial Foley (`player/player_surface_noise.gd`, `data/surfaces/`, `audio/player_foley_controller.gd`):**
   - `SurfaceCatalog` & `SurfaceAcousticProfile` model all **7 canonical reserve substrates**: `grass`, `leaves`, `gravel`, `rock`, `mud`, `water_shallow` (via `Area3D` wading sensor on `LAYER_WATER`), and `wood`.
   - Encodes real ecological acoustics (`PLAN.md` §3.1): crouch-walking through shallow stream water is near-silent (`~0.05`), walking on meadow grass is moderate (`~0.36`), and sprinting across dry leaf litter emits high wildlife-alert loudness (`~1.17` via `Signals.noise_emitted`).
   - Places pooled subtle footprint decals (`16`-slot zero-GC ring buffer aligned to ground normals) on soft substrates (`grass`, `leaves`, `mud`, `water_shallow`).
   - `PlayerFoleyController` (`audio/player_foley_controller.gd`) routes 4 spatial `AudioStreamPlayer3D` voices to the **`Equipment`** bus (`SFX` sub-bus, never `Master`), slicing random `0.40 s` single steps with `0.94–1.06` pitch variation across the 7 imported Mono `48 kHz` `16-bit PCM` `.wav` banks plus strap rustle, binoculars focus, tripod latch, and breath-hold `.wav` cues.

4. **Camera Rig, Wall-Safe Peek Lean, Equipment Socket & Context Interaction (`player/player_camera_rig.gd`, `player/player_equipment_rig.gd`, `player/player_interactor.gd`, `world/props/interactable_prop.gd`):**
   - `PlayerCameraRig`: crouch eye-height smoothing (`1.64 m <-> 1.00 m`), speed-scaled head-bob (automatically suppressed when raising optics or via `head_bob_enabled`), spring landing dip, strafe look-ahead roll, wall-raycast-clamped peek lean (`[Q]`/`[Z]`, `0.26 m` safety margin so camera never clips into trunks/walls), and `PhantomCameraHost`.
   - `PlayerEquipmentRig`: shared forward equipment socket (`camera` vs `binoculars`) with under-damped spring transition (`~2%` weighted overshoot settle, `FOV 68° -> 38°` camera stub / `20°` binoculars) plus grounded deployable **tripod** (`[T]`, eliminates handheld sway and auto-packs if player walks `> 1.15 m` away).
   - `PlayerInteractor` + `InteractableProp`: `2.6 m` eye-line raycast on `LAYER_INTERACTABLE` driving `[E]` context prompts and `Signals.interaction_performed`.

5. **Quiet-Chrome HUD (`ui/theme/wf_theme.tres`, `ui/hud/player_hud.tscn` — `unslop` Craft Pass):**
   - Adapted using `unslop` principles (*CC-BY-4.0: Damir Sokolovsky / @heydamir*):
     - **Product:** Field HUD for a first-person wildlife photographer tracking animals across a temperate reserve.
     - **Character:** `calm, optical, exact`
     - **World:** Anodized magnesium camera bodies, matte glass, damp pine needles (`#111412` -> `#1B201E` neutral ramp, `9%` hairline borders, `#D69A43` single optical amber accent).
     - **Moments:** Etched thin optical framing guide and tabular lens/binocular readout (`105 mm · f/4.0 · 1/1000 s · ISO 400`) appearing only when optics raise over the living scene.
     - **Signature:** `4 px` hair-bars (`Stamina`, `Noise`, `Steady`) on a strict `4 px` spacing grid (`8 / 12 / 24 px`), sentence-case status (`Walking · Meadow grass`), neutral `[E]` keycap, zero emojis, zero glows, zero gradients.

6. **Stage 1 Proving Ground (`core/bootstrap/stage1_test_arena.tscn`):**
   - `80m × 80m` lit AgX outdoor arena assembling all 7 surface strips, `18°` & `32°` walkable ramps, `52°` impassable cliff face, `1.34 m` crouch overhang tunnel, `0.72 m` mantleable ledge, `1.90 m` high wall, lean-clip pillar, CC0 Kenney `.glb` nature props, and interactive `TrailInfoBoard`.

---

## 2. Bugs Caught & Resolved During Live Godot `4.7.2-stable` Verification

1. **Flat-Floor `velocity.y == 0` Contact Alternation (`player/player_controller.gd`):** Initial `elif velocity.y < 0.0` skipped downward floor stickiness on frames immediately after `move_and_slide()` zeroed `velocity.y` on flat ground, causing `is_on_floor()` to alternate `true/false` every other tick. Fixed to `elif velocity.y <= 0.0: velocity.y = -0.50` — continuous 100% floor lock.
2. **Stamina `1.0` Micro-Stutter Threshold (`player/player_stamina_breath.gd`):** `can_sprint()` checked `current_stamina > 1.0` while exhaustion triggered at `<= 0.05`, causing sprint to drop at `1.0` before setting `is_exhausted`. Aligned `can_sprint()` to `current_stamina > 0.0` so sprint drains smoothly to `0.0` and latches `is_exhausted` cleanly until `25.0`.
3. **Zero-Leak `ObjectDB` & `AudioServer` Teardown (`data/surfaces/surface_catalog.gd`, `audio/player_foley_controller.gd`):** Replaced static `Resource` instances in `SurfaceCatalog` with pure value dictionaries and added explicit voice stop/stream release in `PlayerFoleyController._exit_tree()`, eliminating all `ObjectDB` / `AudioStreamPlaybackWAV` exit warnings (`stderr` is completely empty).

---

## 3. Verification Evidence

Ran `./scripts/run_tests.sh` under **Godot `4.7.2-stable`** (`exit_code: 0`, **`stderr` completely empty — 0 errors, 0 warnings, 0 leaks**):

```text
[1/4] Checking GDScript conventions...
[OK] GDScript conventions verified (22 project .gd file(s), 0 violations).
[2/4] Using Godot binary: 4.7.2.stable.custom_build
... [ DONE ] first_scan_filesystem / loading_editor_layout
[3/4] Running headless main scene smoke test...
Godot Engine v4.7.2.stable.custom_build - https://godotengine.org
[Stage1TestArena] First-person arena booted cleanly under Godot 4.7.2-stable (custom_build).
[4/4] Running headless unit & addon verification suite...
=== WILD FRAME Headless Test Runner ===
Engine: Godot 4.7.2-stable (custom_build) (headless)
-- Running res://tests/test_stage0_foundations.gd
-- Running res://tests/test_stage1_fp_core.gd

[PASSED] All 132 assertion(s) across 2 suite(s) succeeded.
```

---

## 4. Known Limitations (Honest Scope Accounting)

1. **Blockout Equipment Geometry:** Camera, telephoto barrel, binoculars, and deployed tripod use stylized-PBR procedural blockout meshes in Stage 1; custom Blender 5.3 rigged arms & hero equipment models are scheduled for Stage 7 (`PLAN.md` §8.2, §13).
2. **Surface Sampling Hook for `Terrain3D`:** `PlayerSurfaceNoise` currently resolves `surface_id` from collider metadata + `LAYER_WATER` `Area3D` overlaps; Stage 2 adds splat-weight sampling directly from the live `Terrain3D` storage map alongside prop metadata.
3. **Headless Container Display:** Interactive visual viewport inspection requires a local GPU/workstation display; all movement kinematics, raycasts, slopes, anti-clipping guards, audio routing, and HUD state transitions are verified deterministically via multi-frame `PhysicsServer3D` simulation (`test_stage1_fp_core.gd`).

---

## 5. Stage 1 Acceptance Checklist (`PLAN.md` §23)

- [x] **State-machine controller** (`Idle`, `Walk`, `Sprint`, `Crouch`, `Careful`, `Air`, `Photo`, `Binoculars`) verified across all 8 states (`test_stage1_fp_core.gd`).
- [x] **Terrain-aware slopes (`<= 42°` climb + slope-hold, `52°` cliff rejection), head-bob (suppressed in optics), stamina & `~4s` breath-hold steadiness** verified, plus ceiling-crouch, mantle (`0.72 m`), and wall-lean anti-clipping guards.
- [x] **Noise model emits ecologically scaled values** (`crouch in stream < walk on grass < sprint in dry leaves`) via `Signals.noise_emitted`.
- [x] **Footsteps vary across all 7 surface materials** (`grass`, `leaves`, `gravel`, `rock`, `mud`, `water_shallow`, `wood`) using the 7 Mono `48 kHz` `.wav` banks on the `Equipment` bus + soft-ground footprint decals.
- [x] **Equipment raise/lower** (`camera`, `binoculars` shared socket with weighted spring overshoot + deployable `tripod`) & **context interaction** (`[E]` on `TrailInfoBoard`) verified.
- [x] **HUD theme (`wf_theme.tres` + `PlayerHud`)** implemented with quiet chrome and `unslop` principles (CC-BY-4.0 attribution preserved).

---

## 6. Pre-Stage 2 Pending Asset Reminder (4B Schedule Check)

Before starting **Stage 2 — Large World & Terrain (`PLAN.md` §13 & §23: Terrain3D heightmap + 8 biome masks, vegetation + LODs + impostors, lakes/rivers water shader, POIs, region streaming manager, GPS map skeleton)**:

1. **Already Ready in Repository (No Upload Needed to Start Stage 2 Core Terrain/Water/Streaming):**
   - All **8/8 4K HDRIs**, **15 seamless CC0/Fab 2K–4K PBR terrain/bark textures**, **Kenney Nature Kit (`329` `.glb`s)**, **English Oaks (`3_english_oak_set_quercus_robur_updated.glb`)**, **Nordic Cliff (`huge_nordic_coastal_cliff_vefkehbva_high.glb`)**, **Namaqualand Stones**, **Shrub 04**, and **Megascans rocks/ferns/deadfall** are already audited and present.
2. **Optional / Upcoming 4B Assets to Provide Now if Desired (Otherwise Cleanly Greyboxed Until Stage 4 / Stage 7):**
   - **GPS Map & HUD Line Icons (`SVG`, 1.5–2 px stroke, `Lucide`/`Tabler` MIT/ISC):** compass/player arrow, POI markers (camp, observation tower, blind, overlook), and viewfinder icons (needed in Stage 2 GPS skeleton / mandatory by Stage 4 Viewfinder).
   - **UI & Telemetry Fonts (`.ttf`/`.otf`, `OFL`):** `Inter` or `Source Sans 3` (UI labels) + `JetBrains Mono` (coordinates & camera telemetry — optional in Stage 2, mandatory by Stage 4).
   - **Architectural POI Props (`.glb`, optional early upload; planned for Stage 7):** Ranger Camp cabin, Observation Tower, Lakeshore Blind, Timber Boardwalk (Stage 2 can use clean modular greybox structures until Stage 7).
