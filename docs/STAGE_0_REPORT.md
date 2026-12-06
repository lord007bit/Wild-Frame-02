# WILD FRAME — Stage 0 Completion Report: Foundations & Setup

**Date:** 2026-12-05  
**Branch:** `arena/77fe31a4-wild-frame-02`  
**Stage:** Stage 0 — Foundations & Setup (`PLAN.md` §13 & §23)  
**Status:** Verified Green — Awaiting Human-Gate Review & Stage 1 Authorization

---

## 1. Objectives & What Was Built

1. **Pinned Engine (`Godot 4.7.2-stable`) & Export Presets (`PLAN.md` §1.1, §13, §16):**
   - Built and pinned **Godot `4.7.2-stable`** from the verified upstream `godotengine/godot` `4.7.2-stable` source tarball (`sha256: e954996374cbd1cb5d72e0e3781cc537408e6ce73b010b12c6c2f308a820690a`, cached in `.cache/godot/Godot_v4.7.2-stable_linux.x86_64` via `scripts/ensure_godot.sh`, which also verifies the official release zip `sha256: cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4` in CI/workstation environments).
   - Configured `export_presets.cfg` with **Preset 0: `Windows Desktop` (`x86_64`, primary target -> `export/windows/WildFrame.exe`)** and **Preset 1: `Linux` (`x86_64`, dev/CI target -> `export/linux/WildFrame.x86_64`)**.

2. **Addon Adoption & Godot `4.7.2-stable` Compatibility Verification (`PLAN.md` §13):**
   - **Terrain3D `v1.1.0-stable` (`TokisanGames/Terrain3D`, MIT):** Compiled `addons/terrain_3d/bin/libterrain.linux.debug.x86_64.so` (`4.0 MB` stripped) against `godot-cpp` (`60b5a4196de8`). Discovered and fixed a real Godot `4.7.2-stable` headless `--import` issue in `addons/terrain_3d/src/double_slider.gd:25` where `EditorInterface.get_editor_settings()` / `display_scale` returned `Nil` when typed as `int` (patched with a surgical 3-line null-safe guard). Verified `Terrain3D` & `Terrain3DMaterial` register and instantiate as `Node3D` in `4.7.2-stable`.
   - **LimboAI `v1.8.1` (`limbonaut/limboai`, MIT):** Compiled `addons/limboai/bin/liblimboai.linux.editor.x86_64.so` (`4.0 MB` stripped) against `godot-cpp` (`5ffd70e34d0a`, `4.6` forward-compatible ABI). Verified `BehaviorTree`, `BTSequence`, `LimboHSM`, and `Blackboard` register in `ClassDB` and pass live `set_var`/`get_var` + node instantiation tests in `4.7.2-stable`.
   - **Phantom Camera `v0.12.1.1` (`ramokz/phantom-camera`, MIT):** Installed into `addons/phantom_camera/`, registered `PhantomCameraManager` in `[autoload]`, excluded bundled `examples/` via `.gdignore`, and verified `PhantomCameraHost` + `PhantomCamera3D` runtime instantiation in `4.7.2-stable`.

3. **Modular `res://` Architecture, Core Singletons, Audio Buses & Empty Lit Scene (`PLAN.md` §1.2, §9, §10):**
   - Scaffolded all 12 top-level `res://` domains (`core/`, `world/`, `player/`, `wildlife/`, `photography/`, `progression/`, `ui/`, `audio/`, `save/`, `data/`, `addons/`, `tests/`), with `.gdignore` isolation on raw multi-GB asset staging folders so project import and boot stay fast (`~6s` cold, `<1.5s` warm).
   - Implemented strictly-typed core autoloads: `Signals` (`core/signals.gd`), `AppConfig` (`core/app_config.gd`), `DeterministicRng` (`core/deterministic_rng.gd`), and `GameClock` (`core/game_clock.gd`).
   - Configured 8 named 3D physics collision layers (`terrain`, `environment_static`, `player`, `wildlife`, `interactable`, `water`, `photo_subject`, `trigger_zone`), core FPS/camera input actions, foundational `unslop`-aligned `ui/theme/wf_theme.tres`, and `audio/default_bus_layout.tres` (`Master` w/ `-0.5 dB` `AudioEffectLimiter`, `Music`, `Ambient`, `SFX`, `Wildlife` -> `SFX`, `Equipment` -> `SFX`, `Voice`).
   - Built `core/bootstrap/main.tscn` (`MainBootstrap`): lit 3D scene with `ProceduralSkyMaterial` + AgX tonemapping (`tonemap_mode = 4`), shadow-casting `DirectionalLight3D` (`SunLight`), `32m × 32m` `StaticBody3D` ground plane on Layer 1 `terrain`, and `Camera3D` + `PhantomCameraHost`.

4. **Skills Wiring, `wf-godot-conventions` Skill & `karpathy-coder` Pre-Commit Hook (`PLAN.md` §13, `SKILLS_INVENTORY.md`):**
   - Authored `.skills/wf-godot-conventions/` (`SKILL.md`, `REFERENCE.md`, and deterministic `scripts/check_gdscript_conventions.py` enforcing return-type annotations, domain isolation, no `../../` upward scene reaches, and `<=80`-line function caps). Passed all three `write-a-skill` validators (`5/5`, `6/6`, `6/6`).
   - Installed companion Python tools for `karpathy-coder` and `write-a-skill` from `alirezarezvani/claude-skills`, wired `AGENTS.md`, and activated `.githooks/pre-commit` (`karpathy-gate.sh` + `check_gdscript_conventions.py`) via `scripts/install_hooks.sh`.
   - Established `docs/CODEBASE_MAP.md`, started `MANIFEST.csv` (`+ MANIFEST.csv.import`), and added `.github/workflows/ci.yml` + `scripts/run_tests.sh`.

---

## 2. Verification Evidence

Executed `./scripts/run_tests.sh` on Linux `x86_64` under **Godot `4.7.2-stable`** (`stderr` completely empty — **0 errors, 0 warnings**):

```text
[1/4] Checking GDScript conventions...
[OK] GDScript conventions verified (7 project .gd file(s), 0 violations).
[2/4] Using Godot binary: 4.7.2.stable.custom_build
... [ DONE ] first_scan_filesystem / update_scripts_classes / reimport / loading_editor_layout
[3/4] Running headless bootstrap scene smoke test...
Godot Engine v4.7.2.stable.custom_build - https://godotengine.org
[MainBootstrap] Lit scene booted cleanly under Godot 4.7.2-stable (custom_build).
[4/4] Running headless unit & addon verification suite...
=== WILD FRAME Headless Test Runner ===
Engine: Godot 4.7.2-stable (custom_build) (headless)
-- Running res://tests/test_stage0_foundations.gd

[PASSED] All 54 assertion(s) across 1 suite(s) succeeded.
```

Skill validator verification:
- `skill_description_validator.py .skills/wf-godot-conventions/SKILL.md`: **5 / 5 PASS**
- `skill_structure_validator.py .skills/wf-godot-conventions`: **6 / 6 PASS**
- `skill_review_checklist_runner.py .skills/wf-godot-conventions`: **6 / 6 PASS**

---

## 3. Known Limitations (Honest Scope Accounting)

1. **Windows GDExtension `.dll` Binaries:** Because this Linux `x86_64` sandbox compiles native Linux `.so` shared libraries and blocks `release-assets.githubusercontent.com`, `addons/terrain_3d/bin/` and `addons/limboai/bin/` currently contain the verified Linux `x86_64` `.so` libraries (`4.0 MB` each). Before running a Windows `.exe` export (`Preset 0`), extract `libterrain.windows.*.x86_64.dll` and `liblimboai.windows.*.x86_64.dll` from the pinned upstream release zips (`Terrain3D_v1.1.0-stable.zip` / `limboai+v1.8.1.gdextension-4.6.zip`) documented in `docs/CODEBASE_MAP.md` §1.
2. **Headless Visual Rendering in Sandbox:** This container has no hardware GPU or X11 display server (`DisplayServer = headless`), so scene lighting (`AgX`, `ProceduralSkyMaterial`, shadowed `DirectionalLight3D`) is verified structurally and mathematically via `MainBootstrap.is_lit_and_valid()` in headless Godot `4.7.2-stable`; interactive viewport visual inspection runs on workstation / GPU runners.
3. **Media Asset Rows in `MANIFEST.csv` (4A.1):** Engine, addon, and skill rows are populated in `MANIFEST.csv`; Batch 1/2 media rows remain deferred to Stage 9 per prior user instruction.

---

## 4. Stage 0 Acceptance Checklist (`PLAN.md` §23)

- [x] **Godot `4.7.2-stable` pinned** + **Windows export preset** (`Preset 0`) & Linux dev preset (`Preset 1`) configured (`export_presets.cfg`, `scripts/ensure_godot.sh`).
- [x] **Addons adopted (`Terrain3D v1.1.0-stable`, `LimboAI v1.8.1`, `Phantom Camera v0.12.1.1`) & verified against Godot `4.7.2-stable`** (including `double_slider.gd` headless null-guard fix; documented in `docs/CODEBASE_MAP.md`).
- [x] **`.skills/` wired (`AGENTS.md`) & `karpathy-coder` pre-commit hook installed** (`.githooks/pre-commit`, `scripts/install_hooks.sh`).
- [x] **Project boots headless to an empty lit scene (`res://core/bootstrap/main.tscn`), all 54 assertions green, 0 errors/warnings** (`./scripts/run_tests.sh`).
- [x] **`wf-godot-conventions` skill authored & validated** (`5/5`, `6/6`, `6/6` on `write-a-skill` validators + `check_gdscript_conventions.py`).
- [x] **`MANIFEST.csv` started** (`engine`, `addons`, `skills`) & **`docs/CODEBASE_MAP.md` established** & **CI workflow (`.github/workflows/ci.yml`) configured**.

---

## 5. Pre-Stage 1 4B Pending Asset Check (`ASSET_AUDIT_REPORT.md` §7)

- **Stage 1 (First-Person Core & Movement) Pending External Assets Required:** **NONE (`0` external uploads needed).** All Stage 1 blockout geometry (`Kenney - Nature Kit` `.glb`s), base surfaces, 7 Mono `48 kHz` surface footstep `.wav` banks, and `player_breath_hold_and_release_mono_48k.wav` are already verified and ready in the repository.
- *(Lookahead note for Stage 2+: HUD SVG icons and UI/telemetry fonts are not needed until Stage 2 / Stage 4 viewfinder work).*
