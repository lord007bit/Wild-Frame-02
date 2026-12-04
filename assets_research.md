# WILD FRAME — Asset Research & Acquisition Plan

> Research date: **December 2026** (verified against live sources, not training cutoff).
> Scope: 3D models, rigs/animations, motions, sound, VFX, textures, HDRIs, shaders, fonts — and a
> precise split between what the AI agent can fetch vs. what **you (the user) must download and hand over**.
> License guardrails follow your instruction: **CC0, CC-BY, MIT, Quaternius QAL, Fab Standard, Mixamo
> royalty-free are all acceptable; CC-BY-NC and CC-BY-ND are excluded.**

---

## 0. How to read this document

- **§1** — License guardrails (what is allowed / forbidden, with reasons).
- **§2** — Acquisition capability map: *can the AI fetch it, or do you provide it?* (including **why**).
- **§3–§11** — Per-category research (models, animals+rigs, animation/motion, sound, VFX, textures,
  HDRIs, shaders, fonts), each with sources, licenses, and acquirability.
- **§12** — **Assets you must acquire and how to hand them to me** (the actionable checklist).
- **§13** — Assets I will fetch myself (GitHub-hosted).
- **§14** — Tracking manifest template.
- **§15** — Integration pipeline (how provided assets become game-ready).
- **§16** — Risks / open items.

Companion docs: `research/REPOSITORY_RESEARCH.md` (engine/addon research), `SKILLS_INVENTORY.md`
(agent skills), `PLAN.md` (the plan, whose §22 is the biome map and §21 the photography optics).

---

## 1. License guardrails

| License | Allowed? | Use in WILD FRAME | Obligation |
|---|---|---|---|
| **CC0** (public domain) | ✅ Yes | Textures, HDRIs, models, audio | None. No attribution required (credit appreciated). |
| **CC-BY** | ✅ Yes | Models, audio, some textures | **Attribution required** — keep a credits file. |
| **CC-BY-SA** | ⚠️ Avoid | — | Share-alike can infect derivative works; skip for a commercial/personal-but-distributed game. |
| **CC-BY-NC** | ❌ **Excluded** | — | Non-commercial only. Never use. |
| **CC-BY-ND** | ❌ **Excluded** | — | No derivatives. Never use. |
| **MIT** | ✅ Yes | Code, shaders, Godot addons | Keep license + copyright notice. |
| **Quaternius QAL** (2026-08-28) | ✅ Yes | Quaternius new packs | Free personal/edu/commercial; **no resale/redistribution of the raw asset files**. Shipping them inside the game is fine. |
| **Fab Standard** (Personal/Pro) | ✅ Yes | Fab + Megascans | Any engine, commercial, no credit; **no resale of raw files**. |
| **Mixamo royalty-free** | ✅ Yes (humanoid only) | Player/NPC humanoids | Free w/ Adobe ID; embed, don't redistribute raw; **no animals**. |
| **FreePBR free tier** | ❌ Avoid | — | Free only for non-commercial; commercial needs $16. Not CC0. |
| **Legacy UE-only Megascans** (old Quixel Bridge) | ❌ Avoid | — | Unreal-only. Re-grab the Fab versions (any-engine). |
| **Sampling+ / old freesound** | ⚠️ Verify | audio | Pre-2011 freesound license; check per file. |

**Rule of thumb:** before any asset ships, record `name · source · license · URL · credit-needed` in the
manifest (§14). When in doubt, choose CC0.

---

## 2. Acquisition capability map (can the AI fetch it?)

This sandbox's network egress is **restricted to GitHub, npm, and PyPI hosts**. Sites like Poly Haven,
Sketchfab, Fab, freesound, Mixamo, Kenney, and Quaternius' main site are **external CDNs that require
login or direct download** — the agent cannot pull binaries from them. Consequence:

| Source | AI can fetch? | Mechanism |
|---|---|---|
| GitHub-hosted CC0 asset mirrors (ambientCG mirror, Quaternius CC0 showcase) | ✅ **Yes** | `git clone` via `gh`/`codeload` (verified present). |
| Godot addons (Terrain3D, LimboAI, Phantom Camera, Godot Shaders) | ✅ **Yes** | Godot Asset Library / GitHub (already cloned in `research/vendor/`). |
| Poly Haven (textures/HDRIs/models) | ❌ You provide | CDN, no GitHub. |
| Megascans / Fab | ❌ You provide | Epic account + Fab launcher. |
| Sketchfab | ❌ You provide | Account + download. |
| freesound | ❌ You provide | Account + download. |
| Mixamo | ❌ You provide (if needed) | Adobe ID. |
| Kenney | ❌ You provide | kenney.nl (no GitHub org). |
| Quaternius (current QAL packs) | ❌ You provide | quaternius.com / itch.io. |
| Tidewater (Godot water shaders) | ❌ You provide (Lite is free) | itch.io. |

**So the workflow is:** the agent builds the pipeline, rigs/optimizes, and writes all code; **you drop
external binaries into `assets/incoming/<category>/<source>/`** and tell me — I then import, optimize,
rig/animate, and integrate. GitHub-hosted CC0 assets I clone myself.

---

## 3. 3D models — environment & props

| Source | License | What | Acquirable by me? |
|---|---|---|---|
| **Poly Haven** (https://polyhaven.com/models) | CC0 | 520+ scanned/propped models (.blend/glTF/FBX/USD): rocks, logs, branches, debris, some structures | ❌ You |
| **Quaternius Stylized Nature MegaKit** (https://quaternius.com) | CC0 (older) / QAL (new) | 116 nature models (40 trees, 35 plants, 27 rocks, grass, bushes); also Ultimate Nature pack (150) | Older CC0: ✅ me (GitHub mirror). Current: ❌ you |
| **Kenney Nature Kit / Medieval / etc.** (https://kenney.nl) | CC0 | 330+ nature models, props, structures | ❌ You |
| **Sketchfab** (filter CC0/CC-BY) | CC0/CC-BY | Environment props, structures; museum scans | ❌ You |
| **Fab / Megascans** (https://www.fab.com, filter Free) | Fab Standard | Photoreal rocks, cliffs, ground, foliage, bark, moss | ❌ You |

**Direction:** Hero/close-up environment = **Poly Haven + Megascans (Fab)** for realism; **Quaternius/Kenney**
as stylized filler + LODs + blockout. Custom Blender for signature props (hides, towers, camps, signage).

---

## 4. Animal models & rigs (the hard category)

Realistic, rigged, animated wild animals are **the scarcest free asset class**. Findings:

- **No free CC0 realistic rigged animal library exists.** What looks realistic is either paid, or
  CC-BY-NC (e.g., WildMesh deer is **CC-BY-NC — excluded**), or unrigged AI output.
- **Digital Life 3D / Smithsonian / Cleveland Museum of Art** publish **CC0 photoreal animal scans**
  on Sketchfab — these are *static high-poly scans* (great for retopology/reference), not game-ready rigs.
- **Quaternius "Ultimate Animated Animal Pack"** (CC0 historically) has stylized low-poly rigged animals
  with animations — usable for distant/filler wildlife, not hero realism.
- **Meshy AI** generates "wild animal" models (CC0 community) but they are **generic/unrigged** and
  read as AI-made — **not recommended for hero wildlife** (conflicts with the brief's "avoid generic
  AI-looking assets"). Use only, at most, for incidental background.
- **Conclusion (locked):** the **8–10 hero animals (PLAN §8.3) are custom-built in Blender 5.3** — high-poly
  sculpt → retopo → UV → PBR → skeleton → weight paint → animations. CC0 museum scans are used as
  **anatomy reference / photogrammetry base** where helpful. Stylized Quaternius animals fill distant herds.

| Need | Source | License | Acquirable? |
|---|---|---|---|
| Hero animal base mesh / anatomy ref | Smithsonian/Digital Life 3D (Sketchfab) | CC0 | ❌ You (download GLB) |
| Stylized filler wildlife (distant) | Quaternius Ultimate Animated Animals | CC0 (older) | ✅ me (mirror) / ❌ you (current) |
| Hero wildlife | **Custom Blender 5.3** | Our work (CC0-by-authorship) | ✅ me (authoring) |

---

## 5. Animations & motion

- **Adobe Mixamo** (https://www.mixamo.com) — free w/ Adobe ID, royalty-free commercial, **but humanoid
  bipeds only**. Auto-rigger + animation library cannot rig animals. **Use only for a humanoid NPC ranger
  or the player body in rare third-person/mirror moments — never for wildlife.**
- **Animal motion = custom in Blender 5.3**: Rigify/auto-rig, hand-keyed + procedural (walk/run/graze/flee/
  alert) per species; motion captured conceptually from reference videos. Optionally **Cascadeur** (paid,
  has free tier) for physics-assisted animal keyframes — *you* may want to evaluate; not required.
- **Procedural secondary motion** (tail sway, ear flick, breathing, foliage wind) done in-engine (Godot
  AnimationPlayer + BoneAttachments + shaders).
- **Source for animal reference video:** your own footage or CC0 stock (e.g., Pixabay/Coverr CC0 video —
  verify each clip's license; avoid NC).

| Motion type | Source | License | Acquirable? |
|---|---|---|---|
| Humanoid (NPC) | Mixamo | Royalty-free (humanoid) | ❌ You (if needed) |
| Wildlife | Custom Blender + reference | Our work | ✅ me |
| Reference video | CC0 stock (Pixabay/Coverr) | CC0 (verify) | ❌ You |

---

## 6. Sound & audio

- **freesound.org** (https://freesound.org) — 700k+ sounds. **Filter license to CC0 + CC-BY only**
  (never CC-BY-NC). Login required to download. Wildlife vocalizations, wind, water, insects, footsteps,
  equipment clicks. CC-BY needs attribution → keep `attribution.csv`.
- **Pixabay / Pixabay Music** — CC0-ish custom license (verify per item; some are "free for commercial"
  with no attribution). Useful for ambient music beds if wanted (game is mostly diegetic/silent-score).
- **Recording your own** is the cleanest: a CC0 field-recording kit (zoom + windscreen) yields bespoke
  ambience with zero licensing. Recommended for signature sounds (a specific overlook's wind, a stream).
- **Avoid:** CC-BY-NC clips, "royalty-free" sites with hidden commercial restrictions, YouTube audio
  libraries (not game-cleared).

| Sound | Source | License | Acquirable? |
|---|---|---|---|
| Ambience / SFX / vocalizations | freesound (CC0/CC-BY filter) | CC0 / CC-BY | ❌ You |
| Original field recordings | Your mic | CC0 (yours) | ❌ You |
| Music (optional) | Pixabay / CC0 | Verify | ❌ You |

> Note: realistic wildlife **vocalizations** are rare and license-mixed on freesound. Plan to record or
> synthesize (granular/FSM-driven) key calls; treat any downloaded clip as CC-BY (attribute) unless CC0.

---

## 7. VFX

- **Godot Shaders Library** (https://godotshaders.com, Asset Library id 4890, MIT) — 2000+ shaders
  installable in-editor (water, fog, sky, particles). I fetch via Godot Asset Library / GitHub in Stage 0.
- **Tidewater** (https://csaf.itch.io/tidewater-godot) — 48 Godot 4.7.2 water shaders; **Lite (12 presets)
  is MIT/free**. You grab the Lite zip; I integrate.
- **Poly Haven / Quaternius / Kenney** particle sprites (smoke, dust, splash, leaves) — CC0; you provide
  Poly Haven/Kenney, I clone Quaternius mirror.
- **Custom shaders** (atmospheric god-rays, volumetric fog tweaks, wetness, ripple, footprint decals) —
  authored in Godot (MIT project code).

| VFX | Source | License | Acquirable? |
|---|---|---|---|
| Shader library | Godot Shaders (Asset Library) | MIT | ✅ me (in-editor/Stage 0) |
| Water shaders | Tidewater Lite | MIT | ❌ You (free zip) |
| Particle sprites | Poly Haven / Kenney / Quaternius | CC0 | Mixed (Quaternius ✅ me) |
| Custom shaders | Authored | MIT (ours) | ✅ me |

---

## 8. PBR textures & materials

- **Poly Haven** (https://polyhaven.com/textures) — CC0, 850+ sets, up to 8K, full map sets. **Primary.**
- **ambientCG** (https://ambientcg.com) — CC0, 2800+ materials, up to 8K, ships `.blend`. **Also mirrored
  on GitHub** (https://github.com/zuujis-cc0/ambientcg-plain-textures, CC0) → **I can clone this for
  1K/2K plain textures myself.**
- **3DTextures.me** — CC0. **ShareTextures** — "custom CC0" (no redistribution of files). **cgbookcase** — CC0.
- **Megascans (Fab)** — photoreal scanned surfaces, free, Fab Standard → best for hero realism.
- Compress to **KTX2 (Basis Universal)** before shipping (GPU-compressed VRAM; 4–8× savings).

| Textures | Source | License | Acquirable? |
|---|---|---|---|
| Ground/rock/wood/fabric/leaf | Poly Haven | CC0 | ❌ You |
| Materials + HDRIs | ambientCG (site) | CC0 | ❌ You (hi-res) |
| Plain CC0 textures (1K/2K) | ambientCG GitHub mirror | CC0 | ✅ me (clone) |
| Photoreal surfaces | Megascans/Fab | Fab Standard | ❌ You |

---

## 9. HDRIs, sky & lighting

- **Poly Haven HDRIs** (990+, CC0, 1K–16K EXR/HDR) — sunrise/sunset/overcast/night/clear. Core for IBL.
- **ambientCG HDRIs** (420+, CC0).
- **Godot's built-in Sky** (PhysicalSky/Volumetric sky) for procedural day-night; HDRIs for static moods
  + reflections. Both are fine; HDRIs give instant realism.
- I clone ambientCG mirror for some; you provide Poly Haven HDRIs (or I can also pull a few via the
  Poly Haven API if you authorize a small fetch script run on your machine).

---

## 10. Shaders & post-processing

- **Godot Shaders Library** (MIT) — water, fog, sky, particles, CanvasItem. Installed via Asset Library.
- **Tidewater** (MIT Lite) — water.
- **Custom post stack** (authored, MIT): ACES/AgX tonemapping, vignette, subtle film grain, lens
  chromatic aberration (viewfinder only), bloom, SSSR/SSAO, volumetric fog, TAA/FSR upscaling.
- All project shader code is MIT (ours).

---

## 11. Fonts & UI

- **Google Fonts** (OFL — open, free, commercial OK, attribution optional) for UI type. Avoid NC fonts.
- **Kenney UI pack** (CC0) for icons/UI bits if needed (you provide, or I clone if a GitHub mirror exists).
- Keep a single type scale + 4px grid per the `unslop` skill (PLAN §/UI).

---

## 12. ASSETS YOU MUST ACQUIRE — and how to hand them to me

For each, do the steps, then drop files into the repo at the given path and tell me. I will import,
optimize, rig/animate, and integrate. **Everything goes under `assets/incoming/` (gitignored as raw
vendor; final optimized assets live in `assets/` / `res://`).**

### 12.1 Poly Haven — textures, HDRIs, prop models (CC0)
- **What:** ground (rock/dirt/grass/mud/sand/leaf-litter/snow), cliff/rock, bark, water; HDRIs for
  clear/overcast/sunset/night; a few rock/log/branch `.blend` props.
- **Where:** https://polyhaven.com (textures `/textures`, hdris `/hdris`, models `/models`).
- **How to acquire:** free, no account needed for direct download (or install the Poly Haven Blender
  add-on and bulk-fetch). Download **2K for most, 4K only for hero surfaces**.
- **How to provide:** unzip into `assets/incoming/polyhaven/<textures|hdris|models>/`. (Optional: run the
  Blender add-on and export `.blend` sets, then point me at the folder.)

### 12.2 Megascans / Fab — photoreal environment (Fab Standard, FREE as of Nov 2026)
- **What:** realistic rock, cliff, ground, foliage, bark, moss, asphalt, concrete scans. *This is the
  biggest realism win* — claim a curated set, not all 23k.
- **Where:** https://www.fab.com → search "Megascans", filter **Free**; or the Quixel seller page.
- **How to acquire:** create/login to Epic account → claim free listings to your library → download via
  Fab website or Epic Games Launcher. **Check each listing's license = "Standard" (any engine).** Keep a
  screenshot of the license line + date.
- **How to provide:** unzip into `assets/incoming/fab/megascans/`.

### 12.3 Sketchfab — realistic animal reference scans + props (CC0 / CC-BY only)
- **What:** Digital Life 3D / Smithsonian / Cleveland Museum CC0 animal scans (for retopo/reference);
  environment props you like (CC0 or CC-BY).
- **Where:** https://sketchfab.com → filter **Downloadable**, license **CC0** or **CC BY**. **Never**
  CC-BY-NC, CC-BY-ND, or Editorial.
- **How to acquire:** free account → download GLB. For CC-BY, copy the attribution text.
- **How to provide:** `assets/incoming/sketchfab/<models>/` + a `credits.txt` (model URL + license).

### 12.4 freesound — audio (CC0 / CC-BY only)
- **What:** wind layers, streams, insect choruses, bird calls, footsteps per material, equipment clicks,
  shutdown sounds; wildlife vocalizations (verify license per clip).
- **Where:** https://freesound.org → set license filter to **CC0 + CC BY** (exclude NC).
- **How to acquire:** free account → download WAV. For CC-BY keep attribution.
- **How to provide:** `assets/incoming/audio/` + `attribution.csv` (filename, URL, author, license).

### 12.5 Mixamo — humanoid only (optional, if we add an NPC/ranger)
- **What:** rigged character + animations (bipedal humanoids). **Not for animals.**
- **Where:** https://www.mixamo.com (Adobe ID, free).
- **How to acquire:** auto-rig/upload → download FBX. Embed; don't redistribute raw.
- **How to provide:** `assets/incoming/mixamo/` (only if needed).

### 12.6 Kenney — CC0 game art (easy)
- **What:** Nature Kit, Animal Pack, UI bits, simple props for blockout.
- **Where:** https://kenney.nl/assets.
- **How to acquire:** free download (CC0, no login needed).
- **How to provide:** `assets/incoming/kenney/`.

### 12.7 Quaternius — stylized nature + filler animals (CC0 older / QAL new)
- **What:** Stylized Nature MegaKit, Ultimate Nature, Ultimate Animated Animal Pack (distant wildlife).
- **Where:** https://quaternius.com / itch.io.
- **How to acquire:** free (CC0 older packs; new packs under QAL — free commercial, no raw redistribution).
- **How to provide:** `assets/incoming/quaternius/` (or I clone the CC0 GitHub mirror myself).

### 12.8 Tidewater — Godot water shaders (MIT Lite)
- **What:** Tidewater Lite (12 presets, MIT).
- **Where:** https://csaf.itch.io/tidewater-godot.
- **How to provide:** `assets/incoming/tidewater/` (free download).

---

## 13. Assets I will fetch myself (GitHub-hosted, verified)

| Asset | Repo / source | License | Status |
|---|---|---|---|
| ambientCG plain textures | `github.com/zuujis-cc0/ambientcg-plain-textures` | CC0 | ✅ verified present |
| Quaternius CC0 showcase | `github.com/trebeljahr/quaternius-showcase` | CC0 (older) | ✅ verified present |
| Terrain3D | `TokisanGames/Terrain3D` | MIT | ✅ cloned (vendor) |
| LimboAI | `limbonaut/limboai` | MIT | ✅ cloned (vendor) |
| Phantom Camera | `ramokz/phantom-camera` | MIT | ✅ cloned (vendor) |
| Godot Shaders Library | Godot Asset Library (id 4890) / godotshaders.com | MIT | Fetch in Stage 0 (verify GitHub path then) |

I will clone the two verified mirrors into `assets/` during Stage 0/7 and convert to KTX2/optimize.

---

## 14. Tracking manifest (fill as you acquire)

Keep `assets/incoming/MANIFEST.csv`:

```csv
asset_name,source,license,url,credit_needed,acquired_by,integrated,notes
rock_cliff_01,polyhaven,CC0,https://polyhaven.com/textures/rockcliff,no,you,no,
fox_call_03,freesound,CC-BY,https://freesound.org/s/406900,Yes (author+link),you,no,attribution.csv
```

Run a license check before each integration: **reject anything CC-BY-NC / CC-BY-ND / UE-only.**

---

## 15. Integration pipeline (what I do with provided assets)

1. **Ingest** → `assets/incoming/<cat>/<src>/` (raw, gitignored).
2. **Audit** → verify license against MANIFEST; reject excluded licenses; record CC-BY credits.
3. **Optimize** → textures → KTX2 (BasisU); models → decimate/LOD; audio → trim/normalize to OGG.
4. **Rig/animate** (animals) → Blender 5.3 headless: retopo scan → skeleton → weight → keyframes.
5. **Export** → `.blend`/`.glb` (Godot native import) + `.import` settings; audio → `res://audio/`.
6. **Place** → into `res://world/`, `res://wildlife/`, `res://audio/` with LODs, colliders, materials.
7. **Credit** → compile `CREDITS.md` (CC-BY + CC0 "appreciated" notes) for the final build.

---

## 16. Risks & open items

- **Hero wildlife is custom-Blender work** (brief-mandated + no free realistic alternative). This is the
  largest art effort; Stage 7 budget reflects it. CC0 museum scans reduce anatomy risk.
- **Megascans free status** is time-limited in wording ("free as of Nov 2026"). **Claim now**; keep
  license screenshots. If it reverts to paid, we keep what we claimed.
- **freesound vocalization licensing** is mixed — treat downloads as CC-BY unless explicitly CC0; we
  synthesize key calls as backup.
- **Mixamo humanoid-only** — no help for animals; do not plan animal motion around it.
- **Network egress** means I cannot pull externals; the `assets/incoming/` drop-off workflow is required.
- **Quaternius QAL** forbids redistributing raw files — fine (we ship inside the game), but we must not
  re-upload them to a public repo as assets.

---

*Researched Dec 2026. Companion to `PLAN.md`, `SKILLS_INVENTORY.md`, `research/REPOSITORY_RESEARCH.md`.*
