# Playtest Sprint: Results

Base: `main` @ `7208ad9` (v0.10.1). Branch: `arena/77fe31a4-wild-frame-02`.
Root causes for every item are in [`PLAYTEST_AUDIT_REPORT.md`](PLAYTEST_AUDIT_REPORT.md),
which was written before any code changed. This page lists what was changed and how
to check it by hand.

| Phase | Commit | CI |
|---|---|---|
| Audit report | `343112e` | green |
| 1: Core interactions | `58cb802`, `6fe3b3b` | green after the stair fix |
| 2: Environment, rendering, LOD | `b25df08` | green |
| 3: Photo, gear, audio | `b255452` | one Stage 1 test assumption fixed in phase 4 |
| 4: Vehicle, animals, animation | `5c296d9` | green (all suites) |
| 5: Polish, docs | `44a0f80` | green |

**Verification limits.** The sandbox has no Godot binary and no GPU. Every phase passed the
conventions checker locally and the CI suite: Godot 4.7.2 import, headless smoke boot,
and roughly 1,500 assertions across all `tests/test_*.gd`. CI renders nothing on screen,
so the visual items need the manual checklist below.

## Fix matrix: the 28 playtest reports

| # | Report | Fix | Test |
|---|---|---|---|
| 1 | `E` never fires | Interaction ray is now blocked by walls and decks. Field-station inspect gives a toast and a journal entry. Prompts appear on every usable prop. | `test_playtest_interactions` |
| 2 | Tower can't be climbed | Stair, landing and deck colliders measured from the GLB. Stair-ramp slope assist. Stair corridors widened to fit the capsule. | `test_playtest_interactions` |
| 3 | Benches | `SeatProp`: E to sit with a limited look cone, E to stand. Camera and binoculars work while seated. | `test_playtest_interactions` |
| 4 | Backpack pickup | Pickup prop with feedback. | `test_playtest_interactions` |
| 5 | Flashlight | **R** toggles a head-mounted torch. | `test_playtest_interactions` |
| 6 | Telescope | Telescope moved onto the tower deck. Real eyepiece view with 4–24× zoom. | `test_playtest_interactions` |
| 7 | Main house | Cabin interior and porch colliders, plus a hinged door. | `test_playtest_interactions` |
| 8 | SW boardwalk | Boardwalk deck colliders follow the planks. | `test_playtest_interactions` |
| 9 | Pop-up blind | `PortableBlind`: placement checked against slope and unevenness, solid shell, door seat. Concealment only applies inside. **P** packs it. | `test_playtest_interactions` |
| 10 | Wrong blind asset | Uses asset B (`portable_popup_blind_b.glb`). | `test_playtest_interactions` |
| 11 | `K` calls silent | Call one-shots synthesised in the repo (`tools/audio/synth_wildlife_calls.py`). `WildlifeCallAudioController` plays them. With no call equipped, K plays a hand whistle. | `test_playtest_photo_gear` |
| 12 | Tripod does nothing | `TripodMount`: **T** plants the tripod and mounts the camera, with pan 150° / tilt 50° and zero sway. Moving or **E** steps off and leaves it standing. **E** on the tripod remounts; **T** nearby packs it. | `test_stage1_fp_core` |
| 13 | AF reticle unreadable | Two-tone drawn AF brackets (`AfBracketReticle`). | `test_playtest_photo_gear` |
| 14 | Live view ≠ photo (exposure, DOF, FOV) | EVF preview uses the same exposure and white-balance maths as the photo post. Live FOV comes from the lens (including focus breathing). The capture copies the live FOV. DOF comes from the capture camera's attributes. | `test_playtest_photo_gear` |
| 15 | Photo quality | Full-resolution GPU capture on demand (1280–2560 px by preset, MSAA + FXAA). Saved as JPEG with a thumbnail. A 320 px proxy is used for scoring. | `test_playtest_photo_gear`, `test_stage4_photography` |
| 16 | No hands | Procedural first-person arms (`FpArms`) holding the camera or binoculars. They hide while looking through the optics. | `test_playtest_photo_gear` |
| 17 | Jeep view obstructed | The GLB faces +Z, so the model is turned to the script's −Z. The seat sits on the cushion behind the wheel (it used to be inside the floor of the cargo bed). Wheels and colliders measured from the GLB. | `test_playtest_vehicle_wildlife` |
| 18 | Off-road feel, camera views | Suspension eases height and tilt. Wheel roll, steering and body lean are driven by bones. Synthesised engine and tyre loops follow speed. **C** cycles cabin, chase and trackside cameras. | `test_playtest_vehicle_wildlife` |
| 19 | Perimeter backdrop | Noise-silhouette forested ridge ring plus apron, blended into the sky and fog. | `test_playtest_environment` |
| 20 | White triangles, pop-in | Impostors keep alpha coverage and are fringe-fixed, with dithered LOD fades and wider margins. | `test_playtest_environment` |
| 21 | `+` cross-quads | Impostors are camera-facing. Legacy slots keep the textured mesh at LOD2. | `test_playtest_environment` |
| 22 | Visual quality | `RenderProfile`: AgX, lighter SSAO and aerial perspective, FXAA by default, 4× anisotropic filtering. | `test_playtest_environment` |
| 23 | iGPU performance | Shadow splits and distance, SSAO/SSIL/MSAA and volumetric budgets per preset. Focus ray at 15 Hz. Particle budgets. The capture viewport renders only on the shutter. CPU photo loops run on the 320 px proxy. Feelers and slope samples are staggered. | `test_playtest_environment`, `test_playtest_photo_gear` |
| 24 | Night too dark | Moon key light, an ambient floor and an exposure lift at night. | `test_playtest_environment`, `test_stage6_immersion` |
| 25 | Evening, golden hour | Three-stop sun colour ramp and continuous golden-hour grading. | `test_playtest_environment` |
| 26 | Wind strips | Soft radial mist wisps with proximity and distance fade. | `test_playtest_environment` |
| 27 | Time and weather snap | HDRI cross-fade sky shader. Fog, cloud and rain ease in. Scheduled weather never snaps. Ambient stems cross-fade. | `test_playtest_environment`, `test_stage6_immersion` |
| 28 | Animal animation | `LocomotionTuning`: per-species clip sync speeds with gait hysteresis. The rate is no longer applied twice. Bodies align to the slope. Feeler rays steer round obstacles. | `test_playtest_vehicle_wildlife` |

## Extra bugs found in the audit (X1–X16)

| # | Bug | Fix |
|---|---|---|
| X1 | K was both the call and white balance | White balance moved to **N** |
| X2 | Interact ray went through walls | Ray masked with terrain and static geometry |
| X3 | E leaked through open menus | `_world_input_allowed()` gate |
| X4 | Lakeshore blind spur and deck colliders | Measured colliders and stair treads |
| X5 | Ranger-station cabin collider offset | Pivot re-centred |
| X6 | Telescopes on the ground | Placed on the tower decks |
| X7 | Tripod packed itself at 1.15 m | Stays planted. Auto-packs only beyond 80 m, with a toast |
| X8 | Cruiser deck and step mirrored | Fixed by turning the model |
| X9 | Unchecked cruiser exit | Capsule and water check with fallback exits (right side, left rear, behind) |
| X10 | Capture far plane shorter than the horizon | 4500 m |
| X11 | Photo grabbed the previous frame | Renders once, then waits for `frame_post_draw` |
| X12 | Panorama swap broke the sky palette | Cross-fade sky shader |
| X13 | Dead `globalize_path` audio fallback | Removed |
| X14 | Requested blind asset missing | Asset B in use |
| X15 | Water-edge 180° heading pop | Stops at the edge and turns at the species' turn rate |
| X16 | Legacy impostors untextured | Textured mesh at LOD2 |

## Manual playtest checklist (needs a real window)

**Interactions**
- [ ] Walk up to the field-station post: the prompt shows only in line of sight, and E gives a toast and a journal entry.
- [ ] Climb the NW tower stairs to the deck. E on the telescope gives the eyepiece view; the wheel zooms; E leaves it.
- [ ] Sit on a camp bench and on a porch chair. Raise the camera while seated. E stands up.
- [ ] Open and close the cabin door, walk inside, and stand on the porch.
- [ ] R toggles the torch at night.
- [ ] P pitches the pop-up blind on flat ground and refuses steep ground. Enter it, sit at the port, then P packs it.

**Photo and gear**
- [ ] K with no call equipped plays a short whistle. Equip a call: K plays that call.
- [ ] N cycles white balance while the camera is raised. The viewfinder tint matches the saved photo.
- [ ] Dial exposure −2 and +2 EV: the viewfinder brightness matches the photo in the gallery.
- [ ] A distant ridge appears in photos (far plane). Photos look sharp at High and Ultra, and the gallery opens the full-size JPEG.
- [ ] T plants the tripod: mouse pans the head and the view is steady. Walk off, and the tripod stays. E on it remounts; T nearby packs it.
- [ ] The AF brackets are readable on bright sky and on dark forest.
- [ ] Arms and gloves hold the camera and binoculars and disappear when looking through them.

**Vehicle**
- [ ] E at the driver door (left): the view is from behind the wheel, looking forward through the windscreen.
- [ ] Drive over bumpy ground: the body eases over bumps, wheels roll and steer, and the engine pitch rises with speed.
- [ ] C cycles cabin, chase and trackside views. The chase camera doesn't go through hills or cabins.
- [ ] Park with the driver door against a rock or water, then press E: you step out on a clear side, or get a "No room" toast.
- [ ] Climb the rear spotting deck: it is at the back of the jeep.

**Wildlife**
- [ ] Watch a roe deer, a moose and a hare walk and trot: no visible foot sliding, and no walk/trot flicker.
- [ ] Animals on a slope tilt with the ground.
- [ ] Animals walk round the cabin and the parked cruiser instead of through them.
- [ ] An animal reaching the lake edge turns away smoothly.

**Environment and performance**
- [ ] On the Low and Medium presets on an iGPU: steady frame rate in camp, on the tower and in the marsh.
- [ ] Sunset to night: smooth colour ramp, a readable moonlit night, and no snapping during a weather change.
- [ ] Distant trees: no white triangles and no `+` cards. The horizon ridge blends into the fog.

## Known limits and follow-ups

- **Clip sync speeds:** these are each species' own gait speeds, bounded by a Froude size band. The GLB clips were not measured for stride, so a species whose authored clip is much faster or slower than its gait speed may still slide a little. If so, tune that species in `species_catalog.gd`.
- **Trackside camera:** it leapfrogs ahead along the current heading and does not follow tracks.
- **Synthesised audio:** the call and engine audio are synthesised placeholders that the repo owns. Recorded foley would sound better.
- **Live-view DOF:** the live view shows the lens FOV and exposure, but depth of field appears only in the captured photo. The live view keeps the default camera attributes for performance.
