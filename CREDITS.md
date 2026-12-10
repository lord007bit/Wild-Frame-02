# WILD FRAME — Third-Party Credits & Licenses

All runtime engine components, addons, fonts, 3D assets, textures, audio, and agent workflows integrated through **Stage 7** comply with `PLAN.md` §15 and `assets_research.md` §1. Machine-readable provenance is tracked in [`MANIFEST.csv`](MANIFEST.csv).

---

## 1. Engine & Core Addons (MIT)

- **Godot Engine `4.7.2-stable`** — Copyright (c) 2014–present Godot Engine contributors; Copyright (c) 2007–2014 Juan Linietsky, Ariel Manzur. Licensed under the **MIT License**.
- **Terrain3D `v1.1.0-stable`** — Copyright (c) 2023–2026 Cory Petkovsek, Roope Palmroos, Tokisan Games, and contributors (`https://github.com/TokisanGames/Terrain3D`). Licensed under the **MIT License**.
- **LimboAI `v1.8.1`** — Copyright (c) Serhii Snihur (`limbonaut`) and contributors (`https://github.com/limbonaut/limboai`). Licensed under the **MIT License**.
- **Phantom Camera `v0.12.1.1`** — Copyright (c) Marcus Skov (`ramokz`) and contributors (`https://github.com/ramokz/phantom-camera`). Licensed under the **MIT License**.

---

## 2. 3D Models, Foliage & PBR Surfaces

- **"Wooden Cabin"** (`res://world/landmarks/ranger_station_cabin.glb`) — `"Wooden Cabin"` (`https://skfb.ly/6WPzZ`) by **Gunnar Correa** (`https://sketchfab.com/gunnarcorrea`), licensed under **Creative Commons Attribution 4.0 International (`CC-BY-4.0`)** (`http://creativecommons.org/licenses/by/4.0/`). Optimized for real-time reserve streaming (backdrop sphere removed, textures resized/compressed).
- **Stage 2 Reserve Landmarks** (`res://world/landmarks/ranger_camp_cabin.glb`, `observation_tower.glb`, `lakeshore_blind.glb`, `timber_boardwalk.glb`) — Project-uploaded Stage 2 4B landmark assets (`02929c1`), optimized for Godot `4.7.2-stable`.
- **Stage 4 Photography Equipment & Field Gear** (`res://player/models/harrier_m1_camera_body.glb`, `lens_100_400mm.glb`, `lens_600mm_f4.glb`, `binoculars_10x42.glb`, `tripod.glb`, and `res://world/landmarks/photographer_backpack.glb`) — Project-uploaded Stage 4 4B 3D gear assets (`b9d343f`), PBR-repacked (`<=1024px` Lanczos textures) for Godot `4.7.2-stable`.
- **Stage 5 & Stage 6 Rigged Wildlife Species (All 10 Hero Species)** (`res://wildlife/models/red_deer.glb`, `roe_deer.glb`, `eurasian_moose.glb`, `red_fox.glb`, `eurasian_lynx.glb`, `white_tailed_eagle.glb`, `grey_heron.glb`, `mallard.glb`, `european_hare.glb`, `wild_boar.glb`) — Project-uploaded Stage 5 (`2809ee8`) & Stage 6 (`2f0c478`) 4B skeletal wildlife assets, repaired for `-Z` forward alignment, `Y = 0` ground plane, unified single `Skin`, bilateral `inverseBindMatrices`, grounded feeding/flight/swimming clips, preserved vertex-colored alpha-masked boar bristles, and `<=1024px` PBR textures.
- **Poly Haven `4K` Equirectangular HDRI Skies, PBR Ground Surfaces & Natural Models** (`Poly Haven/HDRIs/`, `Gaps & Replacements required after batch 1 of assets assement/Missing HDRIs required/`, `res://world/textures/`, `res://world/foliage/`) — **Poly Haven Contributors** (`https://polyhaven.com/`), licensed under **CC0 1.0 Universal**.
- **Calibrated 3D Color-Grading LUTs** (`res://world/grading/lut_neutral_daylight.png`, `lut_crisp_morning_mist.png`, `lut_warm_golden_hour.png`, `lut_cool_twilight.png`) — Project-authored `256×16` (`16×16×16`) `sRGB` 3D LUT strips (**MIT / CC0**).
- **Stage 7 Rigged Wildlife Species (8 additions; 18 total)** (`res://wildlife/models/common_kingfisher.glb`, `eurasian_eagle_owl.glb`, `european_robin.glb`, `red_squirrel.glb`, `eurasian_otter.glb`, `european_badger.glb`, `common_frog.glb`, `great_spotted_woodpecker.glb`) — Project-uploaded Stage 7 4B assets (`4bd333e`). Repaired (owl/kingfisher/robin geometry, squirrel tail), decimated, re-rooted `-Z`-forward and grounded at `Y=0`, textures capped at 1K.
- **Stage 7 Landmark, Trail, Camp & Vehicle Props** (`res://world/landmarks/safari_cruiser.glb`, `portable_popup_blind.glb`, `camp_picnic_table_bench.glb`, `tower_spotting_telescope.glb`, `trailhead_signpost.glb`, `wayfinding_cairn.glb`, `wooden_footbridge.glb`, `wooden_trail_fence.glb`) and **Stage 7 Camera Gear** (`res://player/models/harrier_r5_mk2_camera_body.glb`, `lens_24_105mm.glb`) — Project-uploaded Stage 7 4B assets (`4bd333e`), normalized to real scale, `-Z` forward, grounded.
- **Wild Frame Temperate Reserve Vegetation v1.4.0** (`res://world/foliage/tree_baltic_pine_01.glb`, `tree_black_alder_01.glb`, `tree_goat_willow_01.glb`, `shrub_european_spindle_01.glb`) — Wild Frame Botanical Lab; delivered for use within the Wild Frame project (Stage 7 upload `4bd333e`).
- **Quixel Megascans (Fab) foliage & rock scans** (`res://world/foliage/reed_grass_megascans.glb`, `fern_common_megascans.glb`, `grass_clumps_megascans.glb`, `rock_mossy_cluster_megascans.glb`) — Converted from the in-repo `Fab - Quixel Megascans/Biome-by-biome environmental acquisition/` LOD0 FBX sources with rebuilt 1K albedo/normal/ORM PBR materials. Used under the Fab Standard License per the project-approved in-repo acquisition (see `PLAN.md` §8.4 caveat).
- **"Namaqualand Stones 01"** (`res://world/foliage/boulder_namaqualand_a.glb`) — **Poly Haven** (`https://polyhaven.com/a/namaqualand_stones_01`), licensed under **CC0 1.0 Universal**. Scaled to boulder size, decimated to ~2.4k tris.
- **Tracking Clue Ground Decals** (`res://world/textures/clues/clue_hoof_tracks.png`, `clue_paw_tracks.png`, `clue_bird_tracks_feathers.png`, `clue_scat_antler_rub.png` + derived normal maps) — Project-uploaded Stage 7 4B assets (`4bd333e`); edge-decontaminated, re-framed in an 82–86% opaque soil border, normals derived in-project.
- **Kenney Nature Kit** (`res://world/blockout_meshes/`) — **Kenney** (`https://kenney.nl/assets/nature-kit`), licensed under **CC0 1.0 Universal**. Stage 7 retired the Kenney placeholder flora from `res://world/foliage/`.
- **Birch Bark & Forest Moss PBR (Stage 8)** (`res://world/props/textures/`, `res://world/textures/5_forest_moss_*`) — "Birch Bark" (`https://cc0materials.com/materials/birch-bark`) and "Forest Moss" (`https://cc0materials.com/materials/forest-moss`) from **cc0materials.com**, **CC0 1.0 Universal**. Repacked by the project into Terrain3D albedo+height / normal+roughness layers and 1K albedo / normal / ORM prop sets.
- **Front-end photographic plates** (`res://ui/frontend/art/`) — Project-generated imagery made for WILD FRAME (no third-party source).

---

## 3. Typography & UI Craft

- **Inter (`v4.x`, `Inter-Regular.ttf`, `Inter-Medium.ttf`)** — Copyright (c) The Inter Project Authors (Rasmus Andersson, `https://rsms.me/inter/`). Licensed under the **SIL Open Font License 1.1** (`res://ui/fonts/Inter-OFL.txt`).
- **JetBrains Mono (`v2.304`, `JetBrainsMono-Regular.ttf`)** — Copyright (c) JetBrains s.r.o. (`https://www.jetbrains.com/lp/mono/`). Licensed under the **SIL Open Font License 1.1** (`res://ui/fonts/JetBrainsMono-OFL.txt`).
- **Lora (`v3.005`, `Lora-Regular.ttf`, `Lora-SemiBold.ttf`, `Lora-Italic.ttf`)** — Copyright (c) Cyreal (`https://github.com/cyrealtype/Lora-Cyrillic`). Licensed under the **SIL Open Font License 1.1** (`res://ui/fonts/Lora-OFL.txt`).
- **Newsreader (`14pt` Optical Size, `Newsreader-Regular.ttf`, `Newsreader-Medium.ttf`, `Newsreader-Italic.ttf`)** — Copyright (c) Production Type (`https://github.com/productiontype/Newsreader`). Licensed under the **SIL Open Font License 1.1** (`res://ui/fonts/Newsreader-OFL.txt`).
- **GPS Map & HUD Line Icons** (`res://ui/icons/map/*.svg`) — Normalized monochrome 1.75px line icons derived from Stage 2 4B project uploads (`02929c1`).
- **Camera Viewfinder & Rating Badge Icons** (`res://ui/icons/camera/*.svg`) — Normalized `#FFFFFF` monochrome stroke/fill vector icons derived from Stage 4 4B project uploads (`b9d343f`).
- **Field Guide Species Silhouettes & Assignment Stamp** (`res://ui/icons/field_guide/*.svg`) — All `18` normalized `#FFFFFF` `64×64` (`viewBox="0 0 128 128"`) monochrome species silhouettes plus `assignment_stamp.svg` derived from Stage 5 (`2809ee8`) & Stage 6 (`2f0c478`) 4B project uploads.
- **`unslop` UI Design Principles** — Adapted from **`unslop` by Damir Sokolovsky (`@heydamir`)** (`https://github.com/heydamir/unslop`), licensed under **Creative Commons Attribution 4.0 International (`CC-BY-4.0`)**.

---

## 4. Audio, Environmental Soundscapes & Spatial Wildlife SFX

- **Footsteps, Equipment, Camera & Journal UI Foley (`48 kHz` Mono `16-bit PCM` `.wav`)** (`res://audio/sfx/footsteps/`, `res://audio/sfx/equipment/`, `res://audio/sfx/ui/`) — Derived and DSP-normalized from audited Freesound (`CC0` / `CC-BY`) field recordings and Stage 5 4B uploads (`2809ee8`); full verbatim per-recording author scrub scheduled for Stage 9 release sign-off per `ASSET_AUDIT_REPORT.md` §6.1.
- **Environmental Biome, Circadian & Weather Ambience (`13` Seamless Loops + `1` Thunder One-Shot, `48 kHz` Stereo `.ogg`)** (`audio/ambience/*_48k.ogg`, mastered from the source recordings in `Freesound - Sound and audio/Environmental ambience/`) — DSP-audited and loudness-normalized (`-24` to `-20 LUFS`) from Freesound (`CC0` / `CC-BY`) field recordings; full verbatim per-recording author scrub scheduled for Stage 9 release sign-off per `ASSET_AUDIT_REPORT.md` §6.1.
- **3D Spatial Wildlife Vocalizations, Movement Foley & Bird Acoustic Landmarks (`51` Curated `48 kHz` Mono `16-bit PCM` `.wav` Clips)** (`res://audio/sfx/wildlife/*.wav`) — Curated and loudness/format-verified from Stage 6 4B uploads (`2f0c478`; Stage 7 adds the robin, woodpecker, kingfisher and tawny-owl clips from the same set) and Stage 7 4B uploads (`4bd333e`; otter, badger, red squirrel, common frog), `CC0` / `CC-BY-4.0` Freesound & Xeno-canto field recordings; strictly zero `NC`/`ND` licenses); full verbatim per-recording author scrub scheduled for Stage 9 release sign-off per `ASSET_AUDIT_REPORT.md` §6.1.
