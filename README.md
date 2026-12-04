# WILD FRAME

A large-scale, realistic, first-person **wildlife photography** game (Godot 4.7.2, Blender 5.3 assets).
This repository currently contains **planning, research, and agent-skill setup only** — no game code yet.
Development proceeds through 10 gated stages; the agent stops for human authorization after each stage.

## Documentation index

| Document | Purpose |
|---|---|
| [`PLAN.md`](PLAN.md) | **Master plan**: tech/architecture, world, FP gameplay, wildlife AI, photography optics, progression, immersion, visual direction, 10-stage roadmap, and the deepened design addendum (§17–§23: visual experience, first-person, visual quality/fidelity, gameplay depth, photography-optics math, biome map, per-stage acceptance gates). |
| [`assets_research.md`](assets_research.md) | **Asset research & acquisition**: license guardrails (CC0/CC-BY/MIT/QAL/Fab/Mixamo; excludes NC/ND), what the AI can fetch vs. what you must download, and exact *what/where/how-to-acquire/how-to-provide* instructions per source. |
| [`SKILLS_INVENTORY.md`](SKILLS_INVENTORY.md) | The 7 installed agent skills in `.skills/`: source, purpose, project areas, limitations, usage. |
| [`research/REPOSITORY_RESEARCH.md`](research/REPOSITORY_RESEARCH.md) | Engine/addon research: cloned repos, actual-contents inspection, compatibility, licensing. |
| [`.skills/`](.skills/) | Installed agent skills (SKILL.md + companion scripts/references). |

## Status
- Branch: `arena/805cd4b1-wild-frame-02` (active). No implementation committed yet.
- Locked decisions: Godot **4.7.2-stable**, PC/Windows target, GDScript-first (+ GDExtension only if
  profiling demands), stylized-realistic PBR art, 8–10 custom-rigged hero animals, personal project.
- Workflow: each stage ends with a report + acceptance checklist; the agent **stops for your authorization**
  before the next stage (per `human-gate`).

## Asset drop-off (for the human)
Download external assets into `assets/incoming/<category>/<source>/` (gitignored), then tell the agent.
GitHub-hosted CC0 mirrors (ambientCG, Quaternius showcase) are fetched by the agent directly. See
[`assets_research.md` §12](assets_research.md) for the exact per-source checklist.
