# WILD FRAME — Development Plan

> A large-scale, realistic, first-person wildlife photography game.
> This document is the **research-backed, staged plan** for the project. It is presented for
> human review before any implementation begins (per the brief's "stop for my review" gate).
> Research backing lives in `research/REPOSITORY_RESEARCH.md`; selected skills in
> `SKILLS_INVENTORY.md` and `.skills/`.

---

## 0. Executive summary

WILD FRAME is a first-person wildlife photography game built in **Godot 4.7.2-stable** (verified to
exist as a release tag), with all custom 3D assets authored in **Blender 5.3** and imported natively.
The player explores a ~16 km² reserve
across multiple ecosystems, tracks and observes wildlife whose behavior is simulated with behavior
trees + hierarchical state machines, and captures photographs with a **genuinely functional** camera
whose settings (focal length, aperture, shutter, ISO, focus, white balance, stabilization) physically
affect the resulting image. A career loop of assignments, evaluation, rewards, and upgrades drives
exploration and mastery.

The build proceeds through **10 stages**, each with objectives, a complete functional system,
verification, visual inspection, bug-fixing, a stage report, and a known-limitations list. A final
audit stage independently verifies every claim.

### Decisions locked at review (2026-12-04)
1. **Engine = Godot 4.7.2-stable** (chosen over Bevy 0.20.1: Godot imports `.blend` natively, has the
   mature Terrain3D/LimboAI/Phantom Camera ecosystem this game needs, runs headless for tests/exports,
   and is MIT). Verified the 4.7.2-stable tag exists.
2. **Art direction = stylized-realistic PBR** (confirmed sufficient to meet the master vision).
3. **Platform = PC / Windows** (primary export target; development cross-platform). A Windows export
   preset is configured in Stage 0; target spec defined in Stage 2.
4. **Hot-path language = GDScript-first**, dropping to **GDExtension (C++/Rust) only where profiling
   proves necessary** (flocking/perception for hundreds of animals). Gameplay stays in GDScript behind
   clean interfaces so hot paths can be swapped without rewriting systems.
5. **Licensing = personal project.** All adopted deps are MIT/MPL-2.0/CC0 regardless; we still avoid
   Unreal-restricted assets (e.g. Quixel) and keep `unslop` attribution if adapted.
6. **Stage 7 art scope = 8–10 fully custom-rigged hero animals first** (see §8.3 for the roster).
7. **No Stage 0 yet** — this revision is planning-only; implementation begins only after the next review.

**Core experience priority (do these first, in order):** first-person movement → large-world
foundation → realistic environments → wildlife simulation → camera photography. Then expand
progression, immersion, and polish.

### Honest scope note
"AAA" here means *premium, coherent, immersive, and functionally complete* — not photoreal cinema.
A single agent cannot out-produce a studio art team. We target a **stylized-realistic PBR** art
direction with strong art direction, custom Blender animals/equipment, CC0 PBR textures (ambientCG),
and high-quality lighting/post-processing. The **gameplay simulation** (AI, photography, world) is
where we invest the most engineering, because that is what the brief weights most heavily and what
differentiates the game from a "walking simulator."

---

## 1. Technology & architecture

### 1.1 Stack
| Layer | Choice | Rationale |
|---|---|---|
| Engine | **Godot 4.7.2-stable** (pinned) | MIT, native `.blend` import, strong 4.x rendering, good addon ecosystem. Verified release tag exists. |
| Language | GDScript first | Fast iteration for game logic; all gameplay/system code in GDScript. |
| Hot paths | GDExtension (C++/Rust via `godot-rust/gdext`) **only if profiling demands** | Flocking/perception for hundreds of animals — swapped in behind interfaces, not a rewrite. |
| Platform | **PC / Windows** (primary) | Windows export preset; dev cross-platform (Linux/Windows). Min spec set in Stage 2. |
| Terrain | Terrain3D (MIT) | Large continuous terrain, LODs, foliage instancing. |
| AI | LimboAI (MIT) | Behavior trees + HSM with editor/debugger. |
| Camera | Phantom Camera (MIT) | Cinematic framing, viewfinder helpers. |
| Assets | Blender 5.3 → `.blend` → Godot | Required custom-asset pipeline. |
| Textures | ambientCG (CC0) + custom bakes | License-clean PBR. |
| Audio | CC0 / properly licensed banks | License-clean. |
| VCS | Git (this branch) | Already on `arena/805cd4b1-wild-frame-02`. |

### 1.2 Modular architecture (clearly separated systems)
```
res://
  core/            # app bootstrap, autoloads, signals, event bus, RNG, time
  world/           # terrain, biome defs, vegetation, water, streaming, props, POIs
  player/          # controller, camera rig, equipment, footsteps, noise, stamina
  wildlife/        # species framework, AI (LimboAI tasks/HSM), perception, spawning, flocks
  photography/     # camera model, capture pipeline, post-fx, evaluation, gallery
  progression/     # assignments, scoring, rewards, upgrades, field guide, journal, stats
  ui/              # theme, HUD, menus, gallery, map, field guide, assignment board
  audio/           # buses, ambient layers, vocalizations, equipment sfx, spatial config
  save/            # save/load schema, serialization, versioning
  data/            # resources: species, lenses, assignments, biome configs (`.tres`/`.json`)
  addons/          # Terrain3D, limboai, phantom_camera (pinned)
  tests/           # gdscript unit + integration tests (run headless)
```

A central **EventBus** (autoload `Signals`) decouples systems (e.g., `wildlife_alerted`,
`photo_captured`, `assignment_updated`, `day_phase_changed`, `weather_changed`). No system reaches
into another's internals; they communicate through typed signals and `Resource` data.

---

## 2. Large open world (§4)

### 2.1 World model
- A **single continuous Terrain3D heightmap** (~4 km × 4 km playable core, expandable; Terrain3D
  supports up to 65.5×65.5 km) defines the reserve's relief.
- **Biome masks** (splat/weight maps) drive vegetation, ground material, and wildlife spawning:
  dense forest, woodland, open grassland/savannah, wetlands/marsh, riverbanks, lakes, mountains/rocky,
  valleys/cliffs, dense undergrowth.
- **Hand-authored landmarks** over the procedural base: scenic overlooks, hidden glades, wildlife
  hotspots, ranger camp, observation towers, ranger station, trails, remote regions with rare spawns.
- **GPS-style world map** reveals discovered regions; undisclosed areas stay fogged.

### 2.2 Generation & placement
- Author heightmaps + biome masks in **Gaea (gaea-godot)** or World Machine-style export, import into
  Terrain3D. Keep a deterministic seed + manual sculpting pass for "designed, not stretched" feel.
- Vegetation via Terrain3D foliage instancing + Godot `MultiMesh` with density/biome rules and LODs;
  pseudo-random but seeded placement with hand-tuned clusters near water/forest edges.
- Distant scenery: impostor billboards (Terrain3D shadow impostor) + sky/atmosphere; parallax
  mountain silhouettes at the horizon.

### 2.3 Streaming & performance (§4, §15)
- Terrain3D already provides mesh LODs and foliage LODs/impostors.
- **Region manager** (our system): divide the world into cells; load/unload prop, wildlife, and
  detail vegetation sets by distance to the player; keep terrain always resident.
- Occlusion culling via `Occluder` nodes in dense areas; `VisibleOnScreenNotifier3D` for spawn gates.
- Target: steady 60 fps on a mid-range discrete GPU at 1080p; scale to 4K via quality presets.

---

## 3. True first-person gameplay (§5)

### 3.1 Controller
- State-machine FPS controller (reworked from Jeh3no reference, not vendored): **Idle, Walk, Sprint,
  Crouch, Careful/Step, Air, Interact, Photo, Binoculars**.
- Smooth acceleration/deceleration, terrain-aware slope handling, head-bob (subtle), landing/step
  camera motion, look-ahead when moving.
- **Noise model:** each movement state emits a noise level (crouch ≈ silent, careful ≈ low, walk ≈
  medium, sprint ≈ high) that wildlife perception consumes. Sprinting through dry grass is loud;
  crouch-walking through a stream is quiet.
- **Stamina** for sprint; recover while walking/crouching/standing.

### 3.2 Equipment & presence
- First-person rig with **physically presented equipment**: camera body + lens (raised/lowered with
  smooth animations), binoculars, tripod (deployable), map, water bottle.
- **Raise/lower** transitions; the camera occludes the world view (true viewfinder) when active.
- Footstep audio + decals vary by ground material (terrain texture sample under the player).
- Interaction system: field equipment, camps, info boards, photo stations, telescopes at towers.

### 3.3 Observation tools
- **Binoculars:** zoom + stabilize, reveal distant animals with a "identified" tag when held long
  enough; feeding the field guide.
- **Telescopes** at towers: fixed high-magnification scouting.

---

## 4. Wildlife simulation & AI (§6)

### 4.1 Framework
- **Species resource** (`SpeciesResource`) defines: model, rig, size, diet, habitat prefs, social
  structure, activity curve (day/night), flee threshold, curiosity, vocalizations, rarity, behavior
  set.
- Each animal instance = a `Creature` node holding state (energy, thirst, alertness, position memory)
  + a **LimboAI Behavior Tree** + **Hierarchical State Machine** for alert levels
  (Calm → Curious → Suspicious → Alert → Flee/Hide).

### 4.2 Perception (multi-modal)
- **Sight:** FOV + range + line-of-sight raycast; reduced by foliage/weather/night; the player's
  *visible silhouette* scales with movement speed, stance (crouch smaller), and contrast vs background.
- **Sound:** listens to the global **NoiseBus** events (player footsteps, equipment, shutter,
  vehicles). Loud/fast = detected sooner.
- **Smell/wind:** wind direction vector; animals upwind of the player detect sooner, downwind later.
- **Approach direction:** being approached from the front (in FOV) vs flank/rear changes reaction.
- Perceived threat → raises alert; animals **investigate** disturbances, then flee/hide/become alert.

### 4.3 Behaviors (behavior-tree tasks, species-specific)
- Roam/territory patrol, graze/browse, drink at water, rest/sleep, social grooming, herd/flock
  movement (boids: separation/alignment/cohesion), predator stalking/hunting, prey flight, cautious
  approach to investigate, vigilance scanning, dust/water bathing, mating/play displays.
- **Day/night + weather** modulate: nocturnal species active at night; rain suppresses sound travel
  and sight; heat drives midday resting.
- **Dynamic encounters:** rare species spawn in remote regions with low probability; "diamond"
  behaviors (rare interactions) flagged for bonus scoring.

### 4.4 Scale & performance
- Target **150–400 active animals** across the reserve via region streaming + LOD/impostor animals at
  distance; perception culled by distance. Hot loops profiled; GDExtension only if needed.

---

## 5. Real photography & camera simulation (§7) — the core mechanic

This is the differentiator. The camera is a **simulated optical system**, not a UI overlay.

### 5.1 Camera model (data-driven)
`CameraSpec` resource per body/lens: sensor size, focal length range (e.g., 24–600 mm superzoom),
max aperture per zoom step, minimum focus distance, IS rating, burst cap. Player selects body + lens;
zoom changes effective focal length.

### 5.2 Parameters that genuinely affect the image
| Parameter | Real effect implemented |
|---|---|
| **Focal length** | FOV via `FOV = 2·atan(sensorHeight / (2·f))`; longer = narrower FOV, more reach, more apparent subject size, more camera shake. |
| **Aperture (f-stop)** | Drives **depth of field**: Godot `Camera3D` DOF `focus_distance` + bokeh; narrow aperture (f/2.8) = shallow DoF (blurred bg), narrow f-stop number meaning; wide (f/11) = deep focus. |
| **Shutter speed** | **Motion blur**: subject speed vs 1/t; too slow for a moving animal → blurred capture (custom motion-vector post or effective sharpness reduction). Also affects handheld shake at slow speeds. |
| **ISO** | **Image noise/grain** scaled by ISO; high ISO rescues dark scenes but adds grain. |
| **Exposure compensation** | Scales final exposure; over/under exposure visibly clips highlights/shadows. |
| **White balance** | Color-temperature multiplier on RGB (tungsten/daylight/shade/auto). |
| **Focus (AF/MF, distance, points)** | If focus distance ≠ subject distance → **subject out of focus** (blurred). AF tracks a focus point / subject; MF manual. Focus breathing + focus pull animation. |
| **Image stabilization** | Damps handheld micro-shake; reduces blur from slow shutter / long lens. |
| **Burst** | N captures with slight pose/variation; pick the best. |

### 5.3 Capture pipeline (actual implementation)
1. On shutter: freeze a **capture Viewport** at current camera transform + parameters.
2. Render to an `Image` (`viewport.get_texture().get_image()`); also keep a live ViewportTexture for the Viewfinder.
3. Apply the optical model as a **post-processing chain** ordered: white balance → exposure → DOF
   (if subject outside focus range, blur it) → motion blur (if shutter < subject-speed threshold) →
   ISO grain → vignette/lens distortion/CA cosmetic → stabilization jitter.
4. Produce a `Photo` resource: the `Image`, EXIF-like metadata (all settings), thumbnail, timestamp,
   world position, and a **subject record** (what was framed).
5. Store in gallery (disk + `Resource`/JSON index); review, favorite, submit.

The result is **materially different** for good vs bad operation: a 1/2000s, f/4, focused-on-eyes,
ISO-400 shot of a running cheetah at 400 mm is sharp and framed; a 1/15s, f/11, misfocused, ISO-6400
shot is a blurred, noisy, clipped mess. Settings are never decorative.

### 5.4 Photograph evaluation (§7 scoring)
On capture (and on submission), analyze the `Image` + metadata:
- **Sharpness/focus:** gradient variance / edge contrast within the subject bounding box (from the
  subject record); low = soft.
- **Exposure/lighting:** histogram mean + clipping ratio.
- **Composition:** rule-of-thirds / leading-lines / negative space from subject position; eye-level
  and low-angle bonuses.
- **Subject visibility & framing:** bounding-box size, occlusion, centrality, background clutter.
- **Distance & safety:** closer (within species comfort) scores higher but triggers disturbance
  penalty if too close.
- **Species ID & behavior:** matched from the subject record; rare species and "active" behaviors
  (hunting, flight, interaction) score higher.
- **Rarity & difficulty:** species rarity × conditions (low light, weather, distance, movement).
- **Environmental storytelling:** weather/time/landmark in frame.
- Output a **0–100 score + breakdown + star rating + tips** ("subject soft — use faster shutter").
  Tips are generated from the specific failure modes detected, teaching the player.

---

## 6. Career & gameplay loop (§8)

**Explore → Discover → Observe → Track → Photograph → Evaluate → Submit → Earn → Upgrade → Explore further**

- **Assignments:** photography briefs (species X in behavior Y, time window, composition constraint),
  research contracts, species-documentation tasks, behavior challenges, rare-encounter hunts, timed
  assignments, exploration objectives, advanced goals.
- **Scoring & rewards:** photo score → credits + reputation; thresholds unlock equipment.
- **Upgrades:** new camera bodies, lenses (wider reach, faster aperture), stabilizers, hides,
  vehicle, drone (optional), field guide tiers.
- **Field guide:** auto-filled species entries from sightings (taxonomy, habitat, behavior notes,
  best-times, sample photos).
- **Tracking & records:** tracks/prints/scat as world objects that reveal species + recency;
  observation log per animal.
- **Journal & gallery:** favorites, collections, photo-of-the-day, story progression.
- **GPS map:** discovered regions, hotspots, POIs, assignment locations.
- **Inventory & stats:** gear,准确率, species count, rare finds, distance traveled.

The loop is **open**: assignments guide but never force; free exploration is always rewarded
(discoveries, rare sightings, ambient beauty).

---

## 7. World immersion (§9)

- **Day/night cycle:** real-time or accelerated clock; sunrise/sunset color grading; moving sun +
  moon; SDFGI/VoxelGI for bounce; dynamic sky.
- **Weather:** clear, overcast, fog, rain, wind, storm — affects light, sound travel, animal
  behavior, and photo conditions. Wind drives vegetation sway and affects scent detection.
- **Atmosphere:** Volumetric fog, height fog, distance haze, dust/haze near ground.
- **Water:** lakes/rivers with reflective/refractive shaders, flow, ripples, shoreline wetness.
- **Audio:** layered ambient (wind, insects, birds, distant animals), wildlife vocalizations tied to
  AI events, spatial 3D audio, footsteps/equipment/shutter sounds. Calm, unpredictable, alive.

---

## 8. Visual quality & Blender 5.3 asset pipeline (§2, §10)

### 8.1 Art direction
Stylized-realistic PBR: believable anatomy and materials, cohesive palette, cinematic lighting,
natural color grading, atmospheric depth. **Avoid:** cartoon looks, flat lighting, repetitive
vegetation, obvious procedural repetition, AI-generic assets.

### 8.2 Blender 5.3 workflow (required)
- **Models:** wildlife (anatomical detail), player gear (camera bodies, lenses, binoculars, tripod),
  terrain props (rocks, trees, vegetation, structures, towers, camps, vehicles), via Blender.
- **Rigs & animation:** skeletal rigs, weight painting, walk/run/graze/flee/idle/alert cycles;
  deformation (muscle/fur via appropriate modifiers/maps).
- **Pipeline:** organized `.blend` source per asset → optimized game-ready export (LODs, merged
  meshes, baked normals/AO, atlas UVs, collision geometry) → Godot `.blend`/`.glb` import.
- **Batch/headless:** Blender run via `blender --background --python export_script.py` for CI exports
  and procedural variations (no GUI needed in this environment).
- **Texture/LOD tooling:** bake in Blender; generate LODs (manual or via addon); verify polygon
  budgets per asset class.

### 8.3 Asset inventory (initial)
- **Hero animal roster (8–10 fully custom-rigged in Stage 7)** — chosen for ecological variety and
  predator/prey dynamics across the reserve's biomes:
  1. **Red Fox** — small predator/omnivore; denning, rodent hunting, curious, crepuscular.
  2. **Eurasian Lynx** — apex solitary predator; stalking/ambush; *rare, skittish* (rare-encounter target).
  3. **Roe Deer** — mid grazer/browser; does+fawns herds, alert sentinels, flighty.
  4. **Red Deer (Elk)** — large grazer; bachelor groups, autumn rut (vocal/antler), wary.
  5. **Moose (Eurasian Elk)** — largest grazer; solitary + calf, aquatic vegetation, powerful.
  6. **Wild Boar** — large omnivore; sounders, rooting, nocturnal, defensive if threatened.
  7. **European Hare** — small prey; bolt/zig-zag flight, spring "boxing", high vigilance.
  8. **Grey Heron** — wading bird; stand-fishing, slow stalk, wetland specialist, flight.
  9. **White-tailed Eagle** — raptor; soaring, fishing, nest (aerie), large, *rare*.
  10. **Mallard (waterfowl)** — flocking dabblers; flight, wetland; good flocking/parallax demo.
  - Each with skeletal rig + 4–8 animations (idle, walk, run, graze/forage, alert, flee, species-specific
    such as rut/fish-strike/boxing) and a tuned `SpeciesResource` (habitat, sociality, activity curve,
    flee threshold, vocalizations, rarity).
  - **Stage 3** bootstraps AI on a 3–4 animal subset (roe deer, red fox, hare, heron) as testbeds before
    the full custom rigs arrive; the remaining species are content-expanded in Stage 8.
- Player: camera body + 2 lenses, binoculars, tripod, backpack, map.
- Environment: 6–10 tree species, shrubs/grass/reeds (instanced), rocks (3 sizes), fallen logs,
  water plane shader, camps/tower/station, trails, signage, hides.
- VFX: dust, water splash, footprints, particles for weather.

### 8.4 Custom vs external
Custom Blender assets for hero/character/equipment and signature props. CC0 (ambientCG) PBR
materials + Megascans-style only where license permits (note: Quixel is Unreal-restricted — **avoid**).
No reliance on primitive placeholders as final visuals.

---

## 9. UI/UX (§11)

- **HUD (quiet chrome):** minimal viewfinder overlay (settings, focus reticle, grid, histogram),
  stamina, compass/GPS, current assignment chip, subtle alerts. Apply `unslop` principles: one accent,
  tinted neutrals, real data, no glow/gradient-text/emoji labels.
- **Menus:** main, pause, **photo review gallery** (lightbox, metadata, score, tips), **field guide**,
  **assignment board**, **map**, **inventory/loadout**, **stats/journal**, settings (graphics/audio/
  controls/accessibility).
- **Theme:** a single `wf_theme.tres` + Control scenes; consistent type scale, spacing grid, icon set
  (line icons). Crafted, not generic.

---

## 10. Audio (§9, §11)

- Bus layout (master/music/ambient/sfx/voice), limiting/compression for polish.
- Layered ambient beds cross-faded by biome/time/weather; positional 3D for animals/water/equipment.
- Vocalization system tied to AI (calls on alert, mating, flock coordination).
- Equipment: shutter, lens zoom, footsteps (material-based), clothing rustle, tripod deploy.

---

## 11. Save/load (§11)

- Save schema versioned (`save/v1`); stores progress, discoveries, gallery index + photos, field
  guide, assignments state, upgrades, stats, settings, world seed.
- Serialization via Godot `Resource`/ConfigFile/JSON; atomic writes; cloud/local optional.
- Backward-compatible migration path for schema changes.

---

## 12. Performance & streaming (§4, §11, §15)

- Region streaming manager (§2.3), LODs everywhere, instanced vegetation, occlusion, impostors.
- Quality presets (Low/Med/High/Ultra) scaling shadows, GI, fog, vegetation density, animal count.
- Headless profiling harness; per-stage perf budget checks; frame-time telemetry in dev build.

---

## 13. Development stages & quality gates

Each stage: **Objectives → Implement (complete functional system) → Test/Verify → Visual inspect →
Bug-fix → Stage report → Known limitations.** Stage boundaries pass through the `human-gate` review.
Verification is evidence-based (headless tests, screenshots, forensics) — never "it should work."

### Stage 0 — Foundations & setup
- Pin **Godot 4.7.2-stable**; configure **Windows** export preset (primary) + Linux dev preset.
- **Addon compatibility verification (critical for 4.7.2):** Terrain3D, LimboAI, and Phantom Camera
  must compile/run against 4.7.2. Verify each addon's supported-version matrix; if an addon lags 4.7.2,
  pin the compatible addon branch or implement the minimal missing piece (never silently downgrade Godot).
  Document results in `docs/CODEBASE_MAP.md`.
- Scaffold `res://` architecture; wire `.skills/`; add `karpathy-coder` pre-commit.
- Adopt Terrain3D/limboai/phantom-camera as pinned addons (Asset Library or submodule, **not** the
  `research/vendor` copies). Author first project skill `wf-godot-conventions`.
- Establish `docs/CODEBASE_MAP.md`, licensing manifest, CI smoke test (headless boot).
- **Gate:** project boots to an empty lit scene; tests run green; skills load.

### Stage 1 — First-person core & movement
- State-machine controller, camera rig, footsteps, noise model, stamina, crouch/sprint, terrain-aware
  slopes, head-bob, equipment raise/lower stubs, interaction stub.
- **Verify:** movement feel, noise values emitted, slope handling, no clipping. HUD theme stub.
- **Gate:** smooth, believable FP movement in a test arena.

### Stage 2 — Large world & terrain
- Terrain3D terrain from authored heightmap; biome masks; vegetation distribution + LODs; water
  (lake/river); landmarks (camp, tower, trails, overlooks, hidden glades); region streaming manager;
  GPS map skeleton.
- **Verify:** world loads in regions, perf within budget, biomes distinct, no pop-in explosions.
- **Gate:** a traversable, believable large reserve with multiple ecosystems.

### Stage 3 — Wildlife AI foundation
- Species framework + `Creature` + LimboAI BT/HSM; perception (sight/sound/wind); flagship species
  (3–4) with graze/drink/rest/flee/investigate/herd; day/night activity; flocking; spawn manager.
- **Verify:** animals behave plausibly, react to player distance/noise/wind, flee appropriately; no
  repetitive loops (behavior-tree coverage tested).
- **Gate:** wildlife feels alive and responds intelligently.

### Stage 4 — Photography system (the core)
- Camera model + capture pipeline + post-fx chain (WB→exposure→DOF→motion blur→ISO→cosmetic→IS);
  viewfinder HUD; AF/MF; burst; gallery + review; **evaluation/scoring + tips**.
- Written with `zero-hallucination-coder` discipline (no invented APIs).
- **Verify:** captured images visibly differ by settings (focus, exposure, DoF, motion, ISO); scoring
  matches ground truth in scripted tests; tips correct.
- **Gate:** photography is a real, learnable simulation — not a cosmetic UI.

### Stage 5 — Progression & gameplay loop
- Assignments, scoring→rewards, upgrades/unlocks, field guide, tracking records, journal, gallery
  favorites, GPS map discovery, inventory, stats, save/load.
- **Verify:** full loop end-to-end; save/load round-trips; no soft-locks.
- **Gate:** a complete, non-repetitive gameplay loop.

### Stage 6 — Immersion systems
- Day/night cycle + lighting; weather (rain/fog/wind/storm); dynamic sky/clouds; wind-driven
  vegetation; water shaders; ambient + spatial audio + vocalizations.
- **Verify:** time/weather change world visibly + audibly; animals/photo conditions respond.
- **Gate:** world feels peaceful, unpredictable, alive.

### Stage 7 — Visual & art pass (Blender 5.3)
- Produce custom animal/equipment/prop Blender assets; rigs/animations; PBR materials; LODs;
  import + validate. Lighting, post-processing, color grading, shadows, atmosphere. `unslop` UI craft
  pass. Headless Blender export pipeline in CI.
- **Verify:** assets meet poly/texture budgets; animations loop cleanly; visual direction coherent;
  no AI-generic look.
- **Gate:** premium, coherent visual identity.

### Stage 8 — Content expansion
- More species + behaviors, biomes/POIs, assignment variety, rare encounters, secrets, advanced
  photography goals, equipment tiers.
- **Verify:** content integrates without regression; balance pass.
- **Gate:** depth and replayability.

### Stage 9 — Final audit & hardening
- **`agent-run-forensics`** over full history: evidence-backed "what was built and verified."
- Full playthrough; perf profiling; bug-fixing; QA gate; accessibility/UX pass; **known-limitations
  doc**; acceptance-criteria checklist.
- **Gate (`human-gate`):** sign-off only after every acceptance criterion is evidenced or honestly
  marked as a known limitation.

---

## 14. Risk register

| Risk | Mitigation |
|---|---|
| "AAA" expectation vs single-agent art capacity | Stylized-realistic PBR + strong direction; invest engineering in simulation; set honest scope. |
| Blender 5.3 + environment constraints (no GPU GUI) | Headless `blender --background --python` for all asset/export work; author logic/code here, bake assets in CI/workstation. |
| Large-world streaming complexity | Terrain3D for terrain; custom region manager for props/wildlife; perf budgets per stage. |
| Wildlife AI feels scripted | Behavior trees + HSM + utility scoring + perception; test coverage of states; avoid fixed loops. |
| Photography "feels fake" | Real optical math in post chain; scripted verification that settings change output. |
| Scope creep across 10 stages | Stage gates + `human-gate`; YAGNI (Ponytail check) via `karpathy-coder`. |
| Licensing | All adopted deps MIT/MPL-2.0/CC0; manifest tracked; Quixel/Unreal-restricted avoided. |

---

## 15. Acceptance criteria (primary)

1. **World scale & realism:** traversable multi-biome reserve (km-scale), distinct ecosystems,
   landmarks, streaming with no jarring pop-in.
2. **First-person immersion:** smooth, terrain-aware movement; equipment physically present; noise
   affects wildlife.
3. **Wildlife behavior:** animals roam/graze/flee/herd/hunt; react to sight/sound/wind/distance/
   stance; day/night + weather variation; no obvious repetition.
4. **Photography depth:** settings physically affect the image; evaluation scores correctly; tips teach.
5. **Visual quality:** custom Blender assets, PBR, cinematic lighting, coherent direction, no
   generic-AI look.
6. **Gameplay quality:** complete Explore→…→Upgrade loop; assignments, progression, field guide,
   gallery, save/load; open exploration rewarded.
7. **Verification:** every claim evidenced; final audit passes `human-gate`.

---

## 16. Review decisions (locked)

Resolved from the 2026-12-04 review; carried into implementation when Stage 0 begins:

| # | Question | Decision |
|---|---|---|
| 1 | Engine | **Godot 4.7.2-stable** (verified release tag). Chosen over Bevy 0.20.1 for native `.blend` import, the Terrain3D/LimboAI/Phantom Camera ecosystem, and headless test/export runs. |
| 2 | Art direction | **Stylized-realistic PBR** — confirmed sufficient to meet the master vision. |
| 3 | Platform | **PC / Windows** (primary export); dev cross-platform. |
| 4 | Hot-path language | **GDScript-first**; GDExtension (C++/Rust) only where profiling demands, behind clean interfaces. |
| 5 | Licensing | **Personal project**; all deps already MIT/MPL-2.0/CC0; still avoid Unreal-restricted assets; keep `unslop` attribution if adapted. |
| 6 | Stage 7 art scope | **8–10 fully custom-rigged hero animals** (roster in §8.3). |
| 7 | Next step | **Refine plan further** — no Stage 0 yet. |

---

## 17. Visual experience (deepened)

The visual experience is the sum of lighting, atmosphere, post-processing, and pacing — not just models.

- **Lighting model:** SDFGI (Godot 4) for indirect bounce in outdoor/forest; VoxelGI for enclosed
  spaces (camps, blinds); ReflectionProbes for water/metal; LightmapGI for static hero structures. One
  `WorldEnvironment` per biome mood, blended at boundaries.
- **Atmosphere & depth:** Volumetric Fog (height-based) + distance haze tuned per biome so far ridges read
  as real atmosphere. Sun shafts through canopy; dust/spore motes near light.
- **Post stack (authored, MIT):** ACES or **AgX** tonemapping → subtle bloom (high threshold) → low
  vignette → optional film grain (viewfinder only) → lens CA (viewfinder only) → TAA/FSR upscaling. No
  glow, no gradient text, no chromatic fringing in the world view.
- **Color grading:** cohesive cool-shadow / warm-light palette; per-time-of-day LUT (dawn peachy, noon
  neutral, dusk amber, night teal). Consistent across biomes so the reserve feels like one place.
- **Pacing of vistas:** scripted "reveal" moments — crest a ridge → valley opens; part reeds → heron
  strikes. The world is composed like a nature documentary: foreground interest, midground subject,
  background depth.
- **Asset sources:** Poly Haven HDRIs + textures (CC0, you provide — `assets_research.md` §12.1), Godot
  Shaders Library (MIT, I fetch), custom shaders (MIT). See `assets_research.md`.

## 18. First-person experience (deepened)

The player is a photographer *in* the world, not a cursor.

- **Body & equipment presence:** first-person arms + camera rig (custom Blender). Camera hangs at rest
  lower/tilted; raises to eye-line on a smooth, weighted motion with a tiny overshoot settle. Binoculars
  and tripod share one "equipment socket" so only one is forward at a time.
- **Breath & steadiness:** subtle breathing sway scales with stamina and focal length. **Holding breath**
  (a control) reduces sway ~4 s — a skill for long-lens shots. Image stabilization (IS) rating counters
  this further (§21).
- **Movement feel:** terrain-aware acceleration; crouch-walk slow but near-silent; sprint fast but loud
  (noise model §3.1) and stamina-costly; "careful step" places feet on quiet substrate.
- **Head motion:** low-amplitude head-bob (disabled when aiming/through viewfinder), look-ahead on
  direction change, micro-look toward a detected subject (gentle, optional assist reinforcing "watching
  wildlife").
- **Interaction:** crouch, lean (peek around trunk/blind), mantling onto logs/rocks (simple kinematic),
  context interact (tripod, map, info board, tower telescope).
- **Feedback:** material-based footstep Foley + decals; equipment cloth/metal rustle; soft shutter +
  mirror-slap on capture; low "too close / spooked" cue when wildlife alert rises. All diegetic; HUD
  quiet (§9 / `unslop`).
- **Comfort & accessibility:** FOV clamp, head-bob toggle, stamina toggle, reduced-motion, colorblind-safe
  alert cues.

## 19. Visual quality & higher fidelity (deepened)

Target "premium stylized-realistic," verifiable per asset class:

- **Materials:** PBR everywhere; calibrated via Poly Haven / ambientCG / Megascans (Fab) HDRIs so metals,
  wet rock, and leaf sheen read correctly. **Subsurface scattering** on ears/foliage. Anisotropic
  filtering on grazing ground.
- **Geometry & LODs:** hero animals 20–60k tris with 4 LODs; background wildlife impostors; terrain
  clipmap LODs (Terrain3D, up to 10) + tessellation/displacement for near-ground relief (Terrain3D 1.1).
- **Shadows:** cascaded shadow maps (2–4 splits), soft contact shadows, bias tuned to kill acne without
  peter-panning.
- **Water (high fidelity):** Tidewater/MIT water shaders + SSR/refraction + planar reflections at hero
  lakes; ripples; wetness response on banks (Terrain3D wetness channel).
- **Vegetation:** wind-driven vertex sway (shader), per-species tint variation, ground-blended trunks,
  density by quality preset; impostor billboards at distance (Terrain3D).
- **Upscaling & AA:** TAA default; **FSR 2/3** or XeSS for 4K headroom; aggressive texture streaming
  (KTX2) so VRAM stays bounded on min spec (§2.3/§15).
- **Anti-"AI look":** no plastic-smooth shading, no uniform noise, no repeated tiling — break tiling with
  detiling (Terrain3D) + decals + hand-placed hero props; consistent art direction over generic packs.
- **Sources:** hero realism from Megascans/Fab (you claim, §12.2) + Poly Haven (§12.1) + custom Blender;
  stylized filler from Quaternius/Kenney. Full plan in `assets_research.md`.

## 20. Gameplay loop depth (deepened)

Beyond the core loop (§8), make play *emergent* and *rewarding*:

- **Assignment variety:** species portraits, behavior shots (hunt/flight/courtship), "silhouette at dawn",
  rarity bounties, timed golden-hour challenges, "no-spool" challenges, exploration ("5 undiscovered
  POIs"), advanced "full field-guide page" goals.
- **Dynamic difficulty via wildlife:** per-animal **alert/trust memory** — respectful distance builds
  tolerance (animals let you closer over sessions); reckless play makes a region skittish.
- **Emergent encounters:** weather + time + wind jointly decide what is photogenic now (mist at the lake
  at dawn → heron fishing; rut roar at dusk → red deer). The game *suggests* but never forces.
- **Scoring teaches:** low scores return specific tips ("subject soft — raise shutter to 1/1000s",
  "subject outside focus — refocus to 12 m", "framing tight — step back for context").
- **Progression meaning:** unlocks gate *capability* (longer lens → reach, faster aperture → low light,
  blind → tolerated proximity), not just numbers; the world opens as tools improve.
- **Discoverability:** fogged GPS map reveals regions; "wildlife hotspots" are *learned*, not marked;
  field-guide entries auto-fill from real sightings.
- **Replay:** rare-find log (local), "photo of the day", seasonal variation hooks (visual only unless you
  later want true seasons).

## 21. Photography optics — deep dive (the core mechanic)

This section makes §5 operational. All math runs in the capture pipeline and evaluation.

### 21.1 Optical model
- **FOV from focal length** (full-frame 36×24 mm): `hFOV = 2·atan(36/(2·f))`, `vFOV = 2·atan(24/(2·f))`
  (degrees). Examples: 24 mm ≈ 73.7°, 50 mm ≈ 39.6°, 400 mm ≈ 5.2°. Longer lens ⇒ narrower FOV, more
  subject size, more shake.
- **Exposure triangle (real, not cosmetic):** light on sensor ∝ `t / N² · ISOgain`. We meter the frame
  (auto-exposure on average luminance) to get a *recommended* `(t, N, ISO)`; actual settings yield gain
  ratio `r = (t/N²·ISO)/(t_ref/N_ref²·ISO_ref)`. Map `r` to a tonemap exposure multiplier; `r≫1` clips
  highlights, `r≪1` crushes shadows. Over/under-exposure is visible and scored.
- **Depth of field (real):** circle of confusion `c ≈ f²·|S_f − S_subj| / (N·S_f·(S_subj − f))`. If the
  subject sits outside the in-focus band (`|S_f − S_subj|` beyond tolerance set by `N`), it renders blurred
  by an amount ∝ `c`. We drive Godot `Camera3D` DOF `far_blur_focus_distance = S_f` and `focus_range` from
  `N`; out-of-band subjects blur.
- **Motion blur (real):** `blur_px ≈ k·(f/1000)·(v_subj/S_subj)·t·W_px`. If `blur_px` > ~3 px the capture
  is visibly smeared. Fast animal + slow shutter + long lens ⇒ blur (teaches "use 1/1000s+ for movement").
- **ISO noise:** sensor noise σ ∝ `ISO/ISO_base`; add Gaussian grain scaled by σ. High ISO lifts exposure
  (usable in low light) but costs cleanliness — a real trade-off.
- **White balance:** temperature `T` (K) → RGB multipliers (Tanner-Helland approximation); applied so
  tungsten/storm/shade tints are correct and scorable.
- **Focus & stabilization:** AF tracks a focus point/subject; MF sets `S_f` manually. **IS** rating reduces
  hand-shake blur, which scales with `f`; if `t ≥ 1/(f·ISfactor)` shake is negligible.

### 21.2 Capture pipeline (Godot)
1. Freeze a capture `Viewport` at current camera transform + all parameters.
2. Render to `Image` (`viewport.get_texture().get_image()`); keep a live `ViewportTexture` for the viewfinder.
3. Ordered post chain: **white balance → exposure (triangle) → DOF (subject band) → motion blur (subject
   speed) → ISO grain → vignette/lens (viewfinder only) → stabilization jitter**.
4. Emit a `Photo` resource: `Image`, EXIF-like metadata (every setting), thumbnail, timestamp, world
   position, and a **subject record** (species, bbox, distance, behavior, visibility).
5. Store in gallery (disk + JSON index); review, favorite, submit.

Same scene ⇒ **materially different** results for good vs bad operation — settings are never decorative.

### 21.3 Evaluation (0–100, teaches)
Per captured `Image` + subject record:
- **Sharpness:** Laplacian variance / edge-gradient inside subject bbox vs threshold → "subject soft".
- **Exposure:** mean luminance vs target band [0.35, 0.65]; clipping ratio (frac px >0.98 or <0.02).
- **Composition:** subject centroid vs rule-of-thirds intersections; size ratio; background clutter
  (edge density outside subject); low-angle/eye-level bonus.
- **Focus:** `|S_f − S_subj|` vs DOF tolerance → "refocus to X m".
- **Behavior / distance / rarity:** from `SpeciesResource` + subject record (hunting/flight/interaction,
  proximity, rarity weight).
- **Disturbance penalty:** if capture spooked the animal (too close / loud), subtract and flag.
- **Score** = weighted sum → stars + **specific tips** generated from the failing metrics above.

## 22. Concrete biome layout map

The reserve is a **4 km × 4 km** playable core (Terrain3D; expandable). Coordinates are world units
(X east, Z south), origin at map center. Biomes by weight masks; POIs hand-placed.

```
        N (z = -2000)
   ┌──────────┬──────────┬──────────┐
   │ MOUNTAIN │ DENSE     │ WETLAND  │
   │ & CLIFF  │ FOREST    │ & LAKE   │  NE
   │ Moose    │ Roe/Fox/  │ Heron/   │
   │ Lynx*    │ Hare/Boar │ Duck/    │
   │ Eagle    │          │ Eagle    │
   ├──────────┼──────────┼──────────┤
   │ GRASSLAND│ MIXED     │ RIVER    │
   │ Red Deer │ WOODLAND  │ VALLEY   │
   │ Hare     │ +Ranger   │ Boar/    │
   │ Fox      │ Camp(hub) │ Deer/    │
   │          │ Trails    │ Heron    │
   ├──────────┼──────────┼──────────┤
   │ MARSH &  │ ROLLING   │ REMOTE   │
   │ REEDBEDS │ HILLS +   │ CLIFF =  │  SE
   │ Heron/   │ OVERLOOK★ │ Eagle    │
   │ Duck     │ Deer/     │ Aerie*   │
   │          │ Eagle     │ (rare)   │
   └──────────┴──────────┴──────────┘
        W (x=-2000)              E (x=+2000)
   * = rare / low-probability spawn
```

**Biome → species assignment (spawn weights):**
| Region | Biome | Primary species | Rare |
|---|---|---|---|
| NW | Mountain/Cliff | Moose, Eagle (aerie) | Lynx |
| N | Dense Forest (coniferous) | Roe Deer, Red Fox, Hare, Wild Boar | — |
| NE | Wetland & Lake | Grey Heron, Mallard, Eagle (fishing) | — |
| W | Grassland/Savannah | Red Deer, Hare, Fox | — |
| Center | Mixed Woodland + Ranger Camp (trail hub) | all common species pass through | — |
| E | River Valley & meadows | Wild Boar, Red Deer, Heron (river) | — |
| SW | Marsh & reed beds | Heron, Mallard, amphibians | — |
| SE | Rolling hills + scenic Overlook★ | Red Deer, Eagle | — |
| Hidden | Secluded glade (off-trail) | — | **Lynx** (very rare) |
| Remote | Cliff face | — | **Eagle aerie** (very rare) |

**Key POIs:** Ranger Camp (hub, spawn/sleep/supply), **2 Observation Towers** (NW ridge, SE overlook),
Ranger Station (N edge), **3 campsites**, Hidden Glade (lynx), Eagle Aerie (remote cliff), scenic
Overlook★ (SE), lakeshore blind (NE), river ford (E). **Trails** loop Center→W→N→NW→NE→E→SE→Center with
off-trail spurs to Hidden Glade and Overlook. Distances are multi-minute walks (1 unit ≈ 1 m; 4 km
corner-to-corner) so the world reads as a real reserve, not a stretched demo.

## 23. Stage gates & per-stage acceptance checklists

**Authorization rule (operationalizes `human-gate`):** Each stage ends with a **Stage Report + Acceptance
Checklist**. I then **STOP and await your explicit authorization** ("proceed to Stage N+1") before any
further implementation. Within a stage I may use `grill-me` (decisions) and `karpathy-coder` (discipline);
the final audit (Stage 9) uses `agent-run-forensics` to verify every claim against transcripts.

**Stage 0 — Foundations.** ✅ Godot 4.7.2 pinned + Windows export preset · ✅ addons adopted (Terrain3D/
LimboAI/Phantom Camera) & **verified against 4.7.2** · ✅ `.skills/` wired, `karpathy-coder` pre-commit ·
✅ project boots headless, tests green · ✅ `wf-godot-conventions` skill authored · ✅ MANIFEST.csv started.

**Stage 1 — FP core.** ✅ state-machine controller (walk/sprint/crouch/careful/air/photo/binoculars) ·
✅ terrain-aware slopes, head-bob, stamina · ✅ noise model emits values · ✅ footsteps vary by material ·
✅ equipment raise/lower · ✅ HUD theme (quiet chrome, `unslop` principles).

**Stage 2 — World & terrain.** ✅ Terrain3D heightmap + biome masks (8 regions) · ✅ vegetation distribution
+ LODs + impostors · ✅ lakes/rivers (water shader) · ✅ POIs (camp, 2 towers, station, overlook, blind) ·
✅ region streaming manager (no pop-in explosions) · ✅ GPS map skeleton · ✅ perf within budget (§15).

**Stage 3 — Wildlife AI.** ✅ `Creature` + LimboAI BT/HSM · ✅ perception (sight/sound/wind) · ✅ 3–4
flagship species (roe, fox, hare, heron) with graze/drink/rest/flee/investigate/herd · ✅ day/night
activity · ✅ flocking · ✅ spawn manager. Evidence: behavior-coverage tests, no fixed loops.

**Stage 4 — Photography (core).** ✅ camera model + capture pipeline + post chain (§21.2) · ✅ viewfinder
HUD · ✅ AF/MF + burst · ✅ gallery/review · ✅ evaluation + tips (§21.3). Evidence: **scripted tests
proving settings change the image** (focus, exposure, DoF, motion, ISO) and scoring matches ground truth.

**Stage 5 — Progression.** ✅ assignments + scoring→rewards · ✅ upgrades/unlocks · ✅ field guide ·
✅ tracking records · ✅ journal/gallery favorites · ✅ GPS discovery · ✅ inventory/stats · ✅ save/load
round-trips · ✅ no soft-locks.

**Stage 6 — Immersion.** ✅ day/night cycle + lighting · ✅ weather (rain/fog/wind/storm) · ✅ dynamic
sky/clouds · ✅ wind vegetation · ✅ water shaders · ✅ ambient + spatial audio + vocalizations. Evidence:
time/weather visibly+audibly change world; animals/photo conditions respond.

**Stage 7 — Visual & art (8–10 hero animals).** ✅ custom Blender hero roster (§8.3) rigged + animated ·
✅ PBR materials + LODs · ✅ headless Blender export pipeline (CI) · ✅ lighting/post/color grade ·
✅ `unslop` UI craft. Evidence: poly/texture budgets met, animation loops clean, direction coherent.

**Stage 8 — Content expansion.** ✅ remaining species + behaviors · ✅ more biomes/POIs · ✅ assignment
variety · ✅ rare encounters/secrets · ✅ equipment tiers. Evidence: no regression, balance pass.

**Stage 9 — Final audit.** ✅ `agent-run-forensics` over full history (evidence-backed "what was built and
verified") · ✅ full playthrough · ✅ perf profiling · ✅ bug-fixing · ✅ accessibility/UX pass ·
✅ known-limitations doc · ✅ acceptance-criteria checklist (§15 of plan) · ✅ **`human-gate` sign-off**.

> After **every** stage I stop. You review the checklist; only your "authorize Stage N+1" proceeds.

---

*Prepared from research in `research/REPOSITORY_RESEARCH.md`, `SKILLS_INVENTORY.md`, and
`assets_research.md`. Not yet implemented. Deepened per 2026-12 review (visual experience, first-person,
visual quality/fidelity, gameplay depth, photography optics, biome map, stage gates); awaiting per-stage
authorization before any Stage 0 work.*

---

*Prepared from research in `research/REPOSITORY_RESEARCH.md` and `SKILLS_INVENTORY.md`. Not yet
implemented. Revised per 2026-12-04 review; awaiting further review before Stage 0.*
