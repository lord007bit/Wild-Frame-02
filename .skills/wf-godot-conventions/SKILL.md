---
name: wf-godot-conventions
description: Use when creating or editing GDScript files, Godot scenes (.tscn), resources (.tres), addons, or headless tests in WILD FRAME. Enforces Godot 4.7.2 modular architecture, strict static typing, signal-bus decoupling, and headless verification rules.
license: MIT
metadata:
  version: 1.0.0
  author: WILD FRAME Project
---

# WILD FRAME — Godot 4.7.2 Conventions

## Quick start

Validate GDScript conventions and run the headless test suite before every commit:

```bash
python3 .skills/wf-godot-conventions/scripts/check_gdscript_conventions.py
./scripts/run_tests.sh
```

## Module boundaries (`res://`)

Each top-level folder owns one domain (`core`, `world`, `player`, `wildlife`, `photography`, `progression`, `ui`, `audio`, `save`, `data`, `addons`, `tests`). Cross-domain communication uses typed signals on the `Signals` autoload (`res://core/signals.gd`) and immutable/shared `Resource` definitions in `res://data/` — never `get_node("../../...")` or direct sibling imports across domains.

```gdscript
class_name NoiseEmitter
extends Node3D

func emit_footstep(world_pos: Vector3, loudness: float, surface_id: StringName) -> void:
	Signals.noise_emitted.emit(world_pos, loudness, surface_id)
```

## GDScript rules

1. **Strict static typing everywhere:** Type every variable (`var speed: float = 4.2`), constant, parameter, and return type (`-> void`, `-> bool`). Avoid `Variant` inference (`:=` on untyped calls).
2. **Naming:** `PascalCase` for `class_name`, nodes, scenes (`MainBootstrap`), and enums; `snake_case` for file paths, functions, variables, and signals (`wildlife_alerted`); `UPPER_SNAKE_CASE` for constants.
3. **Physics & units:** `1.0` world unit = `1.0` meter; `-Z` is forward, `+Y` is up. Use named collision layers defined in `project.godot` (never raw bitmask magic numbers without constants).
4. **Audio discipline:** Route every `AudioStreamPlayer` / `AudioStreamPlayer3D` to a named bus (`Ambient`, `SFX`, `Equipment`, `Wildlife`, `Music`, `Voice`) — never leave gameplay sounds on `Master`.
5. **Simplicity (`karpathy-coder`):** Prefer flat compositions and data-driven `.tres` resources over deep inheritance hierarchies. Keep functions focused (<80 lines).

## Verification checklist

- [ ] `python3 .skills/wf-godot-conventions/scripts/check_gdscript_conventions.py` exits `0`
- [ ] New subsystems include headless tests under `res://tests/`
- [ ] `./scripts/run_tests.sh` boots headless Godot `4.7.2-stable` and exits `0` with zero script errors
- [ ] `docs/CODEBASE_MAP.md` updated when adding modules, autoloads, or addons

## Advanced details

See [REFERENCE.md](REFERENCE.md) for the complete collision-layer table, `Signals` catalog, audio bus routing, and headless testing patterns.
