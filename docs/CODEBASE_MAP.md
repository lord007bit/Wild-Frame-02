# WILD FRAME — Living Codebase Map

**Stage Status:** Stage 0 — Foundations & Setup  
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
│   ├── signals.gd                    # `Signals` autoload — typed cross-domain EventBus
│   ├── app_config.gd                 # `AppConfig` autoload — collision layer bitmasks & quality presets
│   ├── deterministic_rng.gd          # `DeterministicRng` autoload — seeded named RNG streams
│   ├── game_clock.gd                 # `GameClock` autoload — 24h clock & dawn/day/dusk/night phase transitions
│   └── bootstrap/
│       ├── main.tscn                 # Stage 0 empty lit scene (AgX WorldEnvironment, SunLight, Ground, Camera3D+PCamHost)
│       └── main.gd                   # `MainBootstrap` readiness & `--smoke-boot` verification entrypoint
│
├── world/                            # [Stage 2] Terrain3D reserve, biome masks, foliage, water, POIs, streaming
├── player/                           # [Stage 1] State-machine FPS controller, stamina, footsteps, noise, gear rig
├── wildlife/                         # [Stage 3] Species framework, Creature, LimboAI BT/HSM, perception, flocks
├── photography/                      # [Stage 4] Simulated camera optics, capture Viewport post-FX, 0–100 evaluator
├── progression/                      # [Stage 5] Assignments, rewards, unlocks, Field Guide, tracking, GPS map
├── ui/                               # [Stage 1–7] Theme (`ui/theme/wf_theme.tres`), quiet HUD, gallery, menus
├── audio/                            # Bus hierarchy (`audio/default_bus_layout.tres`) & runtime sound controllers
├── save/                             # [Stage 5] Versioned `save/v1` atomic persistence & schema migration
├── data/                             # Shared `Resource` definitions (`.gd`/`.tres`/`.json`) across domains
│
├── addons/                           # Pinned third-party Godot 4.7.2 addons
│   ├── terrain_3d/                   # TokisanGames/Terrain3D v1.1.0-stable (MIT)
│   ├── limboai/                      # limbonaut/limboai v1.8.1 (MIT)
│   └── phantom_camera/               # ramokz/phantom-camera v0.12.1.1 (MIT)
│
├── tests/                            # Headless GDScript test runner & per-stage suites
│   ├── run_tests.gd                  # `SceneTree` headless runner (exits non-zero on any failure)
│   └── test_stage0_foundations.gd    # Engine 4.7.2, autoloads, signals, RNG, clock, buses, lit scene & addons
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
