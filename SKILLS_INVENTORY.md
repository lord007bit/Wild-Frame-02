# WILD FRAME — Agent Skills Inventory

Seven skills are installed under `.skills/`. Each `SKILL.md` was read in full. This document records
**source, purpose, applicable project areas, limitations, and how each will be used.** No skill
authorizes implementation on its own — adoption follows the staged plan and the human review gate.

> Standard: skills follow the `agentskills.io` `SKILL.md` layout. `human-gate` and
> `agent-run-forensics` additionally ship stdlib-Python companion scripts (kept in their `scripts/`
> and `references/` subfolders) so they are functional, not just descriptive.

---

## 1. `human-gate`  (MIT)
- **Source:** `alirezarezvani/claude-skills/engineering/human-gate` (v1.0.0, author Alireza Rezvani).
- **Purpose:** Refuses to let the agent mark its own work done. Builds a review page + sidecar
  (`<artifact>.review.md`) with severity-graded feedback (BLOCKER/MAJOR/MINOR/NIT/NOTE/APPROVE/EDIT)
  and only "closes" when a **named reviewer** has signed off and no blocker is open.
- **Applicable areas:** Every stage boundary; the overall plan sign-off; any irreversible action
  (e.g., force-push, asset deletion, schema migration).
- **Limitations:** Needs a human available to review; it will **end the turn and hand over the path**
  rather than auto-approve. G1 (no review happened) is never waivable. It reviews the *artifact*, not
  the generator — we must also re-apply EDITs to whatever generates the artifact.
- **How we use it:** Run `human_gate.py open <artifact>` at the end of each stage report and before
  this plan is accepted. This is the mechanism behind the brief's "stop for my review" instruction.

## 2. `agent-run-forensics`  (MIT)
- **Source:** `alirezarezvani/claude-skills/engineering/agent-run-forensics` (v1.0.0).
- **Purpose:** Verify what actually happened in a session from the recorded transcript (not memory)
  via `trace_finder.py`, `trace_timeline.py`, `claim_checker.py`. Separates **recorded** vs
  **inferred** edges and flags STALE/PARTIAL/contradicted claims.
- **Applicable areas:** The **final audit stage** (§ Plan Stage 9) — prove a feature genuinely works,
  a test truly passed, a file wasn't edited after the last green run. Also any "did you really…?"
  question during QA.
- **Limitations:** Read-only over transcript files; requires the harness to have written a transcript.
  Outputs are redacted (no secrets). It verifies *history*, not code correctness.
- **How we use it:** During Stage 9, run forensics over the whole project history to produce an
  evidence-backed "what was actually built and verified" report, directly answering the brief's
  "never claim a feature works without verifying it."

## 3. `zero-hallucination-coder`  (MIT)
- **Source:** `alirezarezvani/claude-skills/engineering/zero-hallucination-coder`.
- **Purpose:** Five-phase loop (Discuss → Map → Decompose → Execute → Verify) with explicit
  KNOWN/INFERRED/UNKNOWN tagging, atomic stories, a Ponytail "do we even need this code?" check, and
  anti-hallucination rules (no invented APIs/imports/placeholders).
- **Applicable areas:** High-stakes, multi-file systems where a wrong API would silently break the
  game — **photography capture pipeline, wildlife AI tasks, save/load schema, streaming manager.**
- **Limitations:** Ceremony is heavy; reserved for non-trivial work (the skill says skip it for
  typos). Relies on accurate codebase maps we must keep updated.
- **How we use it:** Invoked explicitly before writing the photography and AI subsystems; the
  codebase map becomes a living `docs/CODEBASE_MAP.md`.

## 4. `grill-me`  (MIT)
- **Source:** derived from Matt Pocock's `grill-me` (MIT), wrapped in alirezarezvani/claude-skills.
- **Purpose:** Relentless one-question-at-a-time interrogation of a plan/design, with a recommended
  answer each time, walking the decision tree depth-first and resolving dependencies before branching.
- **Applicable areas:** Per-stage planning sessions; clarifying ambiguous design calls before code
  (e.g., scope of "AAA", platform target, art direction, photography fidelity vs performance).
- **Limitations:** Interactive; consumes turns. Best used when a genuine fork exists, not for trivial
  confirmations. Will explore the codebase instead of asking when evidence exists.
- **How we use it:** The user can invoke it on any stage plan; the agent may also run the bundled
  extractor/generator to surface the decision tree.

## 5. `karpathy-coder`  (MIT)
- **Source:** `alirezarezvani/claude-skills/engineering/karpathy-coder` (v2.9.0).
- **Purpose:** Four principles — Think Before Coding, Simplicity First, Surgical Changes,
  Goal-Driven Execution — with stdlib checkers (`complexity_checker.py`, `diff_surgeon.py`,
  `assumption_linter.py`, `goal_verifier.py`), a review sub-agent, and a pre-commit hook.
- **Applicable areas:** Every code change; specifically guards against over-engineered AI/photography
  code and "1000 lines when 100 would do" bloat in a large codebase.
- **Limitations:** Biases toward caution; relax for trivial edits (the skill says so). Needs wiring
  into the repo's hook config to be automatic.
- **How we use it:** Wire the pre-commit hook in Stage 0; run `/karpathy-check` before commits on the
  core systems.

## 6. `write-a-skill`  (MIT)
- **Source:** derived from Matt Pocock's `write-a-skill` (MIT), wrapped in alirezarezvani/claude-skills.
- **Purpose:** Author new, well-structured skills (SKILL.md + optional references/scripts), with
  description-design and structure validators.
- **Applicable areas:** As the project matures, author **project-specific skills** so institutional
  knowledge isn't lost between sessions — e.g. `wf-godot-conventions`, `wf-blender-asset-pipeline`,
  `wf-photography-sim-design`, `wf-wildlife-ai-patterns`.
- **Limitations:** Authors from expertise we already have; for compiling a *document* into a skill,
  its sibling `book-to-skill` is the right tool (not yet installed).
- **How we use it:** Stage 0 creates the first project skill (`wf-godot-conventions`); more added as
  each subsystem stabilizes.

## 7. `unslop`  (CC-BY-4.0)
- **Source:** `heydamir/unslop` (author Damir Sokolovsky). **Attribution required if adapted.**
- **Purpose:** Turns generic AI-looking UI into a designed interface — one bright moment, quiet
  chrome, 4px spacing grid, one neutral ramp + one accent, line icons, calm copy, real data. Nine
  ordered passes (spacing → color → icons → copy → type → layout → details → visuals → motion).
- **Applicable areas:** All UI/UX — viewfinder overlay, HUD, photo-review gallery, field guide,
  assignment board, map, menus. Directly serves the brief's "avoid generic AI-looking assets/UI."
- **Limitations:** Written for web (React/Tailwind/HTML/CSS); Godot UIs are built with Control nodes,
  so we apply its *principles* (spacing rhythm, quiet chrome, one accent, real data, no glow/gradient
  text/emoji labels) to our theme/UI scenes rather than running its scripts literally.
- **How we use it:** Run a craft pass on the UI theme after each UI-heavy stage; the plan's UI section
  bakes its rules in from the start.

---

## Skill → Stage mapping (summary)

| Stage | Skills engaged |
|---|---|
| 0 Foundations | `write-a-skill` (project skill), `karpathy-coder` (pre-commit) |
| 1 FP Core | `karpathy-coder`, `unslop` (HUD theme) |
| 2 World/Terrain | `karpathy-coder`, `zero-hallucination-coder` (streaming manager) |
| 3 Wildlife AI | `zero-hallucination-coder`, `karpathy-coder` |
| 4 Photography | `zero-hallucination-coder`, `karpathy-coder`, `unslop` (viewfinder) |
| 5 Progression | `karpathy-coder`, `unslop` |
| 6 Immersion | `karpathy-coder` |
| 7 Visual/Art | `unslop`, `karpathy-coder`, `write-a-skill` (art/photography skills) |
| 8 Content | `karpathy-coder` |
| 9 Final Audit | `agent-run-forensics`, `human-gate` (sign-off) |
| Every boundary | `human-gate` (review), `grill-me` (decisions) |
