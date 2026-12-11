# Playtest Sprint — Audit Report (pre-fix)

Base: `main` @ `7208ad9` (v0.10.1). This report was written **before any edits**. Every
item below was traced in the source; GLB numbers come from parsing the shipped `.glb`
files (bounds in metres, model-local).

Legend — **RC** = root cause · **Files** = where the fix lands.

---

## A. Interactions, props & structures

### 1. `E` interaction "never fires"
**RC (three compounding faults):**
1. *Dead dispatch.* `PlayerInteractor.try_interact` emits `Signals.interaction_performed`,
   but the only global handler (`stage7/8 _on_interaction_performed`) handles just the
   cruiser kinds. The most common prompt, the field-station post (`inspect_poi`), lands in
   `InteractableProp.on_player_interact`, which only increments a counter: **no toast, no
   journal entry, no sound.** From the player's side, E does nothing.
2. *Ray ignores walls.* The ray masks only `LAYER_INTERACTABLE (16)`, so it targets props
   through walls and decks, and the prompt flickers on hidden props.
3. *No interactable exists for most things the player expects to use:* tower stairs,
   benches, doors, the backpack, the blind and the telescope view (see #2–#9).

**Files:** `player/player_interactor.gd`, new `world/interaction/` (router plus handlers),
`world/pois/poi_builder.gd`, `core/bootstrap/stage8_content_main.gd`.

### 2. The watch tower can't be climbed
**RC:**
- `PoiBuilder` gives the tower one `TowerBasePad` box (5.6×0.4×5.6). There are no stair,
  landing or deck colliders, so the player can't walk onto the steps.
- GLB layout:
  - lower flight: x 1.9–2.6, z −1.87–2.12, y 0→3.56
  - landing: y 3.43–3.61
  - upper flight: y 3.61→7.22
  - deck: y 7.18–7.22
  - rail top: 8.22
- The spotting telescopes sit on the **ground** next to the tower (`POI_DRESSING`, y = 0),
  not on the deck.

**Files:** `world/pois/poi_builder.gd` → new `world/pois/structure_colliders.gd`,
`world/pois/poi_dressing_builder.gd`.

### 3. Benches: no sit or stand
**RC:**
- `camp_picnic_table_bench` gets a single solid 2.06×0.78×1.68 box: the seats are not
  separate, and there is no seat interactable or seated state.
- `PlayerController.set_seated()` exists but only the jeep uses it, and it has no camera
  placement or exit logic.

**Files:** `poi_dressing_builder.gd`, new `world/props/seat_prop.gd`,
`player/player_controller.gd`.

### 4. Backpack pickup is broken
**RC:**
- `photographer_backpack.glb` is a plain mesh at (2.2, 0.56, 4.1) with no interactable
  and no pickup logic.
- That spot is on top of the porch steps (stairs x 0.93–2.29, z 3.52–4.6) and inside the
  porch collider.

**Fix:** move it into the cabin onto the interior table/gear rack as a `PickupProp`.

**Files:** `poi_builder.gd`, new `world/props/pickup_prop.gd`.

### 5. Player flashlight / torch
**RC:** none exists. There is no `SpotLight3D`, no input action and no HUD hint.

**Files:** new `player/player_flashlight.gd`, `project.godot` (action `toggle_flashlight` =
**F** is already autofocus, so **R**), `ui/hud/player_hud.gd`.

### 6. Spotting telescope: no eyepiece view
**RC:**
- `SpottingScopeProp.on_player_interact` fires a scan signal and a toast. There is no
  view mode: no zoom, no optics mask, no clamped pan/tilt and no exit.

**Files:** `world/props/spotting_scope_prop.gd`, new `player/optics_view_controller.gd`,
new `ui/optics/scope_overlay.gd`.

### 7. Main house (Central Ranger Camp cabin)
**RC:**
- A **solid** `CabinBodyCollider` (7.4×4.4×6.2, z −3.1..3.1) fills the building.
  - It covers the porch and the doorway, so the interior is unreachable.
  - The GLB has a real doorway gap at x 1.0–2.2 in the front wall (z 0.61–1.44), plus
    window gaps.
- `CabinPorchDeck` (z 2.9..5.5, top 0.56) does not match the GLB porch (deck y 0.5–0.55,
  z 1.05–3.53; steps z 3.52–4.6), so the player floats in front of the porch.
- No door logic. The door mesh (x 0.87–2.34, y 0.44–2.61) is a static part of the GLB.
- No interior colliders and no interior light, while `Window_Glow` is emissive. The inside
  reads flat and dark, and sun leaks through any gap.
- `ranger_station_cabin` (North Pine) is authored in cm with an off-centre pivot. Only y
  is corrected, so x/z are off relative to its box collider.

**Files:** new `world/pois/structure_colliders.gd` (per-model wall, porch and door specs),
new `world/props/door_prop.gd`, `poi_builder.gd`.

### 8. SW reedbed boardwalk
**RC:**
- The visual is offset by `(-1.1, -0.35, -11.0)` although the GLB is already centred.
  The 3.2×0.3×22.8 deck collider stays at the origin, so **visual and collider are about
  11 m apart**:
  - the player walks on invisible planks in the reeds;
  - the player falls through the real planks.
- GLB:
  - deck y 1.32–1.39, x ±2.47, z −10.52..11.68;
  - entry stairs z −11.89..−10.47, treads y 0.57–1.31;
  - rails to y 2.5 at x ±2.6.
- The lakeshore blind's spur boardwalk (`ApproachBoardwalk`) has **no collider at all**.

**Files:** `poi_builder.gd` → `structure_colliders.gd`.

## B. Blind & audio

### 9. Pop-up blind
**RC:**
- `[P]` toggles a flag and shows the mesh **at the player's feet**: the player is spawned
  inside the tent.
- There are no placement checks (slope, water, overlap), no yaw toward the view direction,
  and no colliders.
- There is no enter/exit flow and no viewing-port camera alignment.
- Concealment is applied by distance only (< 3.2 m auto-packs).

**Files:** new `world/props/portable_blind.gd` (placement, colliders, enter/exit),
`world/props/tracking_clue_spawner.gd` (drop blind code), `progression/progression_manager.gd`.

### 10. The wrong blind asset is used
**RC:**
- Stage 7 uploaded two files:
  - `portable_popup_blind.glb` (34 meshes, 1.75×1.62×1.55, "three real openings") was
    imported;
  - `portable_popup_blind (1).glb` (12 meshes: CamoShell, InnerLiner, GroundFloor,
    SeamBinding, HubFittings, NoSeeUmMesh, **CamoFlaps**, TieStraps, Zipper, GuyCords,
    Stakes; 1.89×1.63×2.26 including guy lines) was dropped.
- The upload commit is `4bd333e`; the dropped file was recovered from it.
- **Fix:** ship the second asset as `world/landmarks/portable_popup_blind_b.glb` and use it.
  - Its shell is 1.70×1.62×1.48. The stakes and guy lines widen the footprint to 2.26 m.
  - Colliders: shell walls with a gap at the zipper door (+Z) and the mesh windows.

### 11. `K` whistle and calls are silent
**RC:**
- `ProgressionManager.trigger_equipped_wildlife_call` emits `wildlife_call_used` and a
  toast. **No audio file exists for any call** (roe fiep, predator squeaker, songbird
  whistle) and no controller plays one.
- The only sound is the soft UI dial click.
- **Key conflict:** while the viewfinder is raised, `CameraSystem._handle_dial_hotkeys`
  also binds raw **K** to white-balance cycling.

**Files:**
- new `audio/sfx/calls/*.wav`, synthesised in-repo (the user's own);
- new `audio/wildlife_call_audio_controller.gd` (3D, SFX bus);
- `photography/camera_system.gd`: WB moves to **N**.

## C. Photography & gear

### 12. The camera doesn't mount on the tripod
**RC:**
- `toggle_tripod` only shows a world marker and sets a stabilisation flag.
- There is no anchor:
  - the camera stays on the player's head;
  - moving more than 1.15 m silently packs it away;
  - there is no mount/dismount or locked pan/tilt.

**Files:** `player/player_equipment_rig.gd`, new `player/tripod_mount.gd`,
`player/player_controller.gd`.

### 13. Crosshair and focus reticle readability
**RC:**
- `PlayerHud._center_dot` is a 4 px `ColorRect` at 55% alpha with no outline.
- The AF brackets are a single-colour amber modulate.
- Both vanish on sky, foliage and at night.

**Files:** new `ui/hud/contrast_reticle.gd` (dark outline + bright core, `_draw`),
`player_hud.gd`, `camera_viewfinder_hud.gd`.

### 14. Live view, viewfinder and capture lighting mismatch; DOF, FOV and shutter
**RC:**
1. The capture pipeline **re-tonemaps an already tonemapped GPU frame**.
   `OpticalPostProcessor._apply_wb_and_exposure` multiplies by an *absolute* EV gain and
   applies a second filmic curve, so photos come out brighter or darker than what the
   viewfinder showed (exposure spikes).
2. The capture camera's `far` is 2600 m but the horizon ring sits at about 2950 m, so the
   horizon is missing in photos.
3. The image is read **before** the capture viewport renders the new transform. That is
   a one-frame-late framing and the shutter timing bug.
4. The viewfinder FOV is driven only while raised. On lower/raise the capture FOV and the
   live FOV can disagree.

**Files:** `photography/camera_system.gd`, `photography/pipeline/*`, new
`photography/pipeline/capture_post.gdshader`.

### 15. Captured photo quality
**RC:**
- `capture_width/height` = **320×180**, because the whole post chain runs per pixel in
  GDScript.
- There is no AA on the capture viewport (MSAA off).

**Fix:**
- render at 1920×1080 (preset scaled) with MSAA;
- do the post (WB/exposure trim, grain, vignette) on the GPU;
- keep scoring and analysis on a 320 px proxy;
- store the full-resolution JPG plus a thumbnail.

**Files:** `camera_system.gd`, `photo_gallery_store.gd`, `photo_gallery_panel.gd`.

### 16. First-person hands and arms
**RC:** none exist. Gear floats in front of the camera.

**Files:** new `player/viewmodel/fp_arms.gd`: procedural capsule-skinned arms, gloves and
sleeves, posed per tool (camera, binoculars, torch, whistle, steering wheel).

## D. Jeep

### 17. Driver view is obstructed
**RC — orientation mismatch:**
- The GLB faces **+Z**: hood at z 0.88, front wheels at z +1.62.
- The driver sits on **+X**: wheel at (0.48, 1.75, 0.37).
- `SafariCruiserVehicle` assumes −Z forward and never rotates `model_root`. As a result:
  - `SEAT_LOCAL_POS (-0.45, 0.62, -0.6)` puts the eye **inside the rear cargo bed**,
    facing the back of the cab;
  - the car visually drives backwards;
  - the wheel offsets, deck, rear step and door prop are all mirrored.
- `camera.near` = 0.05 is fine. The obstruction comes from the seat position and the
  backward-facing model.

**Files:** `world/props/safari_cruiser_vehicle.gd`.

### 18. Off-road driving and camera views
**RC:**
- Kinematic only:
  - instant terrain snap with no suspension smoothing (jitter);
  - no wheel spin, steering or suspension animation (only a looping `Drive_Forward` clip);
  - no engine audio.
- Collision is three forward rays against `ENV_STATIC`.
- Exit is checked for speed only: no free-space check, so you can exit into a wall or
  water.
- There is no camera-view toggle.

**Files:**
- `safari_cruiser_vehicle.gd`;
- new `world/props/vehicle_camera_rig.gd` (Cabin, Chase with SpringArm, Cinematic);
- new `audio/vehicle_audio_controller.gd`;
- `project.godot` (action `vehicle_camera` = **C** while driving).

## E. Environment & rendering

### 19. The perimeter backdrop clashes
**RC:**
- `ReserveWorld._setup_distant_horizon_ring` builds 8 flat **`PrismMesh` wedges**
  (2450 m wide, flat grey `StandardMaterial3D`) at 2950 m.
- They read as hard triangular cut-outs, with no texture, no tree line and no
  atmospheric blending.

**Fix:** a single continuous procedural ridge ring:
- noise silhouette with a tree-line band;
- a shader that blends to sky and fog colour by distance, lit by the sun direction.

**Files:** new `world/horizon/horizon_ridge_builder.gd` and `horizon_ridge.gdshader`.

### 20. White triangles at distance; abrupt pop-in
**RC:**
- The tree impostor (LOD3, from 300 m) is an **unlit** atlas card. Its transparent texels
  are sky-blue-grey (76, 105, 113).
- The foliage shader samples it with plain mip filtering and a hard `alpha_scissor`.
  - In the lower mips the blue-grey fringe bleeds into the visible pixels and alpha
    coverage collapses, which gives pale or white triangles and edges.
  - It is also shaded as lit geometry, so it can't match LOD2.
- Fade margin is 24 m with no dithering, so LODs swap abruptly.

**Files:** `world/vegetation/foliage_wind.gdshader` (coverage-preserving alpha, unlit
impostor path, distance dither), `reserve_vegetation_distributor.gd`.

### 21. `+`-shaped cross-quad billboards
**RC:**
- Legacy slots (Baltic pine, black alder, spindle shrub, goat willow, reeds, ferns, rocks,
  grass) use `_build_crossed_impostor_mesh` as LOD2: **two untextured, solid-tint crossed
  quads**. They start at 150–300 m and are plainly visible as green `+` shapes.
- The authored-LOD trees' LOD3 is also a crossed pair of quads.

**Fix:**
- a camera-facing cylindrical billboard in the vertex shader for every impostor
  (textured);
- legacy slots use the textured LOD0 mesh with Godot's auto mesh-LOD and shorter
  cull/fade ranges, with no flat cards.

### 22. Visual quality
**RC:**
- ACES with exposure capped at 1.06.
- Heavy SSAO (intensity 1.6, power 1.4) plus SSIL, so contact areas go murky.
- No AA below the High preset.
- Fog aerial perspective 0.65 washes out the mid-distance.
- Default anisotropic filtering.

**Files:** `world/reserve_world.gd`, new `world/atmosphere/render_profile.gd`
(AgX/Filmic, FXAA/TAA by preset, tuned AO), `project.godot` (anisotropic 8×).

### 23. Performance (iGPU)
**RC:**
- Interact raycast plus `force_raycast_update` every physics tick.
- Capture viewport set to `UPDATE_ALWAYS` whenever the camera is raised.
- 4-split PSSM up to 420 m.
- SSIL on Medium.
- Volumetric fog turns on during any mist.
- Mist billboard overdraw.
- Per-pixel GDScript capture.

**Fix:**
- throttled focus (15 Hz);
- capture viewport renders only on demand;
- shadow and AO budgets per preset;
- particles trimmed.

### 24. Night readability
**RC:**
- Moon energy 0.07–0.20.
- Night sky energy 0.28 with near-black horizon (0.08, 0.12, 0.20).
- Tonemap exposure drops to 0.86.
- No ambient floor.
- Result: a black screen.

**Files:** `day_night_weather_director.gd`: moon with cool rim, ambient floor, night
exposure lift.

### 25. Evening and golden hour
**RC:**
- The sun colour lerp clamps warm only below sin-alt 0.05.
- The golden LUT weight has a 0.2 floor from 17:00 and a hard switch at hour 20.6 (20:36), so colour
  pops.
- Ambient is tied to the sky only, which looks flat and orange.

**Files:** `day_night_weather_director.gd`.

### 26. Chunky wind and airflow strips
**RC:** `MistParticles` are 96 flat **3.6×2.2 m untextured alpha quads** drifting
sideways, which read as hard-edged strips.

**Fix:** soft radial-falloff shader with proximity fade (small wisps) plus fine motes, or
none when mist is low.

### 27. Time of day, weather, fog, sky and ambience snap
**RC:**
- `_sample_sky_palette` switches colours by **discrete `phase_id`** (night, dawn, dusk,
  day).
- HDRI panoramas swap instantly by key.
- `base_fog` is chosen from the *target* `weather_id`, not blended.
- The dawn mist boost steps at 05:00 and 08:12.
- `cycle_next_weather` and `transition_weather(...instant)` force-snap.
- Fast travel calls `evaluate_immediate(0.0)`, which snaps intensity.
- The ambient loops switch without a crossfade.

**Files:** `day_night_weather_director.gd` (continuous palettes, blended fog, eased
parameters), `audio/ambient_soundscape_controller.gd` (crossfade).

## F. Wildlife

### 28. Animal animation and movement
**RC:**
- **Playback rate:** clip speed uses fixed reference speeds (1.65, 3.9 and 9.2 m/s) for
  every species, from a frog to a moose, and clamps them. The result is foot sliding.
- **No hysteresis:** slot thresholds (0.45, 2.5, 5.6 m/s) have none, so walk and trot
  flicker and restart clips.
- **No terrain alignment:** pitch and roll are never set, so animals float or sink on
  slopes.
- **Hard reversal:** the water-edge reflection flips heading 180° in one frame.
- **No obstacle avoidance:** animals walk through cabins, rocks and the cruiser.

**Files:**
- `wildlife/visuals/creature_rig_builder.gd`;
- new `wildlife/visuals/locomotion_tuning.gd`: per-species clip stride speeds, hysteresis
  and sync-speed;
- `wildlife/creature.gd`: slope align, feeler-ray avoidance, smooth turn.

---

## Part 2 — extra bugs found

| # | Area | Bug | Files |
|---|---|---|---|
| X1 | Input | `K` is both "sound call" and viewfinder WB cycle. | `camera_system.gd` |
| X2 | Input | The interact ray passes through walls (mask 16 only), so the prompt shows for props behind walls. | `player_interactor.gd` |
| X3 | Input | E while the pause menu, journal or gallery is open still reaches `try_interact`, because `_physics_process` polls `Input` directly. | `player_controller.gd` |
| X4 | Collision | Lakeshore-blind spur boardwalk has no collider; blind deck collider 4.2×4.6 vs GLB 3.5×3.1; stair treads missing. | `poi_builder.gd` |
| X5 | Collision | `ranger_station_cabin` pivot not re-centred in x/z, so collider and mesh are misaligned. | `poi_builder.gd` |
| X6 | Gameplay | Spotting telescopes are placed on the ground, not on the tower decks. | `poi_dressing_builder.gd` |
| X7 | Gameplay | Tripod silently packs when you step more than 1.15 m away and gives no feedback. | `player_equipment_rig.gd` |
| X8 | Vehicle | Rear spotting deck and step positions are mirrored (front of the hood). | `safari_cruiser_vehicle.gd` |
| X9 | Vehicle | Exit position is unchecked (can be inside a fence, rock or water). | `safari_cruiser_vehicle.gd` |
| X10 | Photo | Capture camera `far` (2600 m) is shorter than the horizon (2950 m). | `camera_system.gd` |
| X11 | Photo | Grabs the previous frame (no `RenderingServer.frame_post_draw` wait). | `camera_system.gd` |
| X12 | Atmos | Panorama sky swap replaces the procedural sky material permanently; palette updates are lost. | `day_night_weather_director.gd` |
| X13 | Audio | `ambient_soundscape_controller.gd` L265–275: dead `globalize_path` fallback (never true in exports). | `ambient_soundscape_controller.gd` |
| X14 | Assets | `portable_popup_blind (1).glb` was dropped at import, so the requested asset is missing (#10). | `world/landmarks/` |
| X15 | Wildlife | Water-edge bounce flips heading instantly (pops). | `creature.gd` |
| X16 | Vegetation | Legacy-slot impostors ignore textures entirely (solid colour quads). | `reserve_vegetation_distributor.gd` |

No missing `res://` paths were found: every reference in `.gd`, `.tscn` and `.tres` files
resolves.

---

## Fix plan (phased commits)

1. **Core Interactions:** #1–#9, X2–X6.
   - `InteractionRouter`;
   - structure colliders (tower, cabin, boardwalk, blind);
   - door, seat and pickup props;
   - flashlight;
   - scope eyepiece;
   - blind B asset and placement.
2. **Environment, Rendering and LOD:** #19–#27, X12, X16.
3. **Photography, Gear and Audio:** #11–#16, X1, X7, X10, X11, X13.
4. **Vehicle, Animals and Animations:** #17, #18, #28, X8, X9, X15.
5. **Optimisation and Polish:** #23 budgets, tests, docs.

**Verification:** there is no local Godot (the release CDN is blocked from the sandbox).
Every phase is checked by the conventions checker locally, and by `ci.yml` (Godot 4.7.2
import, smoke boot and the unit suite) on push.
