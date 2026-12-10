# WILD FRAME — Stage 8 Completion Report (`0.9.0-stage8`)

**Stage:** Stage 8 — Content Expansion (plus the front-end and drivable jeep we agreed to fold in)
**Branch:** `arena/77fe31a4-wild-frame-02` (from `origin/main` @ `e257dba`)
**Engine:** Godot `4.7.2-stable` (`Forward+`, verified headless on Linux `x86_64`)
**Verification Gate:** `107` `.gd` files with `0` lint violations · `1281 / 1281` headless assertions passed across `9` suites · clean smoke boot through the real front-end · `0` leaked objects at exit
**Main scene:** `res://core/bootstrap/frontend_main.tscn` (`FrontendMain`) → `res://core/bootstrap/stage8_content_main.tscn` (`Stage8ContentMain extends Stage7VisualMain`)

---

## 1. What Stage 8 adds

### 1.1 Front-end and game flow
- **`FrontendMain`** runs splash → title → main menu. The splash can be skipped after 0.6 s.
- **Main menu** offers *Continue*, *New expedition*, *Field journals*, *Settings*, *Credits* and *Quit*. Continue picks the newest save, which is any of the autosave, the quicksave or the three named journals.
- **Field journals panel:** each journal shows its place, day, time of day, rank and "05 Dec 2026 · 08:41" style timestamp. These details come from `SaveManager.peek_payload` (reading a save no longer fires `load_completed`). Deleting a journal asks for confirmation first.
- **`SceneDirector`** autoload:
  - Carries the launch request (new, continue or load-slot) into the game scene.
  - Loads that scene in the background behind a loading screen of photographic plates and field tips.
  - Holds the loading screen until `Signals.game_world_ready` fires (after two rendered frames).
  - Plays the fast-travel **intermission card**.
- **Settings:** `GameSettings` autoload covers volumes, look sensitivity, FOV, head bob, reduced motion, window mode, V-Sync and quality. Settings are stored in `user://settings.cfg` and applied live. Quality (`ReserveWorld.apply_quality_flags`) sets SSAO, SSIL, glow, sun shadows and shadow distance (140–420 m), and MSAA (off/2×/4×).
- **`PauseMenu`** on Esc:
  - Pauses the tree and shows the place, day and time.
  - Offers Resume, Write journal (to one of three slots), Settings, Return to menu and Quit.
  - Autosaves before Return to menu or Quit.
  - When the map, guide or gallery is open, Esc closes that panel first.
- **Autosave** runs every 300 s of play.
- **Art:** the front-end photographic plates in `ui/frontend/art/` are the options you picked. The paper, film-grain and aperture-iris shaders are in `ui/frontend/shaders/`.
- **UI sound:** four new cues (tick, shutter, focus, strap) bring the UI to 10 cues, all routed through `Signals.ui_feedback_requested`.

### 1.2 Drivable Safari Cruiser
- **Getting in and out:** press E at the driver door to sit in the driver's seat (the eye height is lowered to the seat). Press E again to step out; this only works at ≤1.5 m/s.
- **Handling:** W/S for throttle and brake/reverse, A/D to steer, Space for the handbrake. Top speed is 15 m/s forward and 4.5 m/s in reverse.
- **World rules** block the jeep at the reserve fence, in water deeper than the wading limit, on grades over the limit and at static obstacles. **A HUD toast now explains each block once.**
- **Engine noise** goes to wildlife perception once per second, louder at speed. A km/h and D/R readout appears on the HUD.
- **Fast travel** now uses the route board on the other side of the jeep, with the intermission card. The spotting-deck hide is unchanged.
- **Saves:** a free-parked jeep's position and heading are saved. If you saved while driving, you are put back at the wheel on load.

### 1.3 Content
| Area | Before | Now |
| :--- | :--- | :--- |
| Photo assignments | 13 | **25**: dusk/night windows, focal-length minimums, behaviour-specific shots and cross-species chronicle goals |
| Gear | 12 items, 5 ranks | **17 items, 6 ranks**: songbird whistle, scent cover (×0.55 scent range), ghillie suit (×0.8 sight range), thermal monocular (290 m binocular ID), ranger radio network (rare-sighting tips) |
| Rare individuals | none | **6** (`RareEncounterCatalog`): Monarch Stag, Twilight Lynx, River Ford otters, Crag Owl, Mist Moose, Lakeshore Kingfishers |
| Secret sites | none | **7** (`SecretCatalog`): Glade Spring, Ancient Sett, Thousand-Year Oak, Heron Rookery, Old Ranger's Cache, Feather Ledge, Moss Boulder Field |
| Terrain layers | 5 | **6** (forest moss) |
| Procedural behaviours | — | frog hop cycle, woodpecker drumming / pecking head pitch |

**How rare individuals and secrets work:**
- **`ContentDirector`** checks the rare-encounter windows every 18 s, against the GameClock phase and weather. When one opens, it spawns the individual at its anchor point, scaled up via `Creature.set_visual_scale`.
- **Photo bonus:** a photo within 240 m with a score of at least 40 pays the bonus once and despawns the animal.
- **Secrets** give a journal hint at 85 m. At 16 m they are discovered, pay out and get dressed with props and moss (`SecretSiteDressing`, moss shader).
- **Fieldcraft modifiers** travel over `Signals.field_modifiers_changed` to `WildlifeSpawnManager`, which updates `WildlifePerception`. They are re-emitted after a load and cleared on a new expedition.

### 1.4 Fixes found while finishing the stage
- **Sky panoramas never shipped.** The 8 HDRIs lived in `.gdignore` acquisition folders, which exports don't pack, so release builds fell back to the procedural sky.
  - They are now 2048×1024 EXRs in `world/atmosphere/hdri/`, imported as RGBE9995 (~8 MB each).
  - I chose RGBE over BC6H on purpose: headless BC6H compression took ~3 min per sky, which would have added ~25 min to every CI and release import.
  - The 14 ambience loops were moved for the same reason (`audio/ambience/`).
- **Free-parked jeep didn't restore.** Loading re-parked it at its last route stop. The saved position and heading now take priority.
- **Object leaked at exit.** Threaded loading with sub-threads leaked one load token at exit, so loading now runs on a single background thread.
- **Release packaging:** both release archives now include `CREDITS.md`. The in-game credits also name Xeno-canto, matching `CREDITS.md`.

---

## 2. Headless Verification Evidence (`./scripts/run_tests.sh`)

```text
[1/4] Checking GDScript conventions...
[OK] GDScript conventions verified (107 project .gd file(s), 0 violations).
[3/4] Running headless main scene smoke test...
[FrontendMain] splash/title/menu built; launching game through SceneDirector.
[Stage8ContentMain] 4x4 km reserve + 18 species + rare encounters/secrets + drivable cruiser + front-end flow booted cleanly under Godot 4.7.2-stable (custom_build).
[4/4] Running headless unit & addon verification suite...
  [Perf] WildlifeSpawnManager (96 active agents): 0.765 ms / physics frame (median)
  [Perf] CameraSystem capture + post-FX + evaluator + disk save: 347.60 ms / frame
-- Running res://tests/test_stage8_content.gd

[PASSED] All 1281 assertion(s) across 9 suite(s) succeeded.
```

The smoke boot now goes through the real flow: front-end → `SceneDirector.start_game(&"new")` → threaded load → game scene.

**New `test_stage8_content.gd` checks (248 assertions):**
- **Catalog integrity:** catalog sizes; phases and weathers that match GameClock and the weather director; every rare individual anchored to a landmark; parking at any stop stays clear of every secret site.
- **Pure helpers:** `conditions_met`, `eligible_ids`, `nearest_undiscovered` and `compute_field_modifiers`.
- **Cruiser kinematics:** acceleration, top speed, reverse cap, handbrake, steering sign and the yaw/forward convention.
- **Cruiser world rules** against injected terrain: flat ground and shallow water are drivable; the fence, deep water and an over-limit uphill grade block; the same slope downhill is fine.
- **Creature rigs:** frog hop and woodpecker pitch curves.
- **Settings and saves:** look sensitivity, FOV and effects volume apply live; save cards show place, clock, phase, day and rank; timestamp formatting; `peek_payload` never fires `load_completed`.
- **Front-end screens:** splash, title (reticle placement), main menu (six entries), settings sheet, loading progress (monotonic, reaches 100%) and the intermission card all build and behave headless.
- **Full `Stage8ContentMain` boot:**
  - A new-expedition launch resets the day.
  - The pause menu pauses and resumes. **A real Esc routed through the viewport opens it and a second Esc resumes**, which proves the pause layer consumes Esc before the player does.
  - Driving: drive, refuse to exit at speed, exit when stopped, and block reasons toast once.
  - Fast travel works.
  - **Buying the ghillie suit, scent cover and thermal monocular changes live wildlife perception and binocular range, and a new expedition clears it.**
  - A secret pays exactly once.
  - The free-parked position and heading survive save → re-park → load.

**Updated older tests:**
- Stage 2: the texture count follows `ReserveLayout.TEXTURE_LAYER_COUNT` (6).
- Stage 5: the UI cue count follows `UI_WAV_PATHS`.
- Stage 6: each sky must be an imported resource that exports pack, and must load as a 2K texture.
- Stage 7: asserts the new main scene.

Totals drift by a few assertions between runs because some older suites assert inside loops over live creatures. I confirmed this by running the Stage 8 suite on its own with per-check counters: every Stage 8 check executes.

---

## 3. Balance (numbers check, not a playtest)

| | Credits | Reputation |
| :--- | ---: | ---: |
| All 17 gear items | 3,930 to buy | gates up to 300 |
| 25 assignments | 8,780 | 1,885 |
| 6 rare individuals | 1,760 | 420 |
| 7 secrets | 1,080 | 210 |
| **Total one-off rewards** | **11,620** | **2,515** |

Everything is affordable, but only about a third of the credits ever go to gear, and both reputation gates come early: the top rank needs 800 reputation and the most demanding gear 300, out of 2,515 available. Credits will pile up late in the game. Possible Stage 9 levers are higher late-gear prices or a credit sink. Your feel from a real session should decide that.

---

## 4. Known Limitations (honest)

1. **No GPU review.** The sandbox has no GPU or display. Menu layout, the shaders, driving feel, the moss blend and the 2K skies were all verified headless only (they build, load and behave), and none of them has been seen on screen. Please give them a look in the editor.
2. **Arcade jeep.** It uses kinematic handling that follows the terrain, with no suspension or physics body. Obstacles stop it rather than bouncing it.
3. **No new species.** Stage 8 deepened the 18 species instead: rare individuals, two new procedural behaviours, and new assignments.
4. **Sky resolution.** At 2K (from 4K) the panoramas can look slightly soft at telephoto focal lengths pointed at the sky.
5. **Megascans licence caveat** (unchanged since Stage 7): confirm it at release sign-off.

---

## 5. Pre-Stage 9 Asset Reminder

Stage 9 per `ASSET_AUDIT_REPORT.md` §7:
- **4A.1 attribution audit (required):** every retained asset's exact source URL, author, licence and verbatim credit line in `MANIFEST.csv` / `CREDITS.md`, including the per-recording Freesound/Xeno-canto authors still marked "scheduled for Stage 9".
- **Music (still missing; the `Music` bus is silent):** a menu/cabin theme, a dawn cue and a rare-encounter stinger (`Stereo 48 kHz .ogg`, CC0 or CC-BY).
- **Wildlife cue gaps:** roe deer contact call, hare forage, boar wallow.
- **Optional:** a CC0 birch tree GLB and final colour-grading LUTs.

---

## 6. Stage Gate: Awaiting Your Review & Authorization

Stage 8 (`0.9.0-stage8`) is complete and verified (`1281 / 1281` headless assertions). It has been committed and pushed to `arena/77fe31a4-wild-frame-02`, with a PR opened. Under the stage-boundary human-gate workflow, work **stops here** until you review it and explicitly authorize Stage 9.
