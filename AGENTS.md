# WILD FRAME — Agent Operating Schema & Skills Wiring

This file wires the installed skills under `.skills/` and project guardrails for all coding agents (`Codex`, `Claude Code`, `Cursor`, `Arena Agent Mode`, `Gemini CLI`).

## 1. Pinned Stack & Architecture

- **Engine:** Godot `4.7.2-stable` (`Forward+`, GDScript-first, Windows `x86_64` primary export + Linux `x86_64` dev/CI).
- **Addons (`res://addons/`):** `terrain_3d` (`v1.1.0-stable`), `limboai` (`v1.8.1`), `phantom_camera` (`v0.12.1.1`).
- **Codebase Map:** Read `docs/CODEBASE_MAP.md` before modifying or adding modules.
- **Conventions Skill:** Load `.skills/wf-godot-conventions/SKILL.md` whenever editing `.gd`, `.tscn`, `.tres`, or `project.godot`.

## 2. Installed Agent Skills (`.skills/`)

| Skill | Path | Trigger / Mandatory Gate |
| :--- | :--- | :--- |
| `wf-godot-conventions` | `.skills/wf-godot-conventions/SKILL.md` | Every Godot script, scene, resource, bus, or test change. |
| `karpathy-coder` | `.skills/karpathy-coder/SKILL.md` | Pre-commit simplicity, surgical diffs, explicit assumptions, goal-driven checks (`.githooks/pre-commit`). |
| `human-gate` | `.skills/human-gate/SKILL.md` | Every stage boundary (`Stages 0–9`) — open a review gate on the stage report and **STOP** until the user authorizes the next stage. |
| `zero-hallucination-coder` | `.skills/zero-hallucination-coder/SKILL.md` | Multi-file subsystems: streaming manager (Stage 2), wildlife AI (Stage 3), photography optics/evaluation (Stage 4), save/load (Stage 5). |
| `unslop` | `.skills/unslop/SKILL.md` | All UI/HUD/menu/viewfinder work (Stages 1, 4, 5, 7) — quiet chrome, 4px grid, one accent, real telemetry, no glow/emoji slop *(CC-BY-4.0: unslop by @heydamir)*. |
| `grill-me` | `.skills/grill-me/SKILL.md` | Resolving genuine design forks before coding. |
| `write-a-skill` | `.skills/write-a-skill/SKILL.md` | Authoring additional project skills (e.g., Blender pipeline, photography optics). |
| `agent-run-forensics` | `.skills/agent-run-forensics/SKILL.md` | Stage 9 final transcript-backed verification audit. |

## 3. Mandatory Verification & Stage-Gate Workflow

1. **Install hooks once per clone:** `./scripts/install_hooks.sh` (activates `.githooks/pre-commit`).
2. **Verify every change headlessly:**
   - `python3 .skills/wf-godot-conventions/scripts/check_gdscript_conventions.py`
   - `./scripts/run_tests.sh`
3. **Pre-Stage 4B Asset Check:** Before starting any new stage (`Stage N`), check `ASSET_AUDIT_REPORT.md` §7 and remind the user of any pending 4B assets required for `Stage N`.
4. **Human Gate:** At the end of each stage, write `docs/STAGE_<N>_REPORT.md`, run `python3 .skills/human-gate/scripts/human_gate.py open docs/STAGE_<N>_REPORT.md`, present the report, and **STOP** until explicit human authorization for `Stage N+1`.
