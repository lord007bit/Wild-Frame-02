# Wild Frame — Comprehensive Asset Audit, Batch 2 Verification, Audio DSP & 4B Stage Schedule

**Date:** 2026-12-05  
**Active Branch:** `arena/77fe31a4-wild-frame-02` (base `2809ee87`; Batch 2 audited against `origin/main` @ `a13db21`)  
**Reference Specifications:** `PLAN.md` (§5–§16, §21, §22, §23), `assets_research.md` (§1–§7), `.skills/asset-pipeline-3d/SKILL.md`  
**Audit Scope:** Batch 1 (`3,681` files) + Batch 2 (`25` files in `"Gaps & Replacements required after batch 1 of assets assement/"`) + Complete 4A.5 Audio DSP Adjustment/Synthesis (`32` verified `48 kHz` Godot-ready files) + 4B Stage-Gated Pending Asset Schedule (`Stages 0–9`).

---

## 1. Executive Summary

| Metric | Batch 1 (`2809ee87`) | Batch 2 (`origin/main` @ `a13db21`) | Combined Project Status |
| :--- | :--- | :--- | :--- |
| **Raw Files Inspected** | `3,681` files (`1,951.24 MiB`) | `25` files (`689.62 MiB`) | **`3,706` files (`2,640.86 MiB`)** |
| **Immediately Deleted (`exists=False` verified)** | `3,287` files (`24.64 MiB`) in workspace + `5` large blobs (`181.36 MiB`) scripted in `scripts/purge_excluded_assets.sh`* | `7` files (`281.24 MiB` / `294,904,198 B`) immediately deleted (`exists=False`) | **`3,294` deleted live + `5` scripted (`487.24 MiB` total)** |
| **Valid Original Assets Retained** | `389` files (`1,745.24 MiB`) | `18` files (`408.38 MiB`) | **`407` valid source assets** |
| **New Godot-Ready `48 kHz` Audio Files Created (4A.5)** | — | — | **`32` verified files (`28.34 MiB`)** (`14` Stereo `.ogg` loops + `7` Mono Footstep `.wav`s + `11` Mono FP Equipment `.wav`s) |
| **Category Completion After Batch 2 + DSP** | Blockout 3D: **100%** | HDRIs: **100%** (`8/8` sky states); Audio (Ambience, Footsteps, FP Equipment): **100%** | Only **2 PBR surfaces** (birch bark, green moss) + **conifer/wetland deciduous 3D trees** remain in 4A; **4A.1 Manifests deferred per user instruction** |

*\*Platform Snapshot Note:* Deleting tracked pre-compressed `.zip`/`.hdr` blobs from base commit `2809ee87` produces a `1.25×` base85 reverse binary patch (`203.55 MiB` for the 5 large Batch 1 blobs), which exceeds Arena's ~128 MB cumulative turn-end patchset cap. Deleting the `3,287` workspace files + adding all `32` Godot-ready `48 kHz` audio files keeps the active workspace patchset at **`~49 MiB`** (< 40% of cap), guaranteeing 100% persistence across turns while `scripts/purge_excluded_assets.sh` deterministically removes all remaining large excluded blobs upon local/branch consolidation.

**External Repo Check (`zuujis-cc0/ambientcg-plain-textures`):** Inspected via GitHub API (`gh api repos/zuujis-cc0/ambientcg-plain-textures/git/trees/main?recursive=1`). The repository (`6.28 MB`) contains **only** 3 studio photography backdrops (`Backdrop007`, `Backdrop008`, `Backdrop009` in 2K/4K JPG) — **zero** birch bark, moss, or grass PBR textures.

---

## 2. Batch 2 Forensic Per-Asset Audit (`25` Files in `"Gaps & Replacements required after batch 1 of assets assement/"`)

### 2.1 Photoreal 3D Trees, Shrubs & Cliff Modules (`8` Files Inspected: `4` Kept, `4` Deleted)

| Exact File Path (under `Gaps & Replacements required after batch 1 of assets assement/`) | Size | Internal Format & Geometry / Texture Audit | License & Source Check | Decision & Required Pipeline Action |
| :--- | :--- | :--- | :--- | :--- |
| `Photoreal 3D Trees_Shrubs and Cliff Modules/3_english_oak_set_quercus_robur_updated.glb` | `15.72 MiB` (`16,479,780 B`) | Valid glTF 2.0 binary (`Sketchfab Godot Exporter` / Blender 4.2): **3 distinct English Oaks (`Quercus robur`)**, `6` mesh primitives (`51,984` verts / **`28,399` tris** total — ~9.5k tris/tree!), `4` embedded 2K PNG textures (`bark` `1024×2048` + `Normal`, `branch` `2048×2048` RGBA + `Normal`). Uses `alphaMode: BLEND` on foliage cards. | Sketchfab / Fab export (author metadata not embedded in GLB JSON — verify CC0 / CC-BY / Fab Standard in deferred `MANIFEST.csv`). | **KEEP + OPTIMIZE** — Excellent European broadleaf hero/midground oaks (`~9.5k` tris each fits `PLAN.md` §8.3 `8k–20k` tree budget!). On Godot import: switch leaf material from `ALPHA_BLEND` to `ALPHA_SCISSOR` (`0.5`) to prevent depth-sorting artifacts, convert PNGs to VRAM KTX2, and generate LOD1/LOD2 + octree impostor. |
| `Photoreal 3D Trees_Shrubs and Cliff Modules/huge_nordic_coastal_cliff_vefkehbva_high.glb` | `56.51 MiB` (`59,250,492 B`) | Valid glTF 2.0 binary (`Quixel Megascans` ID `vefkehbva`): single monumental Nordic cliff module (`19.5 m × 10.6 m × 26.9 m`), `14,087` verts / **`27,545` tris**, `3` embedded 4K JPEG maps (`BaseColor`, `Normal`, `MetallicRoughness`). | Fab Standard License (Quixel Megascans). Allowed. | **KEEP + OPTIMIZE** — Directly fills the **monumental cliff / gorge wall module** gap (`PLAN.md` §8.3 budget `10k–30k` tris). Generate decimated LOD1 (`~10k` tris), LOD2 (`~3k` tris), simplified `ConcavePolygonShape3D` collision mesh, and 2K/4K KTX2 textures. |
| `Photoreal 3D Trees_Shrubs and Cliff Modules/namaqualand_stones_01_2k.zip` | `28.49 MiB` (`29,871,711 B`) | Poly Haven CC0 Blender + 2K PBR archive (`namaqualand_stones_01.blend` + `diff_2k.jpg`, `nor_gl_2k.exr`, `arm_2k.jpg`, `disp_2k.png`). Contains **5 distinct natural boulders/stones** (`70,152` tris total, `~14k` tris/stone). | **CC0** (`Poly Haven`). | **KEEP + CONVERT/DECIMATE** — Export the 5 individual boulders from `.blend` to `.glb`, decimate scatter variants to `500–2,500` tris (`PLAN.md` §8.3 medium scatter rock budget), and convert `nor_gl_2k.exr` (`16.7 MB` float EXR) to 8-bit PNG -> KTX2 (`RGTC`). |
| `Photoreal 3D Trees_Shrubs and Cliff Modules/shrub_04_2k.zip` | `10.06 MiB` (`10,552,193 B`) | Poly Haven CC0 Blender + 2K PBR archive (`shrub_04.blend` + `diff_2k.png` RGBA, `nor_gl_2k.exr`, `arm_2k.jpg`, `opacity_2k.jpg`, ` translucency`). Single leafy woodland shrub (`27,344` tris). | **CC0** (`Poly Haven`). | **KEEP + CONVERT/DECIMATE** — Export `.blend` to `.glb` (`ALPHA_SCISSOR`), decimate LOD0 from `27.3k` tris down to `2,500–4,000` tris (`PLAN.md` §8.3 shrub budget `800–4,000` tris) + LOD1 (`~800` tris), and convert `.exr` normal map to KTX2. |
| `Photoreal 3D Trees_Shrubs and Cliff Modules/shrub_european_spindle_01_usd.zip` | `33.94 MiB` (`35,589,722 B`) | Incomplete **Unreal Engine 5 Nanite / DynamicWind `.usd` add-on** (`shrub_european_spindle_01_lg_nanite.usd`, `md`, `sm`, `wind.json`). Contains **`0` texture files** (references external `../textures/` not in zip) and uses `.usd` (unsupported in Godot 4.7). | Poly Haven CC0 (wrong download flavor: UE USD add-on without textures). | **DELETED (`exists=False`)** — Untextured UE Nanite `.usd` sidecar archive; unusable in Godot 4.7. Replace with Poly Haven `.gltf` (`2K`) download. |
| `Photoreal 3D Trees_Shrubs and Cliff Modules/tree_baltic_pine_01_usd.zip` | `67.13 MiB` (`70,386,590 B`) | Incomplete **UE5 Nanite `.usd` add-on** (`tree_baltic_pine_01_lg_foliage.usd` uncompresses to `434 MB` Nanite geometry; **`0` textures**; unsupported `.usd`). | Poly Haven CC0 (wrong download flavor: UE USD add-on). | **DELETED (`exists=False`)** — Untextured 434 MB Nanite `.usd` archive; unusable in Godot 4.7. Replace with Poly Haven `.gltf` (`2K`) or `.blend` download. |
| `Photoreal 3D Trees_Shrubs and Cliff Modules/tree_black_alder_01_usd.zip` | `42.69 MiB` (`44,759,812 B`) | Incomplete **UE5 Nanite `.usd` add-on** (`lg`/`md`/`sm` `.usd` + `wind.json`; **`0` textures**; unsupported `.usd`). | Poly Haven CC0 (wrong download flavor: UE USD add-on). | **DELETED (`exists=False`)** — Untextured UE Nanite `.usd` archive; unusable in Godot 4.7. |
| `Photoreal 3D Trees_Shrubs and Cliff Modules/tree_goat_willow_01_usd.zip` | `59.61 MiB` (`62,508,759 B`) | Incomplete **UE5 Nanite `.usd` add-on** (`lg`/`md`/`sm` `.usd` + `wind.json`; **`0` textures**; unsupported `.usd`). | Poly Haven CC0 (wrong download flavor: UE USD add-on). | **DELETED (`exists=False`)** — Untextured UE Nanite `.usd` archive; unusable in Godot 4.7. |

---

### 2.2 PBR Ground & Bark Surfaces (`8` Files Inspected: `5` Kept, `3` Deleted)

| Exact File Path (under `Gaps & Replacements required after batch 1 of assets assement/`) | Size | Internal Maps & Technical Audit | License & Source Check | Decision & Required Pipeline Action |
| :--- | :--- | :--- | :--- | :--- |
| `Missing PBR Ground and Bark Surfaces required/brown_mud_03_2k.zip` | `33.26 MiB` (`34,877,802 B`) | Poly Haven 2K seamless PBR (`diff_2k.jpg`, `arm_2k.jpg`, `nor_gl_2k.exr`, `nor_dx_2k.exr`, `rough_2k.exr`, `disp_2k.png` + `.blend`/`.gltf`). | **CC0** (`Poly Haven`). | **KEEP + CONVERT** — Fills **wet lakeshore / riverbank mud** Terrain3D layer. Convert `nor_gl_2k.exr` -> 8-bit PNG -> KTX2 (`Terrain3D` `Albedo+Height` / `Normal+Roughness` packed arrays); discard unused DirectX `nor_dx_2k.exr` at build import. |
| `Missing PBR Ground and Bark Surfaces required/mud_forest_2k.zip` | `32.76 MiB` (`34,354,672 B`) | Poly Haven 2K seamless PBR (`diff_2k.jpg`, `arm_2k.jpg`, `nor_gl_2k.exr`, `disp_2k.png` + `.blend`/`.gltf`). | **CC0** (`Poly Haven`). | **KEEP + CONVERT** — Fills **dark woodland humus / wild-boar wallow mud** Terrain3D layer. Convert OpenGL `.exr` normal to KTX2. |
| `Missing PBR Ground and Bark Surfaces required/leafy_grass_2k.zip` | `43.97 MiB` (`46,105,632 B`) | Poly Haven 2K seamless PBR (`diff_2k.jpg`, `arm_2k.jpg`, `nor_gl_2k.exr`, `disp_2k.png` + `.blend`/`.gltf`). | **CC0** (`Poly Haven`). | **KEEP + CONVERT** — Fills **lush green meadow grass** Terrain3D base layer (pairs with Batch 1 `sparse_grass_2k.zip`). Convert `.exr` normal to KTX2. |
| `Missing PBR Ground and Bark Surfaces required/moss_wood_2k.zip` | `33.25 MiB` (`34,869,762 B`) | Poly Haven 2K seamless PBR (`diff_2k.jpg`, `arm_2k.jpg`, `nor_gl_2k.exr`, `disp_2k.png` + `.blend`/`.gltf`). | **CC0** (`Poly Haven`). | **KEEP + CONVERT** — Great **moss-covered decaying wood / log bark** PBR material for ancient forest trunks & deadfall. *(Note: still need a pure green ground-moss Terrain3D texture without wood grain — see §6.2).* |
| `Missing PBR Ground and Bark Surfaces required/pine_bark_2k.zip` | `28.43 MiB` (`29,814,917 B`) | Poly Haven 2K seamless PBR (`diff_2k.jpg`, `arm_2k.jpg`, `nor_gl_2k.exr`, `disp_2k.png` + `.blend`/`.gltf`). | **CC0** (`Poly Haven`). | **KEEP + CONVERT** — Fills **Scots Pine / conifer trunk bark** PBR material! Convert `.exr` normal to KTX2. |
| `Missing PBR Ground and Bark Surfaces required/birch-bark-bl-tjs71s - freepbr.zip` | `13.23 MiB` (`13,873,590 B`) | FreePBR Blender-packed 2K PNGs (`albedo`, `ao`, `height`, `metallic`, `normal-ogl`, `roughness`). | **EXCLUDED (`FreePBR` free tier — Non-Commercial only)**. Explicitly banned in `assets_research.md` §1 (`❌ Avoid: FreePBR free tier`). | **DELETED (`exists=False`)** — Violates commercial-safe licensing guardrail. Replace with CC0 ambientCG `Bark012` / Poly Haven birch bark. |
| `Missing PBR Ground and Bark Surfaces required/grassy-meadow1-bl - freepbr.zip` | `33.28 MiB` (`34,895,072 B`) | FreePBR Blender-packed 2K PNGs. | **EXCLUDED (`FreePBR` free tier — Non-Commercial only)** + redundant with CC0 `leafy_grass_2k.zip`. | **DELETED (`exists=False`)** — Excluded license & already covered by CC0 `leafy_grass_2k.zip`. |
| `Missing PBR Ground and Bark Surfaces required/mossy-ground1-bl - freepbr.zip` | `31.37 MiB` (`32,890,653 B`) | FreePBR Blender-packed 2K PNGs. | **EXCLUDED (`FreePBR` free tier — Non-Commercial only)**. | **DELETED (`exists=False`)** — Violates commercial-safe licensing guardrail. Replace with CC0 ambientCG `Moss001` / `Moss002`. |

---

### 2.3 HDRIs (`2` Files Inspected: `2` Kept — Category **100% Complete**)

| Exact File Path (under `Gaps & Replacements required after batch 1 of assets assement/`) | Size | Resolution & Lighting Audit | License & Source Check | Decision & Role |
| :--- | :--- | :--- | :--- | :--- |
| `Missing HDRIs required/spruit_sunrise_4k.hdr` | `22.73 MiB` (`23,832,541 B`) | `4096×2048` Radiance RGBE `.hdr` (32-bit float IBL). Crisp low-angle golden-hour sunrise over open natural horizon. | **CC0** (`Poly Haven`). | **KEEP** — Fills **Clear Golden-Hour Dawn / Sunrise** sky & IBL slot (`PLAN.md` §9). |
| `Missing HDRIs required/misty_pines_4k.hdr` | `26.19 MiB` (`27,458,255 B`) | `4096×2048` Radiance RGBE `.hdr` (32-bit float IBL). Soft diffused foggy pine-forest morning sky. | **CC0** (`Poly Haven`). | **KEEP** — Fills **Misty / Foggy Pine Morning** sky & volumetric fog IBL slot (`PLAN.md` §9). **HDRI suite (`8/8` weather/time states) is now 100% complete!** |

---

### 2.4 Missing / Replacement Ambience, Footsteps & Equipment Audio (`7` Files Inspected: `7` Kept + Adjusted in §4)

| Exact File Path (under `Gaps & Replacements required after batch 1 of assets assement/`) | Size | Raw Audio Format & Signal Audit | License & Source Check | Decision & Completed Adjustment (§4) |
| :--- | :--- | :--- | :--- | :--- |
| `Missing  Replacement Ambience_Footsteps_Equipment Audio/850515__nicktayloe__wind-through-autumn-trees-loop.flac` | `22.31 MiB` (`23,395,213 B`) | `FLAC`, `48000 Hz`, `24-bit`, Stereo (`2ch`), `94.75s`, peak `-0.80 dBFS`, RMS `-20.66 dBFS`. Clean pure canopy leaf/bough wind with **zero traffic rumble** — but **Godot 4 does NOT natively import `.flac`!** | Freesound (`850515`, `nicktayloe` — log license in `MANIFEST.csv`). | **KEEP SOURCE + ADJUSTED** -> Converted to `48 kHz` Stereo Vorbis seamless loop `wind_forest_canopy_pure_loop_48k.ogg` (`92.25s`, `-4.5 dBFS` peak, `45 Hz` HPF, `1.27 MiB`). Replaces traffic-contaminated Batch 1 `Wind through trees.wav`. |
| `Missing  Replacement Ambience_Footsteps_Equipment Audio/751466-borgory-crickets-chirping-in-the-night-at-the-forest-002_II76aK3Y.wav` | `11.90 MiB` (`12,480,044 B`) | `WAV PCM_16`, `48000 Hz`, Stereo (`2ch`), `65.00s`, peak `-18.3 dBFS`, RMS `-30.5 dBFS`. Clean nocturnal European forest cricket chorus (replaces corrupt `2-byte` Batch 1 file!). | Freesound (`751466`, `borgory`). | **KEEP SOURCE + ADJUSTED** -> Layered with filtered Batch 1 cricket texture & crossfaded into `night_forest_crickets_loop_48k.ogg` (`63.00s`, `-7.7 dBFS` peak, `907.1 KiB`). |
| `Missing  Replacement Ambience_Footsteps_Equipment Audio/open area rain loop.wav` | `8.75 MiB` (`9,179,054 B`) | `WAV PCM_16`, `44100 Hz`, **Mono (`1ch`)**, `104.07s`, peak `-20.0 dBFS`, RMS `-48.3 dBFS`. Clean open-sky rainfall without canopy drips, but mono & `44.1 kHz`. | Freesound (verify URL in `MANIFEST.csv`). | **KEEP SOURCE + ADJUSTED** -> Resampled to `48 kHz`, dual-offset stereo decorrelated, normalized, and crossfaded into `open_area_rain_stereo_loop_48k.ogg` (`60.00s`, `2ch`, `-7.1 dBFS` peak, `933.5 KiB`). |
| `Missing  Replacement Ambience_Footsteps_Equipment Audio/136287-juskiddink-storm-wind_ExxCwQE2.wav` | `10.95 MiB` (`11,476,652 B`) | `WAV PCM_16`, `44100 Hz`, Stereo (`2ch`), `65.06s`, peak `-1.2 dBFS`, RMS `-14.9 dBFS`. Heavy storm gale wind. | Freesound (`136287`, `juskiddink`). | **KEEP SOURCE + ADJUSTED** -> Resampled to `48 kHz`, `-4.4 dBFS` headroom trim, seamless 2s crossfade -> `storm_wind_heavy_loop_48k.ogg` (`63.06s`, `902.8 KiB`). |
| `Missing  Replacement Ambience_Footsteps_Equipment Audio/581125__fission9__distant-thunder-4.wav` | `11.19 MiB` (`11,731,610 B`) | `WAV PCM_24`, **`96000 Hz`**, Stereo (`2ch`), `20.36s`, peak `-5.4 dBFS`, RMS `-32.0 dBFS`. Natural rolling distant thunderclap (`96 kHz` `24-bit` is 2× oversized). | Freesound (`581125`, `fission9` — CC0 on Freesound). | **KEEP SOURCE + ADJUSTED** -> Polyphase resampled `96 kHz -> 48 kHz`, normalized `-3.1 dBFS` -> `distant_thunder_rumble_48k.ogg` (`20.36s`, `237.2 KiB` — **98% smaller!**). |
| `Missing  Replacement Ambience_Footsteps_Equipment Audio/342932__ryansitz__wading-in-shallow-water-footsteps.wav` | `9.67 MiB` (`10,138,022 B`) | `WAV FLOAT` (**`32-bit float`**, unsupported in Godot WAV importer!), `48000 Hz`, Stereo (`2ch`), `26.40s`, peak `-9.1 dBFS`. Authentic shallow wetland/marsh wading steps. | Freesound (`342932`, `ryansitz`). | **KEEP SOURCE + ADJUSTED** -> Downmixed to Mono (`1ch`) for `AudioStreamPlayer3D`, converted `32-bit float -> 16-bit PCM`, normalized `-3.0 dBFS` -> `footsteps_shallow_water_wading_mono_48k.wav` (`26.40s`, `2.42 MiB`). Also used to derive `calm_lakeshore_water_lapping_loop_48k.ogg`! |
| `Missing  Replacement Ambience_Footsteps_Equipment Audio/footsteps on wooden floor.wav` | `2.24 MiB` (`2,347,052 B`) | `WAV PCM_16`, `48000 Hz`, Mono (`1ch`), `24.45s`, peak `-13.4 dBFS`. Clean solid timber steps suitable for observation towers, boardwalks, and wooden bridges. | Freesound (verify URL in `MANIFEST.csv`). | **KEEP SOURCE + ADJUSTED** -> `45 Hz` HPF + normalized `-3.0 dBFS` -> `footsteps_wood_planks_tower_mono_48k.wav` (`24.45s`, `2.24 MiB`). Also layered with gravel mineral transients to synthesize `footsteps_solid_rock_stone_mono_48k.wav`! |

---

## 3. Confirmed Deletions Log (Batch 1 + Batch 2)

### 3.1 Batch 2 Immediate Deletions (`7` Files — `294,904,198` Bytes / `281.24 MiB` — `exists=False` Verified)

1. `Gaps & Replacements required after batch 1 of assets assement/Missing PBR Ground and Bark Surfaces required/birch-bark-bl-tjs71s - freepbr.zip` (`13,873,590 B`) — **Deleted (`exists=False`)**: Excluded non-commercial `FreePBR` free-tier license (`assets_research.md` §1 `❌ Avoid`).
2. `Gaps & Replacements required after batch 1 of assets assement/Missing PBR Ground and Bark Surfaces required/grassy-meadow1-bl - freepbr.zip` (`34,895,072 B`) — **Deleted (`exists=False`)**: Excluded non-commercial `FreePBR` free-tier license + redundant with CC0 `leafy_grass_2k.zip`.
3. `Gaps & Replacements required after batch 1 of assets assement/Missing PBR Ground and Bark Surfaces required/mossy-ground1-bl - freepbr.zip` (`32,890,653 B`) — **Deleted (`exists=False`)**: Excluded non-commercial `FreePBR` free-tier license.
4. `Gaps & Replacements required after batch 1 of assets assement/Photoreal 3D Trees_Shrubs and Cliff Modules/shrub_european_spindle_01_usd.zip` (`35,589,722 B`) — **Deleted (`exists=False`)**: Incomplete Unreal Engine Nanite DynamicWind `.usd` sidecar archive (`0` textures; `.usd` unsupported in Godot 4.7).
5. `Gaps & Replacements required after batch 1 of assets assement/Photoreal 3D Trees_Shrubs and Cliff Modules/tree_baltic_pine_01_usd.zip` (`70,386,590 B`) — **Deleted (`exists=False`)**: Incomplete UE Nanite `.usd` sidecar archive (`434 MB` Nanite foliage mesh, `0` textures; unsupported `.usd`).
6. `Gaps & Replacements required after batch 1 of assets assement/Photoreal 3D Trees_Shrubs and Cliff Modules/tree_black_alder_01_usd.zip` (`44,759,812 B`) — **Deleted (`exists=False`)**: Incomplete UE Nanite `.usd` sidecar archive (`0` textures; unsupported `.usd`).
7. `Gaps & Replacements required after batch 1 of assets assement/Photoreal 3D Trees_Shrubs and Cliff Modules/tree_goat_willow_01_usd.zip` (`62,508,759 B`) — **Deleted (`exists=False`)**: Incomplete UE Nanite `.usd` sidecar archive (`0` textures; unsupported `.usd`).

### 3.2 Batch 1 Immediate Deletions (`3,287` Workspace Files Deleted `exists=False` + `5` Large Blobs Automated in `scripts/purge_excluded_assets.sh`)

- **Immediately Deleted in `/home/user/Wild-Frame-02` (`exists=False` verified — `3,287` files, `25,837,034 B` / `24.64 MiB`):**
  - `Freesound - Sound and audio/Environmental ambience/328293__felixblume__forest-at-night-crickets-cicadas-and-insects-in-the-sian-kaan-biosphere-reserve.wav` (`2 B` corrupt stub; replaced by Batch 2 `751466-borgory-crickets...wav` -> `night_forest_crickets_loop_48k.ogg`).
  - `Kenney - Nature Kit/kenney_nature-kit/Isometric/` (`1,316` 2D isometric PNG sprites — unusable in first-person 3D).
  - `Kenney - Nature Kit/kenney_nature-kit/Side/` (`322` 2D side-view PNG sprites — unusable in first-person 3D).
  - `Kenney - Nature Kit/kenney_nature-kit/Models/DAE format/` (`329` duplicate Collada files — `Models/GLTF format/*.glb` retained).
  - `Kenney - Nature Kit/kenney_nature-kit/Models/FBX format/` (`329` duplicate FBX files).
  - `Kenney - Nature Kit/kenney_nature-kit/Models/OBJ format/` (`658` duplicate OBJ/MTL files).
  - `Kenney - Nature Kit/kenney_nature-kit/Models/STL format/` (`329` untextured 3D-printing STL files).
  - `Kenney - Nature Kit/kenney_nature-kit/Instructions.url`, `Kenney.url`, `Patreon.url` (`3` Windows URL shortcut stubs).
- **Scripted in `scripts/purge_excluded_assets.sh` (`5` pre-compressed `.zip`/`.hdr` blobs, `190,164,812 B` / `181.36 MiB` raw -> `203.55 MiB` base85 reverse-diff):**
  1. `Fab - Quixel Megascans/Biome-by-biome environmental acquisition/common_fern_rhdso_ue_high.zip` (`61,654,773 B`) — UE `.uasset` duplicate of `common_fern_rhdso_high.zip` (`.fbx` + PBR).
  2. `Fab - Quixel Megascans/Biome-by-biome environmental acquisition/trees-and-bush-pack-lowpoly.zip` (`29,272,309 B`) — Redundant stylized low-poly `.fbx` pack superseded by Kenney GLBs + Quaternius CC0 kits.
  3. `Poly Haven/HDRIs/autumn_forest_01_4k.hdr` (`29,330,531 B`) — Redundant autumn forest HDRI (`autumn_forest_04_4k.hdr` retained).
  4. `Poly Haven/HDRIs/autumn_forest_03_4k.hdr` (`29,786,052 B`) — Redundant autumn forest HDRI (`autumn_forest_04_4k.hdr` retained).
  5. `Poly Haven/HDRIs/rainforest_trail_4k.hdr` (`29,890,662 B`) — Out-of-biome tropical rainforest HDRI (`nature_reserve_forest_4k.hdr` retained for European temperate reserve).

---

## 4. Completed 4A.5 Audio Adjustment & Synthesis Suite (`32` Verified `48000 Hz` Files — **100% Complete**)

Per your instruction on **4A.5**, every single Ambience, Footstep, and First-Person Equipment sound across Batch 1 and Batch 2 has now been adjusted (`32-bit float` / `32-bit int` / `24-bit` -> `16-bit PCM`, `.flac` -> `.ogg`, `96 kHz` & `44.1 kHz` -> `48000 Hz`, stereo/3-ch -> mono for 3D spatialized SFX, mono -> decorrelated stereo for open rain, quiet `-30+ dBFS` clips normalized, seamless equal-power crossfades applied) **and** all missing surface/equipment clips were synthesized from the authentic acoustic recordings in the repository. All original source files remain untouched alongside the `32` Godot-ready outputs (`28.34 MiB` total).

### 4.1 Environmental Ambience & Weather (`14` Stereo `48000 Hz` `OGG/VORBIS` Files in `Freesound - Sound and audio/Environmental ambience/`)

| Godot-Ready File (`48 kHz` Stereo `OGG/VORBIS`) | Duration | Peak / RMS | Size | Adjustment / Synthesis Performed |
| :--- | :--- | :--- | :--- | :--- |
| `wind_forest_canopy_pure_loop_48k.ogg` | `92.25s` | `-4.5 / -24.2 dBFS` | `1,304.4 KiB` | Converted from Batch 2 `.flac` (`24-bit`), `45 Hz` rumble HPF, 2.5s equal-power seamless loop crossfade. |
| `night_forest_crickets_loop_48k.ogg` | `63.00s` | `-7.7 / -22.9 dBFS` | `907.1 KiB` | Normalized Batch 2 `751466-borgory-crickets` + subtle high-band (`>1.8 kHz`) Batch 1 cricket texture, 2.0s seamless loop. |
| `open_area_rain_stereo_loop_48k.ogg` | `60.00s` | `-7.1 / -35.3 dBFS` | `933.5 KiB` | Resampled Batch 2 `open area rain loop.wav` (`44.1k` Mono -> `48k` decorrelated Stereo), `65 Hz` HPF, normalized, 2.0s loop. |
| `storm_wind_heavy_loop_48k.ogg` | `63.06s` | `-4.4 / -18.2 dBFS` | `902.8 KiB` | Resampled Batch 2 `136287-juskiddink-storm-wind` (`44.1k -> 48k`), `-4.4 dBFS` peak trim, 2.0s seamless loop. |
| `distant_thunder_rumble_48k.ogg` | `20.36s` | `-3.1 / -29.7 dBFS` | `237.2 KiB` | Downsampled Batch 2 `581125__fission9__distant-thunder-4.wav` (`96 kHz` `24-bit` -> `48 kHz`), normalized `-3.1 dBFS` one-shot. |
| `calm_lakeshore_water_lapping_loop_48k.ogg` | `64.00s` | `-7.2 / -27.7 dBFS` | `617.4 KiB` | **Synthesized / Derived** from low-passed `Stream river ambience` swell modulation + time-stretched gentle wave laps from `wading-in-shallow-water` + whisper of `Wind through tall grass` reeds; 2.0s seamless loop. |
| `open_meadow_wind_loop_48k.ogg` | `64.00s` | `-5.3 / -21.9 dBFS` | `1,061.9 KiB` | Adjusted Batch 1 `Open meadow wind.wav` (`44.1k -> 48k`), `45 Hz` HPF, 2.0s seamless loop. |
| `stream_river_ambience_loop_48k.ogg` | `64.00s` | `-5.9 / -20.8 dBFS` | `930.0 KiB` | Boosted quiet Batch 1 `Stream river ambience.wav` (was `-32.0 dBFS` peak -> `-5.9 dBFS`), `55 Hz` HPF, 2.0s seamless loop. |
| `wind_tall_grass_reeds_loop_48k.ogg` | `58.00s` | `-5.6 / -24.1 dBFS` | `661.5 KiB` | Adjusted Batch 1 `Wind through tall grass.wav` (`48k`), `50 Hz` HPF, normalized `-5.6 dBFS`, 2.0s seamless loop. |
| `forest_birds_and_breeze_loop_48k.ogg` | `27.92s` | `-5.6 / -24.5 dBFS` | `402.9 KiB` | Boosted quiet Batch 1 `natural_forest_birds_wind_loop...` (was `-29.7 dBFS` -> `-5.6 dBFS`), `110 Hz` HPF, 2.0s loop. |
| `forest_dawn_bird_chorus_loop_48k.ogg` | `72.00s` | `-4.5 / -24.7 dBFS` | `1,052.9 KiB` | Converted `99.1 MB` Batch 1 `Forest dawn birdsong - Bird chorus.wav` into `1.03 MiB` `48 kHz` seamless Vorbis loop (**99% RAM/disk reduction!**). |
| `rain_forest_canopy_drip_loop_48k.ogg` | `64.00s` | `-6.2 / -36.5 dBFS` | `1,066.2 KiB` | Converted Batch 1 `Rain through forest canopy.wav` (`44.1k -> 48k`), `65 Hz` HPF, normalized, 2.0s seamless loop. |
| `summer_cicadas_insects_loop_48k.ogg` | `39.52s` | `-8.7 / -25.9 dBFS` | `462.6 KiB` | Converted Batch 1 `Cicadas.wav` (`44.1k -> 48k`), `900 Hz` HPF to strip low-end noise, 2.0s seamless loop. |
| `distant_woodland_birds_loop_48k.ogg` | `46.41s` | `-6.2 / -30.1 dBFS` | `680.5 KiB` | Converted Batch 1 `distant woodland birds.wav` (`44.1k -> 48k`), `180 Hz` HPF, normalized `-6.2 dBFS`, 2.0s loop. |

### 4.2 Surface Footstep Banks (`7` Mono `48000 Hz` `16-bit PCM WAV` Files in `Freesound - Sound and audio/Footsteps/`)

All 7 game terrain & structure surface types (`PLAN.md` §6, §21.5) are now `1-channel Mono`, `48000 Hz`, `16-bit PCM .wav` normalized to `-3.0 dBFS` peak for `AudioStreamPlayer3D` random-pitch slice playback:

| Godot-Ready File (`48 kHz` Mono `16-bit PCM WAV`) | Duration | Peak / RMS | Size | Adjustment / Synthesis Performed |
| :--- | :--- | :--- | :--- | :--- |
| `footsteps_long_grass_mono_48k.wav` | `25.00s` | `-3.0 / -31.6 dBFS` | `2,343.8 KiB` | Fixed Batch 1 `footsteps-on-long-grass.wav` (**was broken `3-channel` `32-bit float` at `-37.9 dBFS`** -> cleanest mic channel extracted, `16-bit PCM` Mono `48 kHz`, boosted `+34.9 dB`). |
| `footsteps_mud_mono_48k.wav` | `25.00s` | `-3.0 / -36.6 dBFS` | `2,343.8 KiB` | Fixed Batch 1 `mud footsteps.wav` (**was `32-bit int` Stereo at `-32.1 dBFS`** -> `16-bit PCM` Mono `48 kHz`, boosted `+29.1 dB`). |
| `footsteps_shallow_water_wading_mono_48k.wav` | `26.40s` | `-3.0 / -38.7 dBFS` | `2,475.2 KiB` | Fixed Batch 2 `342932__ryansitz__wading-in-shallow-water-footsteps.wav` (**was `32-bit float` Stereo** -> `16-bit PCM` Mono `48 kHz`, `-3.0 dBFS`). |
| `footsteps_wood_planks_tower_mono_48k.wav` | `24.45s` | `-3.0 / -25.8 dBFS` | `2,292.0 KiB` | Normalized Batch 2 `footsteps on wooden floor.wav` (`-13.4 -> -3.0 dBFS`, `45 Hz` HPF) for observation towers, bridges & boardwalks. |
| `footsteps_solid_rock_stone_mono_48k.wav` | `13.50s` | `-3.0 / -27.6 dBFS` | `1,265.7 KiB` | **Synthesized / Derived** (`16` distinct rock/cliff footsteps): combined damped `95–340 Hz` rubber-sole impact thud from `wooden floor` steps + tight `1.3–6.2 kHz` `18 ms` mineral grit transient from `Gravel footsteps` (without loose pebble roll tail). |
| `footsteps_gravel_trail_mono_48k.wav` | `11.87s` | `-3.0 / -34.0 dBFS` | `1,112.4 KiB` | Converted Batch 1 `Gravel footsteps.wav` (`44.1k` Stereo -> `48k` `16-bit PCM` Mono, `-3.0 dBFS`). |
| `footsteps_dry_leaves_litter_mono_48k.wav` | `24.00s` | `-3.0 / -33.1 dBFS` | `2,250.0 KiB` | Converted Batch 1 `footsteps-dry-leaves.wav` (`44.1k` Stereo -> `48k` `16-bit PCM` Mono, `-3.0 dBFS`). |

### 4.3 First-Person Camera, Equipment & Presence Foley (Stage 9: `3` of the original `11` Mono `48000 Hz` `16-bit PCM WAV` Files remain in `Freesound - Sound and audio/equipment sounds/`)

> **Stage 9 update:** the author's own recordings replaced the other 8 files (see `CREDITS.md` §4.3); only `camera_command_dial_clicks_mono_48k.wav`, `paper_map_unfold_and_fold_mono_48k.wav` and `player_breath_hold_and_release_mono_48k.wav` remain on disk. The rows for removed files are kept below as history.

| Godot-Ready File (`48 kHz` Mono `16-bit PCM WAV`) | Duration | Peak / RMS | Size | Adjustment / Synthesis Performed |
| :--- | :--- | :--- | :--- | :--- |
| `camera_shutter_single_mono_48k.wav` | `1.06s` | `-1.5 / -27.7 dBFS` | `99.2 KiB` | Converted Batch 1 `DSLR single shutter - nikon-d800-single-shot.wav` (`24-bit` Stereo -> `16-bit` Mono `48 kHz`, `-1.5 dBFS`). |
| `camera_shutter_burst_mono_48k.wav` | `1.32s` | `-1.5 / -27.4 dBFS` | `124.1 KiB` | Converted Batch 1 `DSLR burst shutter - Canon EOS M200 Camera.wav` (`44.1k` Stereo -> `48k` `16-bit` Mono, `-1.5 dBFS`). |
| `camera_autofocus_motor_normalized_mono_48k.wav` | `8.00s` | `-4.0 / -36.1 dBFS` | `750.0 KiB` | Boosted ultra-quiet Batch 1 `Camera autofocus motor - canon-60d-autofocus.wav` (was `-31.2 dBFS` Stereo -> `-4.0 dBFS` `16-bit` Mono `48 kHz`, `120 Hz` HPF). |
| `camera_zoom_lens_servo_mono_48k.wav` | `3.77s` | `-4.0 / -31.3 dBFS` | `353.2 KiB` | Converted Batch 1 `Camera zoom lens motor.wav` (`44.1k` Stereo -> `48k` `16-bit` Mono, `-4.0 dBFS`). |
| `backpack_zipper_open_close_mono_48k.wav` | `4.50s` | `-3.5 / -24.0 dBFS` | `421.9 KiB` | Converted Batch 1 `Backpack zipper.wav` (`24-bit` Stereo -> `16-bit` Mono `48 kHz`, `-3.5 dBFS`). |
| `camera_command_dial_clicks_mono_48k.wav` | `2.40s` | `-4.0 / -36.9 dBFS` | `225.0 KiB` | **Synthesized / Derived** (`6` crisp pitch-varied detent clicks for ISO / Aperture / Shutter-Speed / Exposure-Comp dials) isolated & high-passed (`>950 Hz`, `2.8 ms` decay) from Nikon D800 mechanical transient. |
| `camera_strap_cloth_rustle_mono_48k.wav` | `3.20s` | `-6.0 / -31.7 dBFS` | `300.0 KiB` | **Synthesized / Derived** (2 camera raise/lower cloth-friction gestures + subtle `3.9/6.2 kHz` metal strap-lug micro-clink) shaped from `280–4200 Hz` fabric friction bands. |
| `tripod_deploy_and_lock_mono_48k.wav` | `3.80s` | `-3.5 / -30.2 dBFS` | `356.3 KiB` | **Synthesized / Derived** (telescoping aluminum leg slide + 3 flip-lock latch snaps + damped ground-plant thud) from filtered `Backpack zipper` + pitched shutter latch + `280 Hz` low-passed wood thud. |
| `binoculars_raise_and_focus_mono_48k.wav` | `3.00s` | `-6.0 / -28.8 dBFS` | `281.3 KiB` | **Synthesized / Derived** (soft rubberized grip raise + damped `140–780 Hz` focus-wheel turn) from cloth gesture + low-passed zoom servo. |
| `paper_map_unfold_and_fold_mono_48k.wav` | `3.40s` | `-5.0 / -27.8 dBFS` | `318.8 KiB` | **Synthesized / Derived** (2 map-unfold + 2 map-fold crisp paper creases) from pitch-shifted (`+22%`) `0.9–8.5 kHz` dry-leaf cellulose transients + airy paper-sheet flap. |
| `player_breath_hold_and_release_mono_48k.wav` | `5.20s` | `-10.0 / -28.9 dBFS` | `487.5 KiB` | **Synthesized / Derived** (gentle `1.0s` telephoto focus-steadying inhale -> `2.4s` silent breath-hold -> `1.4s` soft exhale release) via 3-formant vocal-tract filtering (`380–650`, `1250–1750`, `2300–3200 Hz`). |

---

## 5. Summary of Batch 1 Retained Assets & Known Caveats

For single-file reference, the valid Batch 1 baseline (`Fab - Quixel Megascans/`, `Kenney - Nature Kit/`, `Poly Haven/`, `Quaternius/`) remains preserved with these exact pipeline notes discovered in Turn 1:
- **Misnamed / Decal Megascans in `Fab - Quixel Megascans/`:**
  1. `Photorealistic surface materials/silver birch bark_4k.zip` (`11.36 MiB`) — Internal Megascans ID `wdnhdgt` is **`Pine_Tree_Litter` (`pine_needles_02` scatter decal)**, NOT silver birch bark! Keep as conifer forest-floor pine-needle scatter decal; still need actual Silver Birch Bark PBR (§6.2).
  2. `Photorealistic surface materials/moss_uhxdfdvh_4k.zip` (`18.61 MiB`) — Internal Megascans ID `uhxdfdvh` is an **opacity-masked moss patch decal (`2K` JPG + Opacity)**, NOT a seamless tiling Terrain3D surface! Keep for trunk/rock moss decals; still need seamless tiling Green Moss PBR (§6.2).
  3. `Biome-by-biome environmental acquisition/forest_terrain_tletcalfa_high.zip` (`68.89 MiB`) — `2.53 m × 2.34 m` `21,796`-tri 3D mossy forest-mound mesh prop (not a full Terrain3D heightmap). Keep as hero forest-floor mound prop; convert `.fbx` -> `.glb`.
- **Valid Retained Blockout & Photoreal Base:**
  - `Kenney - Nature Kit/kenney_nature-kit/Models/GLTF format/` (`329` CC0 `.glb` blockout meshes + `License.txt`, `Preview.png`, `Sample.png`) — **100% ready for Stage 1–2 greybox**.
  - `Quaternius/` (`Stylized_Nature_MegaKitStandard.zip` + `Ultimate Nature Pack by Quaternius.zip`, CC0) — Preserve zipped as optional greybox supplement; do not mix stylized meshes into Stage 8 photoreal pass.
  - `Poly Haven/` (`2` 3D `.gltf.zip` rocks/branches, `6` retained temperate/overcast/sunset/night 4K `.hdr` skies + `2` Batch 2 `.hdr` skies = **`8/8` complete**, `10` retained 2K/4K PBR `.zip`s + `5` Batch 2 2K PBR `.zip`s = **`15` seamless PBR materials**).
  - `Fab - Quixel Megascans/` (`13` retained 3D foliage/deadfall/rock/stump packs + `3` seamless rock/soil PBR packs + `2` pine-litter/moss decals + `1` Batch 2 Nordic cliff `.glb`).

---

## 6. Remaining Replacements Still Needed in Audited 4A Categories

1. **4A.1 Licensing & Attribution Manifests (`attribution.csv` / `MANIFEST.csv`) — AUDIO COMPLETED IN STAGE 9 (see `CREDITS.md` §4); non-audio licences follow after Stage 9:**
   - Deferred ("We'll do this later - Manifests"). Not forgotten — scheduled as a mandatory pre-Stage 9 export gate in §7 below (including verifying the Sketchfab/Fab license of `3_english_oak_set_quercus_robur_updated.glb` and logging all Freesound author attributions).
2. **4A.2 Photoreal 3D Conifers, Wetland Deciduous Trees & Extra Shrubs (Replacing the 4 Deleted Untextured `_usd.zip` Archives — Needed Before Stage 8):**
   - When re-downloading from **Poly Haven** (CC0) or **Fab / Megascans**, select the **`.gltf` (`2K`)** or **`.blend` (`2K`, with textures included)** download package — **NEVER** the Unreal Engine `_usd.zip` DynamicWind sidecar:
     - **Conifer Trees (2–3 variants):** e.g., Poly Haven `tree_baltic_pine_01_2k.gltf.zip` (or Scots Pine / Norway Spruce `.glb`/`.gltf.zip`).
     - **Wetland / Pioneer Deciduous Trees (2–3 variants):** e.g., Poly Haven `tree_goat_willow_01_2k.gltf.zip`, `tree_black_alder_01_2k.gltf.zip`, and a Silver Birch (`Betula pendula`) `.glb`/`.gltf.zip`.
     - **Woodland Shrubs (1–2 extra variants):** e.g., Poly Haven `shrub_european_spindle_01_2k.gltf.zip` + `shrub_01_2k.gltf.zip` / `shrub_02_2k.gltf.zip` to complement `shrub_04_2k.zip`.
3. **4A.3 Two Seamless CC0 2K PBR Textures (Replacing the Deleted Non-Commercial FreePBR Zips — Needed Before Stage 8):**
   - **Silver Birch Bark (`2K` seamless PBR `.zip`, CC0):** e.g., **ambientCG `Bark012`** (`Bark012_2K-PNG.zip`) or `Bark007_2K-PNG.zip`.
   - **Seamless Green Forest Moss Ground (`2K` seamless PBR `.zip`, CC0):** e.g., **ambientCG `Moss001_2K-PNG.zip`** or `Moss002_2K-PNG.zip` (for Terrain3D ancient-forest floor splatmap).
4. **4A.4 HDRIs:** **NONE — 100% COMPLETE!**
5. **4A.5 Ambience, Footsteps & FP Equipment Audio:** **NONE — 100% COMPLETE!**

---

## 7. Complete 4B Pending Asset Categories & Stage-by-Stage Reminder Schedule (`PLAN.md` Stages 0–9)

None of the **4B** categories below are forgotten or audited as missing errors — they are intentionally staged for later milestones. Per your directive, here is the complete **4B Asset Schedule** mapped to the exact `PLAN.md` development stages that require each item. **Before starting each stage's human-gate, you will receive an explicit pre-stage asset reminder for that stage's rows.**

| Target Stage (`PLAN.md` §16) | Stage Name | Required Pending Assets (4B + Deferred 4A Items) | Exact Technical Spec & Recommended CC0 / Allowed Sources (`PLAN.md` §21, `assets_research.md`) | Pre-Stage Reminder Trigger |
| :--- | :--- | :--- | :--- | :--- |
| **Stage 0** | Foundation, Architecture & Tooling | **None required!** All Stage 0 scaffolding uses Godot 4.7 project config, directory structure, buses, and import scripts (`scripts/purge_excluded_assets.sh` can be run when consolidating `origin/main`). | N/A | Ready whenever you authorize Stage 0. |
| **Stage 1** | Greybox Sanctuary, Terrain & First-Person Movement | **None required!** Covered 100% by retained `Kenney - Nature Kit` (`329` `.glb`s), base Terrain3D PBRs, and our **7 completed Mono `48 kHz` Footstep `.wav`s** + **`player_breath_hold_and_release_mono_48k.wav`**. | Already in workspace (`Freesound - Sound and audio/Footsteps/` & `Kenney - Nature Kit/`). | No external uploads needed before Stage 1. |
| **Stage 2** | Camera Simulation, Viewfinder & Photo Capture | **1. 4B — Viewfinder & HUD Vector Icons (SVG)**<br>**2. 4B — Clean UI / Telemetry Fonts (`.ttf` / `.otf`)**<br>*(Optional: First-Person Hands/Camera Viewmodel `.glb` — or procedural/hidden body in viewfinder mode per `PLAN.md` §7).* | **Icons (`SVG`, 1.5–2px stroke):** Lucide Icons (`ISC`) / Tabler Icons (`MIT`) / Kenney Input Prompts (`CC0`) — battery, SD card, AF point brackets, metering mode, histogram toggle, exposure scale ticks, tripod indicator.<br>**Fonts (`OFL`):** `Inter` or `Source Sans 3` (UI labels) + `JetBrains Mono` (shutter `1/1000`, `f/2.8`, `ISO 400` telemetry).<br>*(Camera audio is **100% ready** in `equipment sounds/`!)* | **REMIND BEFORE STAGE 2 STARTS** |
| **Stage 3** | Photo Evaluation, Field Guide & Progression | **1. 4B — Journal / Field Guide Typography & UI Paper/Stamp Accents**<br>**2. 4B — Subtle UI Feedback SFX (`4–6` short `.wav`s)** | **Font (`OFL`):** `Lora` or `Newsreader` serif for the naturalist Field Guide / species entries (`assets_research.md` §6).<br>**Icons/Badges (`SVG`/`PNG`):** Bronze/Silver/Gold/Diamond photo-rating stars/medals, species silhouette placeholders, map pin icons.<br>**UI SFX (`Mono/Stereo 48 kHz 16-bit .wav`):** Kenney UI Audio (`CC0`) — soft journal page turn, tab switch, photo pin, discovery chime. | **REMIND BEFORE STAGE 3 STARTS** |
| **Stage 4** | Core Wildlife AI Framework + First 3 Species (*Red Deer, European Robin, Red Fox*) | **1. 4B — Rigged & Animated 3D Models (`.glb`) for First 3 Species:**<br>• **Red Deer** (*Cervus elaphus* — stag/hind)<br>• **European Robin** (*Erithacus rubecula*)<br>• **Red Fox** (*Vulpes vulpes*)<br>**2. 4B — Species Vocalizations & Movement SFX (First 3 Species)** | **3D Models (`.glb`, `2k–15k` tris, skeletal rig + `Idle`, `Feed/Forage`, `Walk`, `Trot/Flee`, `Alert/Look`, `Takeoff/Perch/Fly` for Robin):** Sketchfab (`CC0`/`CC-BY`), Fab Standard, or Quaternius Animals (`CC0` placeholder if photoreal rigged mesh is staged later).<br>**Wildlife Audio (`Mono 48 kHz 16-bit .wav` for `AudioStreamPlayer3D`):** Xeno-canto (`CC-BY`, **strictly filter out `CC-BY-NC` / `CC-BY-ND`!**) & Freesound (`CC0`/`CC-BY`) — Red Deer bellow/bark + hoof brush, Robin song + alarm *tic-tic* + wing flutter, Red Fox bark/yip + brush rustle. | **REMIND BEFORE STAGE 4 STARTS** |
| **Stage 5** | Full Wildlife Roster (**Remaining 9–13 Species** across Forest, Meadow, Lake/Wetland & Nocturnal Biomes) | **1. 4B — Rigged & Animated 3D Models (`.glb`) for Remaining Species (`PLAN.md` §10):**<br>• *Large/Medium Mammals:* Wild Boar, Roe Deer, European Badger, Eurasian Beaver (or Otter), European Hare<br>• *Waterbirds & Raptors:* Grey Heron, Mute Swan / Mallard, Common Kingfisher, White-tailed Eagle / Common Buzzard, Tawny Owl / Barn Owl<br>• *Woodland Birds / Small Fauna:* Great Spotted Woodpecker, Red Squirrel, Common Frog (optional ambient fauna: butterflies/dragonflies particle sheet)<br>**2. 4B — Species Vocalizations & Wing/Water/Brush SFX for All Remaining Species** | **3D Models (`.glb`, rigged with state-machine clips matching `PLAN.md` §10 behaviors):** Sketchfab (`CC0`/`CC-BY`) / Fab Standard (`1.5k–15k` tris LOD0 + LOD1/LOD2 + KTX2 maps).<br>**Wildlife Audio (`Mono 48 kHz 16-bit .wav`):** Xeno-canto (`CC-BY` commercial-allowed only!) & Freesound (`CC0`/`CC-BY`) — woodpecker drumming (`AudioStreamPlayer3D` landmark cue!), owl hoots, heron squawk, kingfisher *chee-kee* whistle, boar grunts/rooting, swan/duck calls & water splash takeoff. | **REMIND BEFORE STAGE 5 STARTS** |
| **Stage 6** | Dynamic Weather, Time-of-Day, Fog & Acoustics | **4B — Color-Grading LUTs (`3D/2D Neutral + Film-Stock Lookup Tables`, PNG/EXR)** *(Optional in Stage 6, finalized in Stage 8)* | **LUTs (`256×16` or `1024×32` neutral strip PNGs, CC0):** Subtle natural filmic tonemap presets (Neutral Daylight, Crisp Morning Mist, Warm Golden Hour, Cool Twilight).<br>*(All **8/8 4K HDRIs** and all **14 Stereo `48 kHz` weather/time `.ogg` loops** are **100% complete**!)* | **REMIND BEFORE STAGE 6 STARTS** *(Optional LUT check only; sky & weather audio already 100% ready)* |
| **Stage 7** | Tools, Hides, Landmarks, Quests & Exploration | **1. 4B — Architectural & Sanctuary Landmark 3D Props (`.glb`):**<br>• Ranger Outpost / Sanctuary Cabin exterior<br>• Wooden Observation Tower & Photography Hide / Blind<br>• Wetland Timber Boardwalk Modules & Footbridge<br>• Trailhead Signposts, Wayfinding Markers, Wooden Fence, Camp Bench/Table<br>**2. 4B — Equipment World-Prop Meshes (`.glb`, optional):** Tripod world mesh, Portable Pop-Up Hide tent mesh | **3D Models (`.glb` with 2K PBR maps, `1k–15k` tris + static collision shapes):** Poly Haven (`CC0`), Sketchfab (`CC0`/`CC-BY`), or Fab Standard modular wooden architecture.<br>*(Wooden plank footsteps, tripod deploy, binoculars, map unfold, and backpack zipper SFX are **100% ready**!)* | **REMIND BEFORE STAGE 7 STARTS** |
| **Stage 8** | Photoreal Environment Art Replacement, Lighting & Optimization | **1. Remaining 4A.2 Replacements:** Textured `.glb`/`.gltf.zip` Photoreal **Conifers** (Pine/Spruce), **Wetland Deciduous Trees** (Willow/Birch/Alder), and **1–2 Extra Shrubs** (replacing the 4 deleted `_usd.zip` packs)<br>**2. Remaining 4A.3 Replacements:** CC0 2K seamless **Silver Birch Bark** (`Bark012`) & **Green Forest Moss** (`Moss001`) PBR zips<br>**3. 4B — Sparse Ambient Music & Stingers (`.ogg`) + Final Color-Grading LUTs** | **4A.2/4A.3:** Poly Haven `.gltf` (`2K`) & ambientCG `2K-PNG` (`CC0`).<br>**4B Music (`Stereo 48 kHz .ogg`, sparse piano/strings cues — dawn cue, sanctuary cabin theme, rare-species discovery stinger):** OpenGameArt / Freesound / Incompetech (`CC0` or `CC-BY`). | **REMIND BEFORE STAGE 8 STARTS** |
| **Stage 9** | Polish, Accessibility, Save/Load, Attribution Verification & Export | **4A.1 — `MANIFEST.csv` & `CREDITS.md` Audit** | Every retained asset's exact source URL, author, license (`CC0`, `CC-BY 4.0`, `Fab Standard`, `MIT`, `OFL`), and verbatim credit line verified before release build (`PLAN.md` §16 Stage 9, §21.6). | **Audio done in Stage 9:** five CC BY 4.0 recordings carry verbatim credit lines, all other Freesound audio is CC0, the rest is author-original, and there is no Xeno-canto material (`CREDITS.md` §4). Non-audio licences (Stage 9 trees and any outstanding models) are collected after Stage 9. |

---

## 8. Workspace Readiness & STOP Confirmation

- **No Stage 0 or game systems were started or modified** (`PLAN.md` §16/§23 `human-gate` strictly respected).
- **All 7 unusable/excluded Batch 2 files (`281.24 MiB`) and 3,287 redundant/corrupt Batch 1 workspace files (`24.64 MiB`) are deleted (`exists=False` verified)**, with `scripts/purge_excluded_assets.sh` ready for the remaining 5 large pre-compressed Batch 1 blobs.
- **All 32 Godot-ready `48000 Hz` Ambience (`.ogg`), Footstep (`.wav`), and First-Person Equipment Foley (`.wav`) files (`28.34 MiB`) are generated, DSP-verified, and stored in `Freesound - Sound and audio/`** alongside preserved original sources.
- **Audit complete — STOPPING here and awaiting your direction.**
