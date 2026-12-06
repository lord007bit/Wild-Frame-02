# WILD FRAME — Stage 3 Completion Report (`0.4.0-stage3`)

**Stage:** Stage 3 — Wildlife AI Foundation (`PLAN.md` §4, §8.3, §13, §20, §22, §23)  
**Engine & Addons:** Godot `4.7.2-stable` (`Forward+`), `LimboAI v1.8.1`, `Terrain3D v1.1.0-stable`, `Phantom Camera v0.12.1.1`  
**Branch:** `arena/77fe31a4-wild-frame-02`  
**Verification Verdict:** **PASS (`262 / 262` headless assertions, `50` `.gd` files with `0` convention violations, `0` warnings, `0` errors, `0` RID/Object leaks, `0.248 ms/frame` for `68` active wildlife agents)**

---

## 1. Stage 3 Acceptance Criteria Matrix (`PLAN.md` §13 Stage 3)

| # | `PLAN.md` Stage 3 Requirement | Implementation | Headless Verification Evidence |
| :- | :--- | :--- | :--- |
| **1** | **Data-driven `SpeciesResource` + `Creature` + `LimboAI` BT/HSM (`Calm → Curious → Suspicious → Alert → Flee`)** | `data/wildlife/{species_resource,species_catalog}.gd`, `wildlife/creature.gd`, `wildlife/ai/creature_alert_hsm.gd` (`LimboHSM`), `wildlife/ai/creature_bt_builder.gd` (`BehaviorTree` + `BTPlayer`), and `wildlife/ai/tasks/*.gd` (`BTCondAlertState`, `BTActFleeThreat`, `BTActVigilanceScan`, `BTActInvestigate`, `BTActEcologicalUtility`). | Verified full 5-state escalation (`Calm → Curious → Suspicious → Alert → Flee`), `Signals.wildlife_alerted` emission, `BTDynamicSelector` preemption, and post-flee cooldown de-escalation back to `Calm`. |
| **2** | **Multi-modal perception (`sight` FOV/range/LOS/player stance & speed, `sound` via `Signals.noise_emitted`, `wind/smell`, approach direction, `trust_score`)** | `wildlife/perception/wildlife_perception.gd` + `GameClock` wind/weather state (`core/game_clock.gd`) + `Signals.wind_changed` (`core/signals.gd`). | Verified sprint vs crouch (`>3×` sight delta), blind-spot FOV rejection, 3D physics raycast cover occlusion (`LAYER_TERRAIN \| LAYER_ENVIRONMENT_STATIC`), night/fog sight reduction, rain acoustic masking, upwind vs downwind scent plume, and `trust_score` habituation/spook memory. |
| **3** | **4 flagship testbed species (`roe_deer`, `red_fox`, `european_hare`, `grey_heron`) with ecological & reactive behaviors** | `SpeciesCatalog` + `CreatureRigBuilder` (`wildlife/visuals/creature_rig_builder.gd`) articulated PBR quadrupeds & winged heron on `LAYER_WILDLIFE \| LAYER_PHOTO_SUBJECT`. | Verified **Roe Deer** grazing/herding + alarm propagation, **Red Fox** nocturnal stalking + curious investigation approach, **European Hare** zig-zag jinking bolt evasion, and **Grey Heron** wetland fish-stalking + airborne flight takeoff. |
| **4** | **Day/night circadian activity curves, Reynolds boids herding/flocking & biome-aware `WildlifeSpawnManager`** | `wildlife/flocking/boids_steering.gd` (`BoidsSteering`), `wildlife/spawning/wildlife_spawn_manager.gd` (`16×16` cell streamer + 3-tier AI LOD + binocular `Signals.wildlife_observed`), and `core/bootstrap/stage3_wildlife_main.{tscn,gd}`. | Verified circadian curves across `dawn`/`day`/`dusk`/`night`, Reynolds separation/alignment/cohesion, conspecific herd alarm propagation, wetland-weighted heron spawning, hysteresis cell despawning, binocular identification on `PlayerHud`, and **`0.248 ms / physics frame`** for `68` active agents. |
| **5** | **Absence of fixed repetitive behavior loops** | `Creature.compute_ecological_utility_scores()` combines physiological drives (`hunger`, `thirst`, `fatigue`), circadian phase multipliers, social mate presence, seeded jitter, and 2-step recency cooldown penalties (`-0.34` / `-0.16`). | Simulated all 4 species across full `dawn → day → dusk → night` cycles (`440` AI ticks/species) and verified `>= 3` distinct ecological behaviors per species with **zero fixed `A-B-A-B-A-B` repetitive loops**. |

---

## 2. Architecture & Domain Isolation Highlights

1. **Strict Zero-Coupling Domain Boundaries (`wf-godot-conventions`):**
   - `wildlife/` imports **zero** scripts from `player/`, `world/`, `ui/`, `audio/`, or `photography/`.
   - Cross-domain interactions occur strictly via `Signals` (`player_heading_changed`, `player_state_changed`, `noise_emitted`, `equipment_changed`, `wildlife_alerted`, `wildlife_observed`), `GameClock`, `ReserveLayout` (`data/`), and the `&"terrain_3d_provider"` scene group.
   - Verified automatically across all `50` project `.gd` files (`0` violations).
2. **Verified `LimboAI v1.8.1` GDExtension Runtime Integration:**
   - `CreatureAlertHsm` subclasses `LimboHSM` (`MANUAL` tick mode) with `5` named `LimboState` children and hysteresis de-escalation + `3.2 s` flee commitment so animals never flicker between states.
   - `CreatureBtBuilder` constructs a live `BehaviorTree` rooted in `BTDynamicSelector`: reactive branches (`FleeBranch` > `AlertVigilanceBranch` > `InvestigateBranch`) preempt `EcologicalUtilityBrain` the instant Blackboard `&"alert_state"` escalates.
   - Caught and fixed two subtle `LimboAI` C++ runtime requirements during headless testing:
     1. Calling `bt_player.set_scene_root_hint(self)` before `add_child(bt_player)` when instantiating `BTPlayer` procedurally (`owner == null`).
     2. Marking `BTCondAlertState.allowed_states` with `@export` (`PROPERTY_USAGE_STORAGE`) so `BehaviorTree::instantiate()` clones task configuration onto runtime `BTTask` instances.
3. **Stage 4 Photography Readiness (`LAYER_PHOTO_SUBJECT`):**
   - Every `Creature` registers on `AppConfig.LAYER_WILDLIFE | AppConfig.LAYER_PHOTO_SUBJECT` with a proportional `CapsuleShape3D` (`SubjectCapsule`), `&"species_id"` metadata, `current_behavior_tag`, and `alert_hsm.current_alert_id` ready for Stage 4's camera autofocus raycast, framing box, pose/behavior multiplier, and EXIF sidecar evaluator.

---

## 3. Verification & Benchmark Log

Executed via `./scripts/run_tests.sh`:

```text
[1/4] Checking GDScript conventions...
[OK] GDScript conventions verified (50 project .gd file(s), 0 violations).
[2/4] Using Godot binary: 4.7.2.stable.custom_build
[3/4] Running headless main scene smoke test...
[Stage3WildlifeMain] 4x4 km reserve + wildlife AI booted cleanly under Godot 4.7.2-stable (custom_build).
[4/4] Running headless unit & addon verification suite...
=== WILD FRAME Headless Test Runner ===
Engine: Godot 4.7.2-stable (custom_build) (headless)
-- Running res://tests/test_stage0_foundations.gd
-- Running res://tests/test_stage1_fp_core.gd
-- Running res://tests/test_stage2_world_terrain.gd
-- Running res://tests/test_stage3_wildlife_ai.gd
  [Perf] WildlifeSpawnManager (68 active agents): 0.248 ms / physics frame

[PASSED] All 262 assertion(s) across 4 suite(s) succeeded.
```

- **Assertion Breakdown:** Stage 0 (`54`) + Stage 1 (`78`) + Stage 2 (`61`) + Stage 3 (`69`) = **`262 / 262` passed**.
- **Stderr / Leaks:** `0` script errors, `0` engine warnings, `0` orphaned nodes/RIDs at exit.

---

## 4. Pre-Stage 4 (`Photography Core`) 4B Asset Readiness & Reminder

Per your standing **Pre-Stage 4B Asset Reminder** rule (`ASSET_AUDIT_REPORT.md` §7 mapped to canonical `PLAN.md` §13 **Stage 4 — Photography Core**):

### Already 100% Ready in Workspace (No Upload Required to Start Stage 4)
- **Camera & Optics Foley Audio (`48 kHz` Mono `16-bit PCM` `.wav`):** Already audited, DSP-normalized, and stored in `Freesound - Sound and audio/equipment sounds/` (mechanical shutter click, burst shutter, autofocus confirmation beep/motor, lens zoom ring, exposure dial click, camera raise/lower cloth rustle).
- **Viewfinder & Telemetry Typography (`SIL OFL 1.1`):** `Inter-Regular.ttf`, `Inter-Medium.ttf`, and `JetBrainsMono-Regular.ttf` (`1/1000 s · f/2.8 · ISO 400 · +0.3 EV` tabular figures) are already imported in `ui/fonts/` and wired into `ui/theme/wf_theme.tres`.

### Optional 4B Assets You May Provide Before Stage 4 (Or Let Us Author Clean Procedural SVGs)
1. **Viewfinder & Photo-Rating Vector Icons (`.svg`):**
   - *Items:* AF point brackets, metering mode indicator (`matrix`/`spot`/`center`), histogram toggle, battery/SD card indicator, and Bronze/Silver/Gold/Diamond photo-score badges (`Lucide` ISC / `Tabler` MIT / `Kenney` CC0).
   - *Fallback if not uploaded:* Just as in Stage 2 (`ui/icons/map/*.svg`), we can author crisp, monochrome `1.75px`-stroke SVGs directly in `ui/icons/camera/` following `unslop` quiet-chrome rules with zero external dependency.
2. **Optional First-Person Camera Body / Lens Viewmodel (`.glb`):**
   - *Fallback if not uploaded:* `PlayerEquipmentRig` already provides a weighted camera/telephoto socket rig when lowered and transitions cleanly into the full optical viewfinder when raised (`PLAN.md` §7).
3. **Note on Rigged Photoreal Wildlife `.glb` Meshes & Species Vocalizations (`Xeno-canto` / `Sketchfab` CC0/CC-BY):**
   - Stage 3 uses clean articulated PBR wildlife rigs (`CreatureRigBuilder`) so AI, perception, herding, and Stage 4 photography scoring work end-to-end immediately; photoreal rigged `.glb` meshes and species vocalizations remain scheduled for **Stage 7 (Visual & Blender 5.3 Art Pass)** / **Stage 8 (Content Expansion: 12–16 Species + Audio)**.

---

## 5. Stage Gate — Awaiting Your Review & Authorization

**Stage 3 (`Wildlife AI Foundation`) is complete and verified.**  
Per `PLAN.md` §13 & §23, work has **STOPPED** at this stage gate. Please review `docs/STAGE_3_REPORT.md` (and `docs/STAGE_3_REPORT.review.html`) and let me know:
1. Any adjustments or tuning you want on Stage 3's wildlife AI, perception, or species parameters;
2. Whether you wish to upload any optional Stage 4 viewfinder/UI assets first, or **authorize proceeding to Stage 4 — Photography Core**.
