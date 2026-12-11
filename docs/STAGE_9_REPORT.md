# WILD FRAME — Stage 9 Completion Report (`0.10.0-stage9`)

**Stage:** Stage 9 — Audio & licence audit, trees, your custom UI, and a bug pass
**Branch:** `arena/77fe31a4-wild-frame-02` (from `main` @ `2809ee8`, your asset upload `0da2fd9`)
**Engine:** Godot `4.7.2-stable` (`Forward+`, verified headless on Linux `x86_64`)
**Verification Gate:** `112` `.gd` files with `0` lint violations · `1371 / 1371` headless assertions passed across `9` suites · clean smoke boot through the real front-end · `0` leaked objects at exit (`--verbose`)
**Main scene:** `res://core/bootstrap/frontend_main.tscn` → `res://core/bootstrap/stage8_content_main.tscn`

---

## 1. Part A — Audio

### 1.1 Credits and licence audit (4A.1)
`CREDITS.md` §4 now puts every sound in exactly one of three groups. `MANIFEST.csv` has 37 audio rows.

| Group | What | Credit |
| :--- | :--- | :--- |
| §4.1 CC BY 4.0 | storm wind (juskiddink 136287), autumn-tree wind loop (NickTayloe 850515), dry-leaf footsteps (InspectorJ 329601), long-grass footsteps (TheWorldOfSound 581437), **boar wallow (dobroide 104652)** | Verbatim credit lines, must ship with the game |
| §4.2 CC0 1.0 | the rest of the ambience, footsteps and foley; roe deer call (Sacha.Julien 724578); hare forage (BeeProductive 430027 + alegemaate 364712); boar mud layers (Alex_hears_things 376809, Adielees9 369579) | Courtesy credit |
| §4.3 Your own work | all music, the cabin fireplace, camera and photographer foley, all 10 UI cues, and the 51 Stage 6/7 wildlife clips | "Composed, recorded or designed for WILD FRAME by the game's author" |

- **No Xeno-canto recordings are used anywhere** in the shipped game, so there are no Xeno-canto names or licences to send. `CREDITS.md` has no Xeno-canto entries, and the old in-game credits page that mentioned it was removed with that menu section.
- **One CC BY file is beyond your four.** The boar wallow I built for the missing-sound gap uses dobroide's CC BY 4.0 recording. That makes five CC BY credits, not four (see §6).

### 1.2 New and replaced audio
- **Three missing wildlife clips** from `Remaining missing wildlfie sounds/`: `roe_deer_contact_call`, `wild_boar_wallow` and `european_hare_forage`. Each is wired to its species.
- **Music** (`audio/music/`): `MusicController` plays "Cabin Field Retreat" on the menu, "Dawn Woodland" at in-game dawn, and "Rare Sighting" as a stinger when a rare individual appears. The stinger ducks the dawn cue. Music fades out when loading starts and releases its streams on shutdown.
- **Duplicates you sent with different audio:** I kept your new cabin fireplace (it is now a fifth ambience stem, the hearth, which fades in as you approach the Central Ranger Camp) and removed the files that lost (`git rm`). Your four new UI cues are levelled against the existing set: species unlock −6 dB, album entry −8 dB, photo saved −13 dB (throttled to one per 900 ms for bursts), rare discovery −5 dB.

---

## 2. Part B — Trees
- **Five GLBs** (silver birch, Scots pine, Norway spruce, European beech, English oak) are distributor slots 9–13 (14 slots in total). LOD ranges are 55 / 130 / 300 / 1250 m. Measured heights are 18.4–27.0 m.
- **Fix: tree LODs.** Godot 4.7 ignores the glTF `MSFT_lod` extension, so every LOD was drawing at once. `scripts/stage9_flatten_tree_lods.py` splits them into separate LOD meshes. LOD0 is about 15–24k triangles and the impostor is 4.
- **Fix: Terrain3D mesh-slot order.** `set_mesh_asset` appends when an id is past the end, so slots are now registered in ascending order. Before this, the new tree meshes could land in the wrong slots.

---

## 3. Part C — Your custom UI, built in the game

All five screens follow your designs in `Stage 9 assets uploads/custom designed UI screens/`. They are real Godot `Control` scenes driven by live data, not images of the mock-ups. The five photographic plates are your art with the text removed, so the game draws all text itself.

| Screen | What it does |
| :--- | :--- |
| **Splash** | Stag plate behind the aperture iris; the logo and WILD FRAME resolve as the iris opens. Skippable. |
| **Title** | Moose plate with a slow push-in and a reticle that tracks the moose. "NORTHERN BOREAL RESERVE · 16.8 KM² · 18 SPECIES" is computed from the layout and catalogue; your mock-up's 42 km² / 28 species are not used. "Every frame is earned." "PRESS ANY KEY TO BEGIN". |
| **Main menu** | Fox plate with parallax and dust in the light shafts. Logo, WILD FRAME and "Field journal of a reserve photographer" at top left. Status line at top right: last location · clock · light · weather. Your newest frame is pinned as a Polaroid with its exposure handwritten on the margin. Footer: **W S** Select · **ENTER** Open · **ESC** Back. |
| **Loading** | Fern paper, tilted print, "ENTERING THE WILDERNESS", species · Latin name · EXIF, FIELD TIP, a KODAK 400 strip whose 12 frames develop as the world loads (your newest gallery frames first), and "DEVELOPING THE RESERVE · 42%". |
| **Intermission** | Heath track at sunset, corner brackets, logo, leaf divider, "THE WILDERNESS AWAITS / Every encounter tells a story." The footer reads **"EN ROUTE TO \<destination\> • PRESS ANY KEY TO CONTINUE"** instead of your mock-up's "TRANSITIONING TO NEXT RESERVE", because the game has one reserve and this card covers jeep trips inside it. A small route trace with km and field clock rolls under the title. |

### 3.1 Main menu sections
You asked for the custom screen's sections, no Field notes & credits, and a Controls guide, which gives nine entries:

| # | Entry | Live subtitle / page |
| :--- | :--- | :--- |
| 01 | Continue | "Central Ranger Camp · 3h ago" from the newest save; disabled with no saves |
| 02 | Explore reserve | Begin a new expedition (confirmation if you have saves) + every field journal (open/delete) |
| 03 | Photography | Rank, credits, frames judged, how scoring works, all 25 assignments with ✓ for completed |
| 04 | Field guide | "n / 18 species logged"; every species with best stars and photo count |
| 05 | Photo album | Your newest 12 prints from the gallery |
| 06 | Equipment | All 17 items by category: equipped / owned / price and rank gate |
| 07 | Controls | Opens the field card |
| 08 | Settings | Opens the full-screen journal page |
| 09 | Exit | Leave the reserve |

### 3.2 Your option picks, implemented
- **Logo (A large, C small):** the line-art shield is on the splash, title, menu, loading, intermission and pause screens, and the empty Polaroid. The compact mark is the window icon (`icon.svg`) and is used automatically below 72 px.
- **Controls guide (A, field card):** 42 bindings in five tabs (On foot, Camera with the exposure dials, Field kit, Driving, System). They were taken from the real input map in `project.godot`, the camera dial handler and the jeep code. Switch tabs with ← / → or Q / E. It is on the main menu and the pause menu.
- **Settings (B, full-screen journal page):** 27 options in five tabs (up from 11; v0.10.1 adds a 28th, Graphics › Renderer). Each row shows a hint, and there is Restore defaults. Changes apply live and are saved to `user://settings.cfg`.
  - **Audio:** master, music, ambience, wildlife, effects, mute in background.
  - **Display:** window mode, resolution scale, V-Sync, frame limit, brightness.
  - **Graphics:** quality, anti-aliasing (Off / FXAA / TAA), ambient occlusion, bloom, volumetric fog, colour grading.
  - **Camera & controls:** look sensitivity, viewfinder sensitivity, invert Y, field of view, head bob, stamina.
  - **Accessibility:** reduced motion, handheld sway, shutter flash, film grain.
- **Facts (A, live values):** every number on every screen comes from your saves, the gallery or the catalogues.

### 3.3 Pause menu
It is restyled to match: logo, numbered journal entries, gold selection bar. The entries are Resume, Write journal, **Controls**, Settings, Main menu, and Exit. Esc closes the innermost panel first.

---

## 4. Part E — Bug pass (all fixed, each with a test where it can be tested headless)

| # | Bug | Fix |
| :--- | :--- | :--- |
| 1 | **Brightness changed photo scores.** The capture viewport shares the world environment, and the exposure score reads pixel luminance, so a brighter screen meant brighter photos and better exposure points. | The capture camera's `exposure_multiplier` cancels Brightness exactly. Photos score the same as before the setting existed. |
| 2 | **"Mute in background" never muted.** On focus-out the master bus was set to the normal volume. | It now goes silent and is restored on focus-in. |
| 3 | **A settings-file write every frame of a slider drag.** | Writes are debounced (0.5 s). They are flushed when Settings closes and on exit. |
| 4 | **Equipment page could show starter gear as not owned** in a save without `unlocked_items`. | The starter kit always counts as owned, matching `ProgressionManager.apply_save_dict`. |
| 5 | **Loading film strip used your oldest photos.** | It now uses the newest, since the gallery index is read newest first. |
| 6 | **`,,` parse error in `ambient_soundscape_controller.gd`.** It hung the smoke boot silently. | Fixed. |
| 7 | **Tree LODs all drawn at once, and Terrain3D slot overwrite.** | See §2. |
| 8 | **Music kept streaming after leaving the reserve.** | Released on shutdown and faded on loading. |
| 9 | **Page copy that wasn't true:** gear "bought at an outfitter" (it's J → Gear), species "logged by photo or binoculars" (tracks also log them), "active hours" in the launch guide (the page shows photo counts). | All corrected. The launch guide and release notes match the code. |

**Checked and found correct:** Esc routing with nested overlays; the one mouse-look path (invert Y and viewfinder sensitivity apply to on-foot, camera and binoculars); render toggles not being overridden by the weather director each frame; the intermission's route keys matching `build_route_info`; and the Explore copy (06:30 start at the Central Ranger Camp, starter kit) matching `reset_for_new_expedition` and `STARTER_UNLOCKED_IDS`.

**Removed:** the four superseded Stage 8 plates (`menu_fox`, `splash_stag`, `title_heron`, `intermission_dusk_track`), the plaque logo, and the old in-game credits page (credits ship as `CREDITS.md` in both release archives).

---

## 5. Headless Verification Evidence (`./scripts/run_tests.sh`)

```text
[1/4] Checking GDScript conventions...
[OK] GDScript conventions verified (112 project .gd file(s), 0 violations).
[2/4] Using Godot binary: 4.7.2.stable.custom_build
[3/4] Running headless main scene smoke test...
[FrontendMain] splash/title/menu built; launching game through SceneDirector.
[Stage8ContentMain] 4x4 km reserve + 18 species + rare encounters/secrets + drivable cruiser + front-end flow booted cleanly under Godot 4.7.2-stable (custom_build).
[4/4] Running headless unit & addon verification suite...
  [Perf] WildlifeSpawnManager (96 active agents): 0.675 ms / physics frame (median)
  [Perf] CameraSystem capture + post-FX + evaluator + disk save: 285.48 ms / frame
-- Running res://tests/test_stage8_content.gd
[PASSED] All 1371 assertion(s) across 9 suite(s) succeeded.
```

**New Stage 9 checks (in `test_stage8_content.gd`, 289 assertions in that suite):**
- The menu has 9 entries with no notes/credits, Continue first and Exit last.
- The Polaroid caption shows the species and stars.
- Every section page builds and exposes a focus target. The Controls card has ≥ 40 bindings and switches tabs.
- Settings and Controls open as overlays and close.
- `time_ago` buckets, the EXIF line, field-guide, gear and assignment counts, and the starter kit always owned.
- Settings has one tab per category, none of them empty.
- Brightness compensation, mute in background, and the save debounce.
- The loading strip fills 12 frames. The intermission names the real destination and never claims a reserve change.

**Older tests updated:** Stage 6 audio counts (54 clips, 14 loops), Stage 7/2 tree slots and LODs, and the Stage 8 title test (moose, not heron).

---

## 6. Known Limitations (honest)
1. **No GPU review.** The sandbox has no GPU or display. Every new screen was checked to build, lay out and behave headless, and the art was previewed as images, but none of it has been seen running on screen. Please look at the five screens, the Settings page, the Controls card and the trees in a real window.
2. **Render toggles change photo pixels.** Bloom, ambient occlusion, volumetric fog and colour grading are visual settings and also affect what the camera captures. This was already true of the quality preset. Only Brightness is compensated, because it is a pure exposure multiplier.
3. ~~**K is bound twice by design:** white balance with the viewfinder raised, wildlife call with it lowered.~~ *Superseded by the playtest sprint (X1): white balance moved to **N**, so K is only the wildlife call.*
4. **Megascans licence caveat** (unchanged since Stage 7).

---

## 7. Stage Gate: Awaiting Your Review & Authorization
Stage 9 (`0.10.0-stage9`) is complete and verified (`1371 / 1371`). It is committed and pushed to `arena/77fe31a4-wild-frame-02` with a PR open. Work **stops here** until you review it and choose the next direction.
