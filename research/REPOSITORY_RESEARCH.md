# WILD FRAME — Repository & Skills Research Log

> Purpose: document the external repositories and agent skills evaluated before implementation.
> Per the project brief (§3), candidate resources were cloned, their **actual contents** inspected,
> relevance and engine compatibility verified, and licensing reviewed **before** any adoption.
> Adoption is gated behind the development stages and the human review process.

---

## 1. Engine decision (why Godot 4)

| Factor | Notes |
|---|---|
| Open source / cost | Godot Engine is **MIT** licensed — free for commercial use, no royalties. |
| Blender pipeline | Godot imports `.blend` **natively** (Blender 5.3 source files drop straight into the project), satisfying the required asset pipeline with minimal friction. |
| Performance | Godot 4.x has SDFGI/Gi, VoxelGI, LightmapGI, ReflectionProbes, Volumetric Fog, Occluder nodes, MultiMesh, and GDExtension for C++/Rust hot paths. |
| Ecosystem fit | Mature, permissively-licensed addons exist for every hard subsystem (terrain, AI, camera, controller). |
| Scripting | GDScript (fast iteration) for game logic; C# (Godot.NET) or GDExtension (C++/Rust) only where profiling demands. |
| Risk | No built-in "world partition" streaming like UE5; we implement region-based streaming on top of Terrain3D. Acceptable (see Plan §15). |

**Decision: Godot 4.7.2-stable** (tag `4.7.2-stable` verified present in `godotengine/godot` releases),
GDScript-first, GDExtension (C++/Rust via `godot-rust/gdext`) only where profiling demands, primary
export target **PC/Windows**.

> **Engine-choice rationale (Godot 4.7.2 vs Bevy 0.20.1):** both run headless for tests/exports on this
> Linux sandbox, but Godot is the better fit for a content-heavy 3D game: it imports `.blend` **natively**
> (the required Blender 5.3 pipeline), ships the mature Terrain3D / LimboAI / Phantom Camera addons this
> design depends on, and provides a built-in scene/asset/debugging workflow. Bevy would mean rebuilding
> terrain/AI/camera tooling from scratch in Rust with no native Blender import — far higher cost for no
> gameplay benefit here.
>
> **4.7.2 addon-compatibility caveat:** Terrain3D, LimboAI, and Phantom Camera must be verified against
> 4.7.2 in Stage 0 (each addon's supported-version matrix). If an addon lags 4.7.2, pin its compatible
> branch or implement the minimal missing piece — never silently downgrade Godot.

---

## 2. Repositories evaluated

All cloned into `research/vendor/` for inspection (these are **reference copies**, not yet adopted; see `.gitignore`).

### 2.1 Adopted as core dependencies (high relevance, verified, permissive)

| Repo | Stars* | License | Engine compat | What we adopt & why |
|---|---|---|---|---|
| **TokisanGames/Terrain3D** | ~5.0k | MIT | Godot 4 (GDExtension, official builds) | Large editable terrain (64 m → 65.5×65.5 km), up to 10 LODs, foliage instancing w/ impostors, sculpt/texture/wetness. **Directly enables the "large open world" requirement.** Import heightmaps from Gaea/World Machine/Unity/Unreal. |
| **limbonaut/limboai** | ~3.2k | MIT | Godot **4.6** (older versions available) | Behavior Trees + Hierarchical State Machines with editor, visual debugger, unit tests. **Core of wildlife AI** (graze/flee/hunt/investigate trees + alert HSM). GDScript-customizable tasks. |
| **ramokz/phantom-camera** | ~3.7k | MIT | Godot **4.4+** | Cinemachine-style Camera3D/2D. Follow/look-at, dampening, multi-target framing, dynamic transitions. **Drives viewfinder framing, photo composition helpers, and cinematic beat cameras.** |
| **Jeh3no/Godot-Advanced-State-Machine-First-Person-Controller** | ~240 | MIT | Godot 4 | Advanced **state-machine FPS controller** (walk/sprint/crouch, camera, HUD, shaders). Used as a **reference/starting skeleton** we will rework (not vendored wholesale) to match our movement/noise/equipment model. |

\*Star counts are approximate, captured 2026-12-04; not a quality guarantee, only a popularity signal.

### 2.2 Adopted as workflow / reference tooling

| Repo | License | Use |
|---|---|---|
| **gaea-godot/gaea** | MIT | Procedural terrain/biome generation add-on for Godot 4 — used in Stage 2 to author the reserve's heightmaps, rivers, and biome masks (feeds Terrain3D heightmap import). |
| **godot-rust/gdext** | MPL-2.0 | Rust bindings for Godot 4. **Optional**: only if profiling shows GDScript hot paths (e.g. large flocking sims) need it. MPL-2.0 is file-level copyleft — fine to *use* as a dependency; we avoid modifying it. |
| **KsanaDock/Microverse** | MIT | Reference only: a Godot 4 multi-agent social simulation. Study its perception/memory/communication patterns for wildlife social behavior, **not** adopted as code. |

### 2.3 Evaluated and NOT adopted (documented to avoid re-evaluation)

- `gdquest-demos/godot-4-procedural-generation` (Other license — non-standard, unclear) — used only as **learning reference** for algorithms; not vendored.
- `gdquest-demos/godot-3-demos` (MIT) — Godot 3 era; superseded by Godot 4 patterns. Reference only.
- `theRealUnd3rdog/Godot_Noshot_Controller` (MIT) — solid but less feature-complete than Jeh3no's; used for cross-reference on noise/footstep feel.
- Various "wildlife simulation" / "depth of field" / "procedural terrain vegetation" queries returned **no directly reusable, license-clean, engine-matched repos**. Conclusion: wildlife AI, photography simulation, and vegetation distribution must be **built custom** (leveraging LimboAI + Godot primitives), which is expected for a project of this scope.

### 2.4 Licensing summary (all clear for a commercial or personal project)

| Component | License | Obligation |
|---|---|---|
| Godot Engine | MIT | Keep copyright notice. |
| Terrain3D, limboai, phantom-camera, gaea, FPS controller, Microverse | MIT | Keep license + copyright notice in distributions. |
| godot-rust/gdext | MPL-2.0 | File-level: modifications to gdext files must be shared; using it unmodified imposes no obligation on our code. We will use unmodified. |
| Installed agent skills (§3 / `SKILLS_INVENTORY.md`) | MIT / CC-BY-4.0 | `unslop` requires attribution ("unslop by @heydamir") if adapted. |

**Textures/audio note:** We will source PBR textures from **ambientCG (CC0)** and audio from **CC0 / properly licensed** libraries, never from packs with restrictive or unclear licenses. This is logged as a Stage 0/7 task.

---

## 3. Agent skills (see `SKILLS_INVENTORY.md`)

Seven skills were selected from `alirezarezvani/claude-skills` (MIT) and `heydamir/unslop` (CC-BY-4.0), installed into `.skills/`, and each `SKILL.md` read in full. Selection was deliberately narrow (not a bulk install) to match the brief's "select quality, relevant resources."

| Skill | Source repo | License | Primary role in WILD FRAME |
|---|---|---|---|
| `human-gate` | alirezarezvani/claude-skills | MIT | Review gating at every stage boundary and the plan sign-off (this matches the "stop for my review" workflow). |
| `agent-run-forensics` | alirezarezvani/claude-skills | MIT | Final audit stage — verify claims against actual session transcripts, not memory. |
| `zero-hallucination-coder` | alirezarezvani/claude-skills | MIT | Disciplined multi-file implementation of the photography & AI systems (no invented APIs). |
| `grill-me` | alirezarezvani/claude-skills | MIT | Decision interrogation during per-stage planning. |
| `karpathy-coder` | alirezarezvani/claude-skills | MIT | Pre-commit code-discipline across all systems. |
| `write-a-skill` | alirezarezvani/claude-skills | MIT | Author project-specific skills (e.g. `wf-godot-conventions`, `wf-blender-asset`, `wf-photography-sim`) as the project matures. |
| `unslop` | heydamir/unslop | CC-BY-4.0 | UI/UX craft passes on HUD and menus (avoid generic AI-looking UI). |

---

## 4. Next steps before implementation

1. User reviews this log + `SKILLS_INVENTORY.md` + `PLAN.md`.
2. On approval, **Stage 0** pins Godot version, wires `.skills/`, and adopts Terrain3D/limboai/phantom-camera as addons (via Godot Asset Library or pinned submodule, not the `research/vendor` copies).
3. `research/vendor/` inspection copies may be removed after adoption to keep the tree lean.
