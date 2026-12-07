# WILD FRAME — Stage 5 Completion Report (`0.6.0-stage5`)

**Stage:** Stage 5 — Progression & Gameplay Loop (`PLAN.md` §§6, 7, 9, 11, 13 Stage 5, 20, 22, 23)  
**Engine & Addons:** Godot `4.7.2-stable` (`Forward+`), `Terrain3D v1.1.0-stable`, `LimboAI v1.8.1`, `Phantom Camera v0.12.1.1`  
**Branch:** `arena/77fe31a4-wild-frame-02`  
**Verification Verdict:** **PASS (`438 / 438` headless assertions across 6 suites, `76` `.gd` files with `0` convention violations, `0` warnings, `0` errors, `0` RID/Object leaks)**

---

## 1. Stage 5 Acceptance Criteria Matrix (`PLAN.md` §13 Stage 5 & §§6–7, 11)

| # | `PLAN.md` Stage 5 Requirement | Implementation | Headless Verification Evidence |
| :- | :--- | :--- | :--- |
| **1** | **Naturalist Field Guide (`[J]`) auto-populating on binocular observation, world sign inspection & photo evaluation, with best-shot auto-pinning + manual gallery override** | `progression/field_guide_state.gd`, `ui/field_guide/field_guide_panel.{tscn,gd}`, `ui/gallery/photo_gallery_panel.gd`, `ui/theme/wf_theme.tres` (`Lora` & `Newsreader` serif variations), and `ui/icons/field_guide/*.svg` (`8` `#FFFFFF` SVGs). | Verified undiscovered species display muted silhouette hints (`#47504A`) until unlocked via `[B]` binoculars, `[E]` track signs, or photographs; auto-pins highest-scoring frame, allows manual `Pin to guide` override from gallery, and renders editorial taxonomy/ecology/track spreads cleanly. |
| **2** | **Photography Assignments / Ranger Contracts (`10` contracts across species, behavior, golden hour, focal length, shutter speed, habitat & ethical zero-spook rules)** | `data/progression/assignment_catalog.gd`, `progression/progression_manager.gd`, and `ui/icons/field_guide/assignment_stamp.svg`. | Verified `evaluate_photo_against_assignment` validates species, behavior, day phase, biome, score, stars, focal mm, shutter speed, composition, badge tier, and disturbance penalty; stamps completed contracts once and awards Conservation Credits + Naturalist Reputation. |
| **3** | **Soft-Lock-Free Economy, Reputation Ranks & Gear/Tool Unlocks (`3` lenses, `2` bodies, gimbal head, pop-up camo blind `[P]`, acoustic calls `[K]`, Field Guide Tier 2)** | `data/progression/upgrade_catalog.gd`, `progression/progression_manager.gd`, `photography/camera_system.gd`, `wildlife/perception/wildlife_perception.gd`, `wildlife/creature.gd`, and `wildlife/spawning/wildlife_spawn_manager.gd`. | Verified deterministic research stipends prevent economic soft-locks (`>= 8 CR` floor on clean `>= 35 pt` shots), `Harrier R5 Mk II` (`12 fps`, `380` shots) & `24–105mm` / `600mm f/4` lenses unlock & equip live, pop-up blind `[P]` cuts visual silhouette by `90%` (`0.10x`) & accelerates `trust_score`, and cervid/predator calls `[K]` lure unspooked fauna while `< 5.5 s` spam triggers flee. |
| **4** | **Interactive 3D Wildlife Tracking Clues (footprints, scat, antler rubs with freshness & compass bearing) + 7-Species Reserve Roster (`5` rigged `.glb` skeletons)** | `world/props/{tracking_clue_prop,tracking_clue_spawner}.gd`, `data/wildlife/{species_resource,species_catalog}.gd`, `wildlife/visuals/creature_rig_builder.gd`, and `wildlife/models/*.glb`. | Verified `7` biome-placed `TrackingClueProp` stations emit species discovery + bearing logs on `[E]`; all `5` rigged `.glb` species instantiate `AnimationPlayer` clips (`idle`, `walk`, `trot`, `run`, `graze`, `drink`, `alert`) at `0.406 ms / physics frame` for `70` active agents (`< 5.0 ms` budget). |
| **5** | **Versioned `save/v1` Atomic Save/Load (`[F5]` / `[F9]`), `v0 -> v1` Forward Migration & `.bak` SHA-256 Corruption Recovery** | `save/save_schema_migrator.gd`, `save/save_manager.gd`, and `core/bootstrap/stage5_progression_main.{tscn,gd}`. | Verified `SaveSchemaMigrator` upgrades flat & nested `v0` payloads to `save/v1`; `SaveManager` writes `.tmp` -> `.bak` -> `.json` with canonical SHA-256 verification, recovers automatically from `.bak` (`recovered_from_backup = true`) when primary JSON is truncated/corrupted, and restores clock, weather, player pose, body/lens settings, GPS fog-of-war, and Field Guide/economy state bit-accurately. |

---

## 2. Forensic Audit & Repairs of Stage 5 Uploaded Assets (`2809ee8`)

Every Stage 5 asset uploaded on `main` (`2809ee8`) was inspected visually via multi-angle/multi-animation headless renders and audited structurally before integration:

1. **5 Rigged Skeletal Wildlife `.glb` Models (`wildlife/models/`, canonical `-Z` forward, `Y = 0.000 m` grounded, `<=1024px` PBR textures, `0` Godot import errors):**
   - **`red_deer.glb` (`9.04 MB`, `12` clips):** Merged `4` duplicate `Skin` entries into `1` canonical `50`-joint skeleton; closed the open lower-jaw cleft (`45` jaw vertices lifted `+0.024..0.068 m` with recomputed `Jaw` inverse-bind matrix); stripped `394` degenerate/ear-clipping/back-shingle triangles; grounded `Walk`/`Trot`; authored proud stag `02_Alert_Posture`; and rebuilt `10_Meadow_Grazing` & `11_Stream_Drinking` so forehooves stay planted at `Y = 0.000 m` (eliminating `-0.147 m` ground-sinking) while neck/head lower naturally to grass and water.
   - **`roe_deer.glb` (`3.08 MB`, `11` clips):** Un-sheared the oblique `43 deg` photo-projected head, ears, and antlers (`x += 0.93 * z * smoothstep(...)` + muzzle centerline recentering) and recomputed exact `inverseBindMatrices` for full bilateral symmetry; normalized `Antler keratin` `COLOR_0` tint; stripped `1,288` zero-area triangles; and rebuilt `Walk`, `Trot`, `Run`, `Graze`, and `Drink` from rest bind pose (eliminating Z-pretzel twisted forelegs and belly-tucked hind legs).
   - **`eurasian_moose.glb` (`5.65 MB`, `9` clips):** Added `alphaMode: "MASK", alphaCutoff: 0.35, doubleSided: true` to `Guard hairs` shell (fixing opaque solid shell blocking fur underneath), stripped `164` degenerate triangles, and oriented `-X -> -Z`.
   - **`red_fox.glb` (`12.02 MB`, `14` clips):** Fixed `M_Fox_Skin` `metallicFactor: 1.0 -> 0.0` (dielectric fur) and oriented `+Z -> -Z`.
   - **`eurasian_lynx.glb` (`2.61 MB`, `4` clips):** Lifted floating/sunken rest rig `+0.406 m` so paws rest cleanly on `Y = 0.000 m`, downscaled `2048px` PBR maps to `1024px` (`8.12 MB -> 2.61 MB`, `-68%`), and oriented `+Z -> -Z`.
2. **Editorial Naturalist Fonts (`SIL OFL 1.1` in `ui/fonts/`):**
   - Installed `Lora` (`Regular`, `Medium`, `SemiBold`, `Italic` + `Lora-OFL.txt`) and `Newsreader 14pt` (`Regular`, `Medium`, `Italic` + `Newsreader-OFL.txt`), wired into `ui/theme/wf_theme.tres` as `SerifTitleLabel`, `SerifBodyLabel`, `SerifItalicLabel`, and `EditorialNoteLabel`.
3. **Field Guide Vector Silhouettes & Stamp (`8` `#FFFFFF` `64x64` SVGs in `ui/icons/field_guide/`):**
   - Installed `roe_deer.svg`, `red_deer.svg`, `red_fox.svg`, `eurasian_lynx.svg`, `eurasian_moose.svg`, and `assignment_stamp.svg` from Stage 5 uploads, plus project-authored `european_hare.svg` and `grey_heron.svg` so all `7` reserve species have crisp monochrome silhouettes.
4. **Subtle Journal & UI Foley (`6` Mono `48 kHz` `16-bit PCM` `.wav`s in `audio/sfx/ui/`):**
   - Converted `24-bit` / `32-bit float` uploads (`ui_dial_click_slice`, `ui_discovery_chime`, `ui_page_turn`, `ui_paper_map_slice`, `ui_photo_pin`, `ui_tab_switch`) to `16-bit PCM` `48,000 Hz` Mono with `-1.0 dBFS` headroom and `5 ms` click-free edge fades, routed onto `&"SFX"` via `UiAudioController`.

---

## 3. Verification & Benchmark Log

Executed via `./scripts/run_tests.sh`:

```text
[1/4] Checking GDScript conventions...
[OK] GDScript conventions verified (76 project .gd file(s), 0 violations).
[2/4] Using Godot binary: 4.7.2.stable.custom_build
[3/4] Running headless main scene smoke test...
[Stage5ProgressionMain] 4x4 km reserve + 7 species + progression + save/v1 booted cleanly under Godot 4.7.2-stable (custom_build).
[4/4] Running headless unit & addon verification suite...
=== WILD FRAME Headless Test Runner ===
Engine: Godot 4.7.2-stable (custom_build) (headless)
-- Running res://tests/test_stage0_foundations.gd
-- Running res://tests/test_stage1_fp_core.gd
-- Running res://tests/test_stage2_world_terrain.gd
-- Running res://tests/test_stage3_wildlife_ai.gd
  [Perf] WildlifeSpawnManager (70 active agents): 0.406 ms / physics frame
-- Running res://tests/test_stage4_photography.gd
  [Perf] CameraSystem capture + post-FX + evaluator + disk save: 358.60 ms / frame
-- Running res://tests/test_stage5_progression.gd

[PASSED] All 438 assertion(s) across 6 suite(s) succeeded.
```

- **Assertion Breakdown:** Stage 0 (`54`) + Stage 1 (`78`) + Stage 2 (`61`) + Stage 3 (`69`) + Stage 4 (`60`) + Stage 5 (`116`) = **`438 / 438` passed**.
- **Stderr / Leaks:** `0` script errors, `0` engine/GLTF warnings, `0` leaked `ObjectDB` instances, `0` leaked resources at exit.

---

## 4. Pre-Stage 6 (`Immersion — Day-Night, Weather, Audio & Polish`) 4B Asset Readiness & Reminder

Per our standing **Pre-Stage 4B Asset Reminder** rule (`ASSET_AUDIT_REPORT.md` §7 cross-checked line-by-line against `PLAN.md` §13 **Stage 6 — Immersion: Day-Night, Weather, Audio & Polish** and `assets_research.md`):

### Already 100% Ready on `origin/main` / Workspace (No Re-Upload Needed!)
- **8 / 8 `4K` `.hdr` Equirectangular Skies (`ASSET_AUDIT_REPORT.md` §2.2):** All `8` Poly Haven CC0 `4K` `.hdr` skies covering clear dawn, golden hour, midday, overcast, mist, dusk, and starry night are already present in the audited repository sky library.
- **14 Stereo `48 kHz` `.ogg` Weather & Biome Ambience Loops (`ASSET_AUDIT_REPORT.md` §3.1):** Forest wind, meadow breeze, lake shore lapping, river stream, marsh reeds, light rain, heavy rain, distant thunder, dawn chorus, and night insects are already DSP-audited at `48 kHz`.
- **22 Mono `48 kHz` `16-bit PCM` `.wav` Footstep, Camera, Gear & Journal UI SFX:** Already imported and active in `audio/sfx/{footsteps,equipment,ui}/`.

### Optional `4B` Assets You May Upload Before Starting Stage 6 (Or Authorize Procedural/DSP Fallbacks)
1. **Wildlife Vocalizations & Movement / Wing / Water / Brush SFX (`Mono 48 kHz 16-bit PCM .wav`, `CC0` / `CC-BY` ONLY — strictly no `CC-BY-NC` or `CC-BY-ND`):**
   - **5 Rigged Mammal Species Calls & Foley:**
     - `Red Deer`: stag roar/bellow & hind bark (`wildlife_red_deer_bellow.wav`, `wildlife_red_deer_bark.wav`)
     - `Roe Deer`: territorial bark & hoof brush rustle (`wildlife_roe_deer_bark.wav`)
     - `Red Fox`: contact bark/yip (`wildlife_red_fox_bark.wav`)
     - `Eurasian Lynx`: raspy mating/contact call or low growl (`wildlife_lynx_call.wav`)
     - `Eurasian Moose`: bull grunt/cow call & heavy shallow-water wading splash (`wildlife_moose_grunt.wav`, `wildlife_moose_wade.wav`)
   - **Small Mammal & Wetland / Woodland Bird Calls (3D Acoustic Landmarks, `PLAN.md` §8 & §13 Stage 6):**
     - `Grey Heron` squawk + heavy wingbeats (`wildlife_heron_call.wav`, `wildlife_wing_flaps.wav`)
     - Optional waterbird & woodland point-source calls: `Mallard` quack, `Mute Swan` wing hum/call, `Kingfisher` trill, `Great Spotted Woodpecker` tree drumming, `European Robin` song, `Tawny Owl` night hoot, and `Common Buzzard` / `White-tailed Eagle` cry (`assets_research.md` §5, e.g., Xeno-canto `CC-BY 4.0` / Freesound `CC0`).
   - *Fallback if not uploaded:* Synthesize clean naturalistic formant/band-passed acoustic call & brush/splash `.wav` cues at `48 kHz` `16-bit` Mono so 3D `AudioStreamPlayer3D` occlusion and acoustic landmark behavior still work 100%.
2. **Optional Water Shader Package (`Tidewater Lite` MIT `.zip`):**
   - *Item:* `Tidewater Lite` (`https://csaf.itch.io/tidewater-godot`, MIT) if you want its Gerstner/normal maps blended into `world/water/reserve_water.gdshader`.
   - *Fallback if not uploaded:* Upgrade our existing custom `reserve_water.gdshader` directly with weather-driven wind ripples, raindrop ring perturbations, and sky-phase reflections.
3. **Optional Color-Grading LUTs (`256x16` or `1024x32` neutral strip `.png` / `.exr`, `CC0`):**
   - *Items:* `4` subtle natural filmic LUTs: **Neutral Daylight**, **Crisp Morning Mist**, **Warm Golden Hour**, and **Cool Twilight** (`PLAN.md` §8.1 / `ASSET_AUDIT_REPORT.md` §7 Stage 6).
   - *Fallback if not uploaded:* Generate mathematically exact `256x16` `sRGB` 3D LUT strips in-repo calibrated for each time/weather phase + `Phantom Camera` photo-review framing tweens.
4. **Optional Early Stage 7 / Remaining Species `.glb`s or Sparse Ambient Stingers:**
   - *Optional items if ready early:* Rigged `.glb` models for `European Hare`, `Grey Heron`, `Wild Boar`, or birds (`Mallard`, `Kingfisher`, `Woodpecker`, `Eagle`), and optional `2–4` sparse `Stereo 48 kHz .ogg` dawn/discovery piano-or-strings stingers (`Music` bus, off/minimal by default).
   - **Stage 7 Lookahead (Not Needed Until After Stage 6!):** Any remaining landmark `.glb` props, deferred `4A.2` conifer/wetland tree varieties (`pine_sapling`, `spruce`, `alder`, `cattails`), and deferred `4A.3` `Bark012` / `Moss001` seamless `2K` PBR maps.

---

## 5. Stage Gate — Awaiting Your Review & Authorization

Stage 5 (`0.6.0-stage5`) is complete, verified (`438 / 438` headless assertions, `0` leaks), and pushed to `arena/77fe31a4-wild-frame-02`. Per the stage-boundary human-gate workflow, execution is **paused here** awaiting your review of Stage 5 and any Stage 6 `4B` uploads or instructions before Stage 6 begins.
