# WILD FRAME — Stage 2 Report: Large World & Terrain

**Version:** `0.3.0-stage2`  
**Engine:** Godot `4.7.2-stable` (`Forward+`, Linux `x86_64` headless & desktop verified)  
**Branch:** `arena/77fe31a4-wild-frame-02`  
**Verification Status:** **PASS** — `34` project `.gd` files (`0` convention violations), clean headless `--import` & `--smoke-boot`, **`193 / 193` headless assertions passing (`54` Stage 0 + `78` Stage 1 + `61` Stage 2)** with **`0` warnings, `0` script errors, and `0` leaked `ObjectDB` / `Resource` instances**.

---

## 1. Forensic Audit & Integration of `"Stage 2 Optional 4B assets uploads"` (`02929c1`)

Before building Stage 2, all **15 uploaded files (`73.43 MiB`)** under `origin/main:"Stage 2 Optional 4B assets uploads"` were forensically inspected for licensing, geometry scale, embedded buffer hygiene, and UI design compliance. Original uploads on `main` remain 100% untouched, while compact, game-ready assets (`~32.8 MB` total across fonts, icons, landmarks, foliage, and packed PBR terrain textures) were generated into `res://`:

### 1.1 UI & Telemetry Fonts (`SIL Open Font License 1.1` — Approved & Wired)
- **`Inter font.zip` (`19.51 MiB`)** -> Extracted `Inter-Regular.ttf` (`400`, `334 KB`), `Inter-Medium.ttf` (`500`, `335 KB`), and `Inter-OFL.txt` into `res://ui/fonts/` (`unslop` two-weight discipline). Wired as `default_font` and `HeadingLabel`/`Button` font in `res://ui/theme/wf_theme.tres`.
- **`JetBrainsMono-2.304 font.zip` (`5.36 MiB`)** -> Extracted `JetBrainsMono-Regular.ttf` (`267 KB`) and `JetBrainsMono-OFL.txt` into `res://ui/fonts/`. Wired as the `MonoLabel` theme variation in `res://ui/theme/wf_theme.tres` for tabular GPS coordinates, distances, and camera telemetry.

### 1.2 GPS Map & HUD Line Icons (`6` SVGs — Normalized to Monochrome `1.75px` Stroke)
- **Clean Monochrome Uploads:** `Campsite Marker SVG.svg`, `Observation Tower Marker SVG.svg`, `Photography Blind Marker SVG.svg`, `Scenic Overlook Marker SVG.svg`.
- **Gradient Uploads Normalized per `unslop` Pass 2 & Pass 3:** `Camera Viewfinder Icon SVG.svg` and `Compass_Player Direction Arrow SVG.svg` contained hardcoded multi-hue `<linearGradient>` cyan/emerald fills (`#2DD4BF -> #38BDF8`, `#34D399 -> #047857`). All 6 vector geometries were normalized into crisp monochrome `#FFFFFF` `1.75px` stroke SVGs in `res://ui/icons/map/` (`icon_camp.svg`, `icon_tower.svg`, `icon_blind.svg`, `icon_overlook.svg`, `icon_player_arrow.svg`, `icon_viewfinder.svg`) so Godot `modulate` tints them cleanly to `COLOR_TEXT_PRIMARY` (`#E6EAE7`) or our single warm amber accent (`#D69A43`) with zero gradient slop.

### 1.3 Landmark `.glb` Props (`5` `.glb`s + `Wooden Cabin credits.txt` — Optimized & Grounded)
| Uploaded File | Raw Size | Optimized `res://world/landmarks/` Path | Optimized Size | Forensic Notes & Fixes Applied |
| :--- | :---: | :--- | :---: | :--- |
| `Ranger camp Cabin.glb` | `4.01 MiB` | `ranger_camp_cabin.glb` | `3.68 MiB` | Real-meter (`8.9 × 5.8 × 8.1 m`) log cabin; placed at **Central Ranger Camp (`0, 0`)** with wooden porch/body colliders. |
| `wildlife observation tower.glb` | `8.22 MiB` | `observation_tower.glb` | `2.83 MiB` | Real-meter (`5.7 × 10.8 × 5.7 m`) timber watchtower; embedded PNGs compressed; placed at **NW Alpine Ridge (`-1180, -1120`)** and **SE Scenic Overlook (`520, 1180`)**. |
| `lakeshore wildlife photography blind.glb` | `6.34 MiB` | `lakeshore_blind.glb` | `1.94 MiB` | Real-meter (`5.2 × 5.1 × 6.2 m`) elevated hide; placed on **Mirror Lake's western reed shore (`790, -980`)** with approach boardwalk. |
| `timber_boardwalk_full.glb` | `11.59 MiB` | `timber_boardwalk.glb` | **`842 KB`** | `THREE.GLTFExporter` had embedded `9.35 MB` of `node.extras` JSON metadata on a `7,312`-tri model! Stripping `extras` + compressing maps reduced it by **93%** (`23.8 m` boardwalk placed at **SW Marsh** and **NE Lakeshore Blind** with `surface_id = &"wood"` planks). |
| `wooden_cabin.glb` + `Wooden Cabin credits.txt` | `18.39 MiB` | `ranger_station_cabin.glb` | **`609 KB`** | **CC-BY-4.0** by **Gunnar Correa** (`https://skfb.ly/6WPzZ`) — recorded in `MANIFEST.csv` & `CREDITS.md`. Stripped the `3,479 m` Sketchfab backdrop sphere (`RoundLight`), normalized centimeter scale to `~6.8 m` width, and compressed 4K PNGs; placed at **North Pine Ranger Outpost (`80, -1480`)**. |

Additionally, `3_english_oak_set_quercus_robur_updated.glb` (`ALPHA_BLEND` -> `ALPHA_MASK` `alphaCutoff = 0.5` per `ASSET_AUDIT_REPORT.md` §2.1, `2.3 MB`) and `huge_nordic_coastal_cliff_vefkehbva_high.glb` (`56.5 MiB` -> `1.9 MB` at **Eagle Aerie Crag `1520, 1520`**) were integrated into `res://world/foliage/`.

---

## 2. Stage 2 Subsystems Implemented

1. **`4.096 km × 4.096 km` (`16.78 km²`) Authored `Terrain3D` Reserve (`data/world/reserve_layout.gd`, `world/terrain/reserve_terrain_generator.gd`):**
   - Populates **16 active `Terrain3DRegion`s (`4 × 4` grid of `1024 m × 1024 m` regions)** across `X, Z ∈ [-2048, +2048] m` using fast lookup-table `PackedFloat32Array` / `PackedInt32Array` buffer generation (`0` per-pixel Variant marshaling overhead) + `FullGame` `Terrain3DCollision` on `LAYER_TERRAIN` + an 8-segment outer distant mountain silhouette ring (`~3.0 km` radius).
   - Implements all **9 ecological sectors/biomes** matching `PLAN.md` §22:
     `mountain_cliff` (`NW`, `+115..+182 m`), `dense_forest` (`N`), `wetland_lake` (`NE` Mirror Lake basin down to `+6.2 m`), `grassland` (`W`), `mixed_woodland` (`Center` Ranger Camp hub), `river_valley` (`E` meandering river + `+13.64 m` shallow gravel ford), `marsh_reedbeds` (`SW`), `rolling_hills` (`SE` Scenic Overlook `+64 m`), and `remote_cliff` (`SE` Eagle Aerie `+138 m`).
   - Packs and registers **5 seamless CC0 Poly Haven PBR ground splat pairs** (`Albedo+Height` & `Normal+Roughness` `512×512` `RGBA8` with hardware mipmaps): `0: MeadowGrass`, `1: ForestLitter`, `2: AlpineRock`, `3: WetlandMud`, `4: GravelTrail`.
2. **Live `Terrain3D` Splat -> 7-Substrate Footsteps & Acoustics (`player/player_surface_noise.gd`):**
   - Queries `Terrain3D.data.get_texture_id(hit_point)` directly beneath the player (without violating `player/` <-> `world/` domain isolation) so footsteps, Foley slices, movement speed multipliers, and wildlife-consumable `Signals.noise_emitted` automatically transition across `grass`, `leaves`, `rock`, `mud`, `gravel` trails, `wood` boardwalks/cabins, and `water_shallow` river fords.
3. **Biome-Driven Vegetation Scattering & 3-Tier Impostor LODs (`world/vegetation/reserve_vegetation_distributor.gd`):**
   - Registers 5 `Terrain3DMeshAsset` slots (`ConiferPine`, `BroadleafOak`, `WoodlandShrub`, `WetlandReeds`, `GraniteBoulder`) backed by `Terrain3DInstancer` hardware `MultiMesh` culling, each carrying `LOD0`, `LOD1`, and a `LOD2` **crossed-card distant impostor mesh** (`lod2_range` up to `1,150 m`).
   - Enforces strict hydrological, slope (`>34°` granite cliffs = boulders only, zero floating trees), trail-corridor, and POI-pad exclusions.
4. **Custom Water Shader & Shallow Wading System (`world/water/reserve_water.gdshader`, `world/water/reserve_water_system.gd`):**
   - Custom Godot 4 `spatial` shader featuring dual-scrolling directional wave normals (`flow_direction` southward along the East River ribbon), Beer-Lambert depth absorption (`DEPTH_TEXTURE`), screen-space refraction (`SCREEN_TEXTURE`), Schlick Fresnel sky reflection, and animated shoreline foam.
   - Places `3` `LAYER_WATER` wading `Area3D` sensors (**East River Gravel Ford**, **Mirror Lake West Shore**, **Southwest Marsh**).
5. **9 Hand-Authored POIs & `16 × 16` Cell `RegionStreamingManager` (`data/world/poi_catalog.gd`, `world/pois/poi_builder.gd`, `world/streaming/region_streaming_manager.gd`):**
   - Partitions the `4096 m × 4096 m` reserve into `256` cells (`256 m × 256 m` each) with **hysteresis** (`load_radius_cells = 2`, `unload_radius_cells = 3`) and per-frame operation budgets (`max_cell_ops_per_frame = 3`), eliminating boundary thrashing and frame-time spikes while emitting `Signals.region_entered` and `Signals.poi_discovered`.
6. **Quiet-Chrome Fogged GPS Reserve Map (`ui/map/gps_map_panel.gd`, `[M]` `toggle_map`):**
   - `unslop`-crafted topographic map panel with a `64 × 64` **fog-of-war grid** (`220 m` reveal radius around player movement — unvisited corners remain fogged), monochrome `1.75px` SVG pins for **discovered POIs only**, a live rotating `#D69A43` amber player heading cursor, and `JetBrains Mono` tabular coordinates + exploration readout.

---

## 3. Stage 2 Acceptance Checklist (`PLAN.md` §13 & §23)

- [x] **Multi-kilometer terrain (`4.096 km × 4.096 km` = `16.78 km²`, 16 `Terrain3D` regions) navigable end-to-end without seams or fall-through:** Verified by live `PlayerController` grounding & cross-reserve traversal in `test_stage2_world_terrain.gd`.
- [x] **All distinct reserve biomes visually differentiated via elevation, 5-layer PBR splats, and flora rules (`9` ecological sectors):** Verified across `mountain_cliff`, `dense_forest`, `wetland_lake`, `grassland`, `mixed_woodland`, `river_valley`, `marsh_reedbeds`, `rolling_hills`, and `remote_cliff`.
- [x] **Surface types mapped to footstep audio & acoustic noise profiles:** Verified live on `Terrain3D` (`leaves`, `rock`, `gravel`, `grass`, `mud`), `wood` boardwalks/cabins, and `water_shallow` at the East River Gravel Ford.
- [x] **Vegetation LOD + distant impostor tiers active & free of water/cliff/trail placement errors:** Verified (`5` `Terrain3DMeshAsset`s with `last_lod = 2` crossed impostors, `>400` instances, `0` trees in Mirror Lake or POI pads).
- [x] **Custom water shader active on Mirror Lake, meandering East River & SW Marsh + shallow wading zones:** Verified (`reserve_water.gdshader` + `3` `LAYER_WATER` wading zones).
- [x] **Hand-authored POIs grounded & streamed via cell-based `RegionStreamingManager` with hysteresis:** Verified (`25` active cells in `5×5` window, `0` unload thrashing across cell boundaries, `poi_discovered` & `region_entered` signals verified).
- [x] **Fogged GPS Map (`[M]`) reveals explored sectors & discovered POIs while keeping unvisited areas fogged:** Verified (`GpsMapPanel` + `Inter` / `JetBrains Mono` OFL fonts + normalized monochrome SVG markers).
- [x] **Static conventions, headless boot & full automated test suite 100% green (`0` warnings / `0` errors / `0` leaks):** Verified (`34` `.gd` files, `193 / 193` assertions passed, empty `stderr`).

---

## 4. Pre-Stage 3 (`Atmosphere, Lighting, Day/Night & Weather`) 4B Pending Asset Check

Per `AGENTS.md` §6 and `ASSET_AUDIT_REPORT.md` §7, we checked the **4B Pending Asset Schedule** ahead of **Stage 3 (`Atmosphere, Lighting, Day/Night & Weather`)**:
- **Stage 3 Blocking Uploads Required Now:** **NONE.** All sky HDRIs (`Poly Haven` dawn/day/overcast/sunset/clear-night 4K `.hdr`s) and environmental weather/ambience audio (`48 kHz` forest dawn/day/night loops, wind through trees, storm wind, open-area rain loop, distant thunder, lake shore, river rapids) are **already audited and ready** from Batch 1 & Batch 2!
- **Upcoming Future-Stage 4B Reminders (Not Needed Until Stage 4 / Stage 6):**
  - *Before Stage 4 (`Photography Core`)*: **4B.5 Mechanical Camera Shutter, Autofocus Beep & Dial Click SFX** (optional upload; procedural/Foley fallback available if skipped).
  - *Before Stage 6 (`Wildlife AI & Flagship Species`)*: **4B.1 Photoreal Rigged Hero Fauna** (Red Deer, Grey Wolf, Red Fox, Brown Bear, Raptor, Songbird, Waterfowl) & **4B.4 Fauna Vocalizations** (Quaternius low-poly placeholders remain excluded from final build unless explicitly approved as dev blockouts).

---

## 5. Human Gate — Awaiting Review & Explicit Stage 3 Authorization

Stage 2 implementation and verification are complete (`docs/STAGE_2_REPORT.review.html` generated via `human-gate`). Per `PLAN.md` §16 & §23, execution is **stopped at the Stage 2 boundary** awaiting your review and explicit authorization before beginning **Stage 3 — Atmosphere, Lighting, Day/Night & Weather**.
