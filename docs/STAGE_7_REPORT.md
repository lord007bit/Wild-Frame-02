# WILD FRAME — Stage 7 Completion Report (`0.8.0-stage7`)

**Stage:** Stage 7 — Visual & Art Pass
**Branch:** `arena/77fe31a4-wild-frame-02` (fast-forwarded from `origin/main` @ `4bd333e`)
**Engine:** Godot `4.7.2-stable` (`Forward+`, verified headless on Linux `x86_64`)
**Verification Gate:** `88` `.gd` files with `0` lint violations · `1017 / 1017` headless assertions passed across `8` suites · `0` import, runtime or shader warnings
**Main scene:** `res://core/bootstrap/stage7_visual_main.tscn` (`Stage7VisualMain extends Stage6ImmersionMain`)

---

## 1. Stage 7 Asset Audit, Repair & Integration

Every file in `"Stage 7 Optional 4B assets uploads"` (51 files) was inspected and rendered from four views. I repaired or normalized each asset where needed and installed it into a canonical `res://` folder. The raw staging folder was then removed, the same as in Stage 6.

All new GLBs follow the same rules:
- wrapped under a `<Name>ForwardRoot` node
- facing `-Z`
- grounded at `minY = 0`
- one `Skin` per model
- textures capped at 1K

### 1.1 Rigged wildlife (8 new → 18 / 18 hero species)

| Species ID | Tris | Rest size (m) | Repairs |
| :--- | ---: | :--- | :--- |
| `common_kingfisher` | 21k | 0.04 × 0.075 × 0.17 | **User-flagged fix:** reset the splayed wing and tail-fan joints to the folded bind pose, converted the rigid parts to skinned, and re-rooted it facing `-Z` (yaw −90°). |
| `eurasian_eagle_owl` | 27k | 0.31 × 0.76 × 0.42 | **User-flagged fix:** tucked in the stray vertices that poked through the plumage, re-rooted it facing `-Z` and grounded it. Uses the tawny owl call/alarm recordings. |
| `european_robin` | 12.6k | 0.055 × 0.116 × 0.14 | **User-flagged fix:** shrank the oversized eyeballs (×0.58) and opened the eyelid ring so the plumage no longer cuts through them, then re-rooted it facing `-Z` and grounded it. |
| `red_squirrel` | 27k | 0.15 × 0.30 × 0.41 | **User-flagged fix:** reshaped the far tail (joints `tail_05`–`tail_09`) into a natural upward arc, made the fur cards double-sided and thinned them out (kept denser on the tail) to optimize. |
| `eurasian_otter` | 39k | 0.32 × 0.30 × 1.15 | Dropped the unused wet-coat material variants and kept a quarter of the guard-hair strands. Swims via `SpeciesCatalog.is_swimmer`. |
| `european_badger` | 33k | 0.33 × 0.37 × 0.85 | Brightened the vertex colours that were multiplying and darkening the albedo. |
| `common_frog` | 13.7k | 0.12 × 0.054 × 0.09 | Collapsed duplicate `TEXCOORD_1/2` sets so the normal/ORM maps sample UV0. |
| `great_spotted_woodpecker` | 4.6k | 0.11 × 0.10 × 0.24 | Folded the T-pose wings back along the flanks (rest pose and every keyframe); same UV-set collapse as the frog. |

- Behaviour helpers (`is_avian`, `is_swimmer`, `flight_altitude_m`, soaring and forage ids) drive `Creature`. All catalog lookups go through `SpeciesCatalog.get_spec()`.
- Frog and woodpecker ship with one `Animation` clip each. It is mapped to every behaviour tag and forced to loop.

### 1.2 Field Guide silhouettes
- All 8 SVGs were renamed to their species ids and normalized to 128 × 128 white silhouettes, for 18 in total.

### 1.3 Wildlife audio (36 → 51 clips)
- **Stage 7 uploads:** otter (chirp, dive splash, water movement), badger (growl, digging, footsteps), red squirrel (alarm chatter, branch movement, footsteps), common frog (croak, wetland call).
- **Stage 6 upload commit `2f0c478`:** robin alarm call, woodpecker call, kingfisher flight, tawny owl alarm (used for the eagle-owl).

### 1.4 Landmark, trail, camp & vehicle props (`res://world/landmarks/`)

| Prop | Size (m) | Where it is used |
| :--- | :--- | :--- |
| `safari_cruiser` (33k tris, 8 anims) | 2.48 × 2.91 × 5.29 | `SafariCruiserVehicle`: fast travel plus a spotting-deck hide (§2.3) |
| `portable_popup_blind` | 1.75 × 1.62 × 1.55 | Replaces the procedural dome for the `[P]` blind |
| `trailhead_signpost` | 1.36 × 1.73 × 0.23 | Field-station `InteractableProp` at every station POI |
| `wayfinding_cairn` | 0.69 × 1.03 × 0.66 | Sanctuary cairn at non-building POIs, plus trail markers |
| `wooden_trail_fence` | 3.6 × 1.18 × 0.19 | Camp perimeter, tower bases, ranger station |
| `camp_picnic_table_bench` | 2.06 × 0.77 × 1.68 | Ranger camp, south tower, ranger station |
| `wooden_footbridge` | 7.21 × 1.27 × 1.66 | River ford crossing |
| `tower_spotting_telescope` | 0.34 × 1.44 × 0.64 | Interactive `SpottingScopeProp` on both towers and the eagle-aerie overlook |

### 1.5 Player gear (`res://player/models/`)
- `harrier_r5_mk2_camera_body.glb` and `lens_24_105mm.glb` are mounted by `PlayerEquipmentRig`.
- Equipping a body or lens swaps the M1/R5 body and the 100–400 / 600 / 24–105 lens live, driven by `camera_settings_changed` (`body_id` was added to the snapshot).

### 1.6 Tracking clue ground decals (`res://world/textures/clues/`)
- The 4 decals were edge-decontaminated to remove the pale cut-out fringe. Each is set inside a natural soil frame at 82–86% opacity, with no glowing or UI-marker look.
- Normal maps were derived from the images.
- They are rendered as top-down `Decal`s (1.15 × 0.9 × 1.15 m) that fade out between 70 m and 95 m.
- Mapping by clue kind:
  - hoofed species → hoof tracks
  - avian species or feathers → bird tracks with feathers
  - scat, rubs, rooting, pellets, digging or bark chips → scat / antler rub
  - everything else → paw tracks
- The spawner now places 18 clues, one per species.

### 1.7 Photoreal flora replaces the Kenney placeholders

| Slot | Asset | Unit height | Tris | Biomes |
| :--- | :--- | ---: | ---: | :--- |
| 0 Pine | `tree_baltic_pine_01` | 16.65 m | 14.9k | dense forest, mixed woodland, low cliffs |
| 1 Broadleaf | `tree_black_alder_01` | 12.81 m | 20.7k | woodland, grassland, wetland edges |
| 2 Shrub | `shrub_european_spindle_01` | 2.96 m | 9.5k | all vegetated biomes |
| 3 Reeds | `reed_grass_megascans` | 0.83 m | 3.95k | marsh, lake shore, riverbanks |
| 4 Boulder | `boulder_namaqualand_a` (Poly Haven CC0) | 0.91 m | 2.4k | cliffs, rolling hills |
| 5 Willow | `tree_goat_willow_01` | 9.66 m | 16.0k | river valley, marsh, lake margins |
| 6 Fern | `fern_common_megascans` | 0.67 m | 752 | forest understory |
| 7 Mossy rocks | `rock_mossy_cluster_megascans` | 0.28 m | 3.2k | forest floor |
| 8 Grass clumps | `grass_clumps_megascans` | 0.21 m | 1.19k | grassland, hills, river valley |

- **Megascans conversion:** FBX LOD0 → Godot `GLTFDocument` → `gltf-transform`. The PBR material was rebuilt from the 4K maps at 1K (albedo + opacity, normal, ORM).
  - **Bug fixed:** the FBX export carried `COLOR_0`, which tinted the reeds and fern red and dark. It is stripped, and the re-renders are verified green and natural.
- **Placement:** trees are placed at their real size (0.8–1.2×). A separate understory pass scatters ferns under the canopy and grass clumps on open ground.
- **Shader:** `foliage_wind.gdshader` now samples each asset's normal map.
- **Removed:** the 5 Kenney placeholder flora GLBs (`world/blockout_meshes` greybox props are untouched).

---

## 2. Systems Implemented

### 2.1 `Stage7VisualMain` (new main scene)
- Extends `Stage6ImmersionMain` through the new `_build_stage_extensions()` and `_smoke_boot_message()` hooks.
- Spawns the Safari Cruiser and handles the cruiser's interactions.
- Persists the cruiser's parking stop in an optional `vehicle` section added to the `save/v1` schema. Older saves fall back to the ranger camp.

### 2.2 Lighting & materials polish (`ReserveWorld`)
- **Shadows:** the sun uses 4 PSSM splits weighted toward the near canopy, with split blending, a soft angular penumbra (0.5°) and tuned bias for 16 m trees.
- **Post stack:** SSAO for contact grounding under flora and props, low-intensity SSIL for sky bounce in forest interiors, and restrained soft-light bloom. All of these are off in headless mode.
- **Tints:** the boulder instance tint is cooled slightly so the warm Namaqualand stone sits naturally in a temperate palette.

### 2.3 Safari Cruiser: making real gameplay use of the jeep
- **`[E] Drive`** (driver door):
  - Drives the cruiser to the next landmark you have discovered, in catalog order.
  - The trip costs in-game time: track distance × 1.28 winding, at 9 m/s. The clock and atmosphere advance immediately.
  - On arrival the engine emits a `noise_emitted(…, 0.92, &"vehicle_engine")` event that flushes nearby wildlife, so the fast travel has a cost.
  - It refuses to drive until a second landmark is discovered.
- **`[E] Climb`** (rear step): puts you on the raised spotting deck, about 1.3 m up.
- **Vehicle hide:** while you stand on the deck, `Signals.vehicle_hide_changed` makes `WildlifeSpawnManager` treat you as concealed. The reserve's wildlife is habituated to the parked vehicle.
- The cruiser has colliders for the chassis, deck and step, so you can walk onto the deck.

### 2.4 Spotting telescopes
- **`[E] Scan`** fires `Signals.spotting_scope_used`.
- `WildlifeSpawnManager.scan_from_spotting_scope()` identifies the nearest individual of each species within 320 m. The results are logged through `wildlife_observed`, the same as binocular sightings.

### 2.5 New signals (`core/signals.gd`)
- `vehicle_travel_completed`
- `vehicle_hide_changed`
- `spotting_scope_used`

---

## 3. Headless Verification Evidence (`./scripts/run_tests.sh`)

```text
[1/4] Checking GDScript conventions...
[OK] GDScript conventions verified (88 project .gd file(s), 0 violations).
[2/4] Using Godot binary: 4.7.2.stable.custom_build
[3/4] Running headless main scene smoke test...
[Stage7VisualMain] 4x4 km reserve + 18 rigged species + photoreal flora/landmarks + Safari Cruiser booted cleanly under Godot 4.7.2-stable (custom_build).
[4/4] Running headless unit & addon verification suite...
-- Running res://tests/test_stage0_foundations.gd
-- Running res://tests/test_stage1_fp_core.gd
-- Running res://tests/test_stage2_world_terrain.gd
-- Running res://tests/test_stage3_wildlife_ai.gd
  [Perf] WildlifeSpawnManager (96 active agents): 1.016 ms / physics frame
-- Running res://tests/test_stage4_photography.gd
  [Perf] CameraSystem capture + post-FX + evaluator + disk save: 353.56 ms / frame
-- Running res://tests/test_stage5_progression.gd
-- Running res://tests/test_stage6_immersion.gd
-- Running res://tests/test_stage7_visual_pass.gd

[PASSED] All 1017 assertion(s) across 8 suite(s) succeeded.
```

**New `test_stage7_visual_pass.gd` checks:**
- All 8 new species: GLB rig loads, grounded at `Y=0`, has an SVG, audio and a catalog spec.
- Every vegetation slot loads a real-scale non-Kenney mesh; the wind shader samples normal maps.
- POI dressing places fences, picnic tables, the footbridge, cairns, the oak grove, 3+ spotting scopes and 3+ photoreal signposts.
- All 4 clue decals keep an opaque soil frame.
- The viewmodel swaps to R5 + 24–105 and back.
- Full `Stage7VisualMain` boot:
  - cruiser parks at the camp
  - drive is refused with one landmark, then succeeds to the river ford
  - the trip costs in-game time and emits engine noise
  - the player lands on the deck
  - the deck hide toggles
  - the scope sweep identifies species
  - the cruiser's stop survives save/load

**Updated tests:**
- Stage 2: the slot count follows `SLOT_COUNT`.
- Stage 3: the wetland test includes the new native kingfisher, otter and frog.
- Stage 6: counts updated to 18 species, 51 clips and 18 clues.

---

## 4. Known Limitations (honest)

1. **No in-engine screenshots.** The sandbox has no GPU or display, so I checked visuals with an offline four-view renderer of each GLB. The final in-engine lighting look (SSAO/SSIL/bloom, cascades) has not been viewed and needs your eye in the editor.
2. **Viewmodel offsets are unverified visually.** The R5 body and 24–105 lens offsets were computed from mesh bounds. They may need a 1–2 mm nudge.
3. **Mid-range tree LOD.** LOD1 reuses the LOD0 tree mesh and relies on Godot's automatic mesh LOD; LOD2 is a crossed impostor. Profile on the target hardware in Stage 9.
4. **Wildlife AI cost.** With 96 agents (18 species) it measured 1.02 ms per frame, up from 0.48 ms with 76 agents in Stage 6. That is still within budget, but worth watching.
5. **Fast travel, not driving.** The cruiser is not a physics-driven vehicle.
6. **Megascans licence caveat.** The Megascans foliage comes from the project's in-repo Fab acquisition, which `PLAN.md` §8.4 flags. It is credited in `CREDITS.md`; confirm the licence at release sign-off.

---

## 5. Pre-Stage 8 (`Content expansion`) Asset Reminder

Cross-checked against `ASSET_AUDIT_REPORT.md` §7. All of these are optional, and fallbacks already exist:
- **4A.2 trees and shrubs:** ✅ fulfilled by the Stage 7 pine, alder, willow and spindle.
- **4A.3 PBR surfaces:** 2K CC0 seamless **Silver Birch Bark** (`Bark012`) and **Green Forest Moss** (`Moss001`) are still optional.
- **4B music:** 2–3 sparse `Stereo 48 kHz .ogg` stingers (dawn, cabin theme, rare-species discovery) for the `Music` bus.
- **Content expansion:** extra rigged species or behaviours beyond the 18, more POI landmarks, and any remaining wildlife cue gaps (roe deer contact call, hare forage, boar wallow).

---

## 6. Stage Gate: Awaiting Your Review & Authorization

Stage 7 (`0.8.0-stage7`) is complete and verified (`1017 / 1017` headless assertions). It has been committed and pushed to `arena/77fe31a4-wild-frame-02`, with a PR opened. Under the stage-boundary human-gate workflow, work **stops here** until you review it and explicitly authorize Stage 8.
