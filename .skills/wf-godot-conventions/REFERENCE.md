# WILD FRAME — Godot 4.7.2 Technical Reference

## 1. Pinned Stack

- **Engine:** Godot `4.7.2-stable` (`Forward+` renderer, Jolt/GodotPhysics3D compatible, single-precision float).
- **Primary Target:** PC / Windows (`x86_64`), with Linux `x86_64` developer & headless CI preset.
- **Pinned Addons (`res://addons/`):**
  - `terrain_3d` (`TokisanGames/Terrain3D` `v1.1.0-stable`, MIT)
  - `limboai` (`limbonaut/limboai` `v1.8.1`, MIT)
  - `phantom_camera` (`ramokz/phantom-camera` `v0.12.1.1`, MIT)

## 2. Core Autoloads (`project.godot`)

| Autoload Name | Script Path | Responsibility |
| :--- | :--- | :--- |
| `Signals` | `res://core/signals.gd` | Central typed EventBus decoupling world, player, wildlife, photography, UI, and progression. |
| `AppConfig` | `res://core/app_config.gd` | Pinned version metadata, physics layer constants, quality presets, and runtime flags. |
| `DeterministicRng` | `res://core/deterministic_rng.gd` | Seeded `RandomNumberGenerator` streams (`world`, `wildlife`, `weather`, `audio`) for reproducible tests and spawns. |
| `GameClock` | `res://core/game_clock.gd` | Time-of-day clock (`0.0–24.0` hours), day-phase transitions (`dawn`, `day`, `dusk`, `night`), and time-scale control. |

## 3. Named 3D Physics Collision Layers

| Layer # | Bit Value | Name | Usage |
| :--- | :--- | :--- | :--- |
| `1` | `1` | `terrain` | `Terrain3D` heightmap & static ground collision |
| `2` | `2` | `environment_static` | Rocks, cliffs, tree trunks, cabins, towers, boardwalks, fences |
| `3` | `4` | `player` | First-person `CharacterBody3D` capsule |
| `4` | `8` | `wildlife` | `Creature` bodies and hit/perception capsules |
| `5` | `16` | `interactable` | Info boards, hides, camp stations, tower telescopes, tracks/scat |
| `6` | `32` | `water` | Lake, river, and shallow wetland wading volumes |
| `7` | `64` | `photo_subject` | Framing/raycast occlusion & autofocus target volumes for camera evaluation |
| `8` | `128` | `trigger_zone` | Biome regions, POI discovery volumes, hide stealth zones |

## 4. Audio Bus Hierarchy (`res://audio/default_bus_layout.tres`)

- `Master` (withbrickwall `AudioEffectLimiter` ceiling `-0.5 dB`)
  - `Music` -> `Master`
  - `Ambient` -> `Master` (`48 kHz` Stereo `.ogg` weather/biome beds)
  - `SFX` -> `Master`
    - `Wildlife` -> `SFX` (`48 kHz` Mono `16-bit PCM .wav` `AudioStreamPlayer3D` calls & movement)
    - `Equipment` -> `SFX` (`48 kHz` Mono `16-bit PCM .wav` shutter, AF, dials, footsteps, breath)
  - `Voice` -> `Master`

## 5. Headless Testing Pattern

All tests run without a GPU/window via `res://tests/run_tests.gd` (`extends SceneTree`):

```bash
./scripts/run_tests.sh
```

Each suite script in `res://tests/test_*.gd` extends `RefCounted` and exposes `func run(runner) -> void`, using explicit assertions (`runner.assert_true`, `runner.assert_eq`, `runner.assert_approx`). Never mark a stage complete if `./scripts/run_tests.sh` reports a single failure or engine script error.
