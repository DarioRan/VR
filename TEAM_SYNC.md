# Team Sync

The one place where we tell each other what we are doing, what changed, and what we want to add.
Read it before you start a session. Update it before you push.

Team: Ahmed, Dario, Narmeen, Sofia.

## How to use this file

1. **Before you start:** pull, then read "Status board", "Changelog" and "Blockers".
2. **Before you push:** update your row in the status board, your tickets' status, and add a
   line to the changelog.
3. **Changed something others use** (a contract in Section 5 of the plan, a room size, a shared
   scene, project settings)? Add it under "Contract changes" and tell the group chat.
4. **Have an idea?** Add it to "Ideas". We decide at the next standup; nobody builds an idea
   before it is accepted.
5. Keep entries short (one line each), newest first, and start with the date and your name.
6. To avoid merge conflicts in this file, only edit your own rows and add new lines at the top
   of a list. If you get a conflict here, keep both sides.

---

## Status board

| Role | Owner | Working on now (ticket) | Next | Blocked by |
|---|---|---|---|---|
| A. XR platform and locomotion | Ahmed | A-01 to A-09 on branch `feature/a-xr-platform` | Test on the Quest, merge | needs headset time |
| B. Portals and rendering | Narmeen | B-01 desktop portal preview (v0, `feature/portal-preview`) | B-04 polish, B-03 on the Quest | B-03: my headset is broken, need to borrow one |
| C. Rooms, corridors and hub | (assign) | | | |
| D. Tour, puzzles and data | (assign) | | | |

## Milestones

- [x] Codebase skeleton: core contracts, test rooms, smoke test, debug joystick locomotion
- [ ] **M0, Thu 26 Nov:** everyone deploys a build to the Quest, contracts agreed, area taped
- [ ] **M1, Tue 1 Dec:** walk between two rooms through a portal and a corridor on the Quest
- [ ] **M2, Fri 4 Dec:** full 5-room tour, all three techniques + stride scaling, runtime switch
- [ ] **M3, Tue 8 Dec:** puzzles in, pilot done, feature freeze at 18:00
- [ ] **M4, Wed 9 Dec:** final APK (tag v1.0), demo video, log analysis
- [ ] **Defense, Tue 15 Dec** and **Moodle upload, Fri 18 Dec**

## Project plan

Full plan (architecture, technical notes, risks): the shared "2-Week Implementation Plan" doc.

**Goal by Wed 9 Dec:** a standalone Quest build that (1) re-implements portals, corridors,
the central hub and stride scaling in one 2.5 x 2.5 m play area, (2) wraps them in a 5-room
real-estate walkthrough with a runtime technique switch, (3) adds overlap puzzles on top, and
(4) logs time, boundary hits and room transitions for a small pilot.

**Key dates:** integration days Tue 1 and Fri 4 Dec · feature freeze Tue 8 Dec 18:00 ·
final build Wed 9 Dec · paper and rehearsal 10 to 14 Dec · defense Tue 15 Dec · Moodle Fri 18 Dec.
Weekends are buffer only.

**If we run late, cut from the bottom:** Must > Should > Could (column P below).

### How to use the tickets

- **Status:** `todo` · `doing (Name)` · `v0` (first version merged, needs more work) · `done` · `cut`
- Take a ticket by setting its status to `doing (YourName)`. Set `done` only when it meets the
  definition of done: runs on the Quest at 72 Hz, logs its events, merged to `main`, tried by a teammate.
- New work gets a new ID at the end of its area (for example `C-14`) and a changelog line.
- Owner = role from the status board (A, B, C, D) or `All`.

### Setup (M0, Thu 26 Nov)

| ID | Ticket | Owner | Due | P | Status |
|---|---|---|---|---|---|
| SET-01 | Repo and Godot project skeleton: contracts, autoloads, test rooms, smoke test | Ahmed | 25 Nov | Must | done |
| SET-02 | Debug joystick locomotion (left stick move, right stick snap turn) | Ahmed | 25 Nov | Should | done |
| SET-03 | TEAM_SYNC.md for status, changes, room plan, ideas and tickets | Ahmed | 25 Nov | Must | done |
| SET-04 | Kickoff: assign roles A to D, agree on the contracts (plan Section 5) | All | 26 Nov | Must | todo |
| SET-05 | Each machine: Godot 4.7.2, Android SDK + JDK 17, Android build template | All | 26 Nov | Must | todo |
| SET-06 | Each person deploys a build to the Quest (**M0**) | All | 26 Nov | Must | todo |
| SET-07 | Install Git LFS on each machine (`brew install git-lfs && git lfs install`) | All | 26 Nov | Must | todo |
| SET-08 | Tape the 2.5 x 2.5 m area; reserve a room for integration days and the pilot | All | 26 Nov | Must | todo |
| SET-09 | Add the Godot OpenXR Vendors (Meta) plugin and check it on the Quest | A | 27 Nov | Should | todo |

### A. XR platform and locomotion

| ID | Ticket | Owner | Due | P | Status |
|---|---|---|---|---|---|
| A-01 | XR rig on the Quest: controllers, sphere hands, hold-to-recenter on the taped square, refresh rate | A | 27 Nov | Must | v0 |
| A-02 | RoomManager v1: one active room, `prepare_room`, enter/exit signals | A | 30 Nov | Must | v0 |
| A-03 | Stride scaling per room, tested on the headset | A | 2 Dec | Must | v0 |
| A-04 | Hide the view jump when the stride gain changes at a room swap (fade to black) | A | 3 Dec | Should | v0 |
| A-05 | Boundary-hit detection and logging | A | 3 Dec | Must | v0 |
| A-06 | Boundary warning: darken the view near the edge | A | 3 Dec | Should | v0 |
| A-07 | Stride gain cap for the pilot (1.25 / 1.5 / 2.0, left Y button), logged. Cut: the apartment's stride curves ignore the cap, and the study keeps one stride for all techniques | A | 7 Dec | Should | cut |
| A-08 | Performance: 72 Hz, physics at display rate, foveation, MSAA 2x, `PerfMonitor` log; verify on the Quest | A | 7 Dec | Must | v0 |
| A-09 | Build script `scripts/build_quest.sh`, final APK, tag `v1.0` (**M4**) | A | 9 Dec | Must | v0 |

### B. Portals and rendering

| ID | Ticket | Owner | Due | P | Status |
|---|---|---|---|---|---|
| B-01 | Desktop portal prototype: SubViewport + camera following the player relative to the paired portal | B | 27 Nov | Must | v0 |
| B-02 | Portal crossing triggers RoomManager | B | 30 Nov | Must | v0 |
| B-03 | Portal running on the Quest (mono preview), measure fps | B | 30 Nov | Must | todo |
| B-04 | Portal polish: clipping, half-res viewport, render only when on screen | B | 2 Dec | Must | todo |
| B-05 | Placement check: portals must sit inside the play area | B | 2 Dec | Should | todo |
| B-06 | Align the player to the destination portal after crossing | B | 2 Dec | Must | todo |
| B-07 | Smooth transition, no flicker on crossing | B | 3 Dec | Should | todo |
| B-08 | Preview on hub doors | B | 3 Dec | Could | todo |
| B-09 | Stereo-correct portals | B | n/a | Could | todo |
| B-10 | Puzzle P2: keypad code visible only through a portal | B | 7 Dec | Should | todo |
| B-11 | Record the demo video (with C) | B | 9 Dec | Must | todo |

### C. Rooms, corridors and hub

| ID | Ticket | Owner | Due | P | Status |
|---|---|---|---|---|---|
| C-01 | Draw the 5-room floor plan with real sizes; fill in the Room plan table below | C | 27 Nov | Must | todo |
| C-02 | Greybox rooms 1 and 2 (replace the test rooms) | C | 27 Nov | Must | todo |
| C-03 | Corridor v1: L-shaped corridor scene, swap when the old door is out of view | C | 30 Nov | Must | v0 |
| C-04 | Corridor way back (to_room -> from_room) | C | 2 Dec | Must | todo |
| C-05 | Central hub room with 3+ HubDoors and the way back to the hub | C | 2 Dec | Must | todo |
| C-06 | Greybox rooms 3 to 5 | C | 2 Dec | Must | todo |
| C-07 | The same floor plan built 3 ways (one `RoomLayout` per technique) | C | 3 Dec | Must | todo |
| C-08 | Puzzle designs on paper (with D) | C | 4 Dec | Must | todo |
| C-09 | Puzzle P1: key from the bedroom opens a door that leads back to room 1 | C | 7 Dec | Must | todo |
| C-10 | Auto-fit the layout to any play-area size | C | n/a | Could | todo |
| C-11 | Record the demo video (with B) | C | 9 Dec | Must | todo |

### D. Tour, puzzles and data

| ID | Ticket | Owner | Due | P | Status |
|---|---|---|---|---|---|
| D-01 | EventLogger: one CSV per session, pull with adb | D | 27 Nov | Must | v0 |
| D-02 | Debug HUD: room, technique, fps, distance to boundary | D | 27 Nov | Should | todo |
| D-03 | Tour task v1: points of interest per room, collect, return to room 1 | D | 30 Nov | Must | todo |
| D-04 | Hook log events to RoomManager signals | D | 1 Dec | Must | v0 |
| D-05 | Runtime technique switch (wrist menu) -> `RoomManager.set_technique` + layout swap | D | 2 Dec | Must | todo |
| D-06 | Real-estate content: room names, area panels, CC0 furniture | D | 3 Dec | Should | todo |
| D-07 | Puzzle designs on paper (with C) | D | 4 Dec | Must | todo |
| D-08 | Puzzle state manager (flags + events) and tutorial room | D | 7 Dec | Must | todo |
| D-09 | Pilot protocol: counterbalanced order, 1 to 5 ratings (presence, sickness, floor-plan sketch) | D | 7 Dec | Should | todo |
| D-10 | Participant ID setting before each session | D | 7 Dec | Should | todo |
| D-11 | Minimap | D | n/a | Could | todo |
| D-12 | Log analysis and charts for the paper | D | 9 Dec | Must | todo |

### Shared: integration, pilot, paper

| ID | Ticket | Owner | Due | P | Status |
|---|---|---|---|---|---|
| ALL-01 | Integration day 1: two rooms via a portal and a corridor on the Quest (**M1**) | All | 1 Dec | Must | todo |
| ALL-02 | Integration day 2: full 5-room tour, 3 techniques + stride, bug list (**M2**) | All | 4 Dec | Must | todo |
| ALL-03 | Puzzle P3: impossible geometry (object seen from two overlapping rooms) | C + D | 8 Dec | Should | todo |
| ALL-04 | Bug fixing before the freeze | All | 8 Dec | Must | todo |
| ALL-05 | Pilot: team + 2 to 4 classmates, all three techniques | All | 8 Dec | Should | todo |
| ALL-06 | Feature freeze at 18:00 (**M3**) | All | 8 Dec | Must | todo |
| ALL-07 | 20 to 30 s clip at each milestone (raw material for the video) | All | each M | Should | todo |
| ALL-08 | One paper paragraph per role on your feature | All | 9 Dec | Must | todo |
| ALL-09 | 2-page paper: edit and finalize | All | 14 Dec | Must | todo |
| ALL-10 | Slides and 2 rehearsals | All | 14 Dec | Must | todo |
| ALL-11 | Defense with live demo | All | 15 Dec | Must | todo |
| ALL-12 | Moodle upload: project, code, video | All | 18 Dec | Must | todo |

## Changelog

Newest first. Format: `YYYY-MM-DD, name: what changed (files)`. Mention ticket IDs.

- 2026-12-08, Ahmed: A-07 cut (see Decisions). Left Y still changes the cap shown in the HUD, but the apartment does not use it.
- 2026-12-06, Narmeen: **user study app + corridor and hub apartments** (branch
  `feature/study-techniques`, see `STUDY.md`). The same apartment built 3 ways by
  `apartment/tools/build_apartment.gd`: `apartment/layouts/portal.tscn` (as before),
  `corridor.tscn` (5 corridors, each with an airlock at both ends: rooms and corridors swap only
  while both sliding doors are shut, `apartment/corridor/airlock.gd`, `apartment/door_leaf.gd`),
  `hub.tscn` (the lobby is the hub with 5 doors, one room loaded behind the one open door,
  `apartment/hub/hub_doors.gd`). `main.tscn` is now the study app (`study/study_app.gd`): name,
  technique choice (counterbalanced), start circle, trial, 8 questions (1 to 5). Data in
  `user://study/`: participants.csv (names) and results_<TECHNIQUE>.csv + results_all.csv (ids
  only). Measures: time, boundary hits/time, wall entries/time, wrong codes, distances, rooms, fps
  (`study/study_recorder.gd`). Analysis: `study/analyze_study.gd` (mean/SD, best per measure,
  Friedman). Tests: apartment_walk 63, corridor_walk 51, hub_walk 63, study_flow 29, smoke 48,
  all pass. Not yet on the headset.
- 2026-12-06, Narmeen: apartment changes. Start in front of the lobby portrait facing the doors;
  desktop eye height 1.43 m (152 cm person). Red button on a small table in every room: the
  code note starts hidden and appears when the button is touched (`apartment/reveal_button.gd`,
  desktop B). Safes on a 40 cm stand (keypad 1.1 m, display 1.3 m). Distance blur on the door
  previews only (B-01, `connectors/portal.gd` + `portal_screen.gdshader`, desktop V): the room
  you are in is always sharp; the room behind a door is blurred by blur_max * (1 - e^(-1.4 *
  (d - 0.3))), d = metres from the opening, so it comes into focus in the last steps before the
  door. 17-tap blur in the screen shader, no camera depth of field. Walls 2.7 m, signs smaller, bedroom desk/chair and
  living-room armchair and alcove clutter removed. Walk test 63/63. Not yet on the headset.
- 2026-12-05, Narmeen: `main.tscn` is now the apartment (was `apartment/apartment.tscn`), so F5
  and every Quest build start in the house; `run/main_scene` is unchanged. Ahmed's old main
  scene (rig + room_01/room_02, Tab switches rooms) moved to `tests/rig_test.tscn` with its
  script; `tests/smoke_test.gd` and `connectors/portal_test.tscn` use it (smoke test 48/48).
  Also: a door now only counts once you are 6 cm through it, so standing in a doorway no
  longer flips rooms back and forth (seen on the Quest: 8 swaps in 1 s). Walk test 50/50.
- 2026-12-02, Narmeen: Dario's safe (`extension/puzzles/office_safe/`, unchanged) in all 5 apartment
  rooms, each with its own code (bedroom 2718, kitchen 4719, living room 3141, main bathroom
  1618, bathroom 5772) and the room's portrait piece locked inside (hidden until it opens).
  The code is on a paper note (Dario's `code_clue.gd`) on the wall behind you as you come
  in: the alcove's back wall in north rooms (so fetching the code walks you to the real
  south edge), the door wall in bathrooms. Safes stand at the far wall. Desktop: numpad or
  0-9 / Enter / Backspace near a safe. Safe events log as `safe_<room>`. Walk test: 48
  checks. For D: OK to reuse the safe this way? The office itself is still not in the house.
- 2026-12-02, Narmeen: apartment after the first headset try. No more halls: both bathrooms
  are real-south-half rooms entered straight from the bedroom (R door) and the living room
  (L door), and you go back through that room. Doors no longer stop you carrying a piece
  (piece.gd already allows only one at a time). New `apartment/wall_fade.gd`: the view goes
  dark with a "step back" note when your head is inside a wall or furniture (boxes with the
  meta `solid`, set by the builder) or out of the room; walking through doors never triggers
  it. Walk test now 28 checks. Note for C: the halls from the lobby plan are gone in this
  layout; a hall is not needed, because every door already moves you between the real halves.
- 2026-12-02, Narmeen: whole apartment on stride curves, doors fixed in the walls
  (`apartment/`, run `apartment.tscn` with F6). Sofia's rooms and portrait puzzle on one real
  door line (real z = 0, slots L/C/R at real x -0.83 / 0 / +0.83): lobby and the two halls
  use the real south half, bedroom / kitchen / living room the real north half plus an
  alcove behind their doors (bathrooms and halls: see the newer entry above). All rooms 3.6 m wide (gain 1.44), north rooms 3.3 m
  deep, south rooms 1.9 m. Every door crossing moves you between the halves, so there is
  always real floor ahead. Rooms are generated by `apartment/tools/build_apartment.gd` (one
  table of rooms, doors and furniture) and saved as normal scenes in `apartment/rooms/`.
  Doors: `apartment_door.gd`: the way back to the lobby is always open (Sofia's "only with
  a piece" rule trapped visitors; it is still there as `need_piece_to_leave`), and you cannot
  carry a piece into another room. Desktop: P picks up / places / drops a piece. Curve classes moved to
  `connectors/warp/`. New test `tests/apartment_walk_test.gd` (23 checks, every door, all 5
  pieces). Not done: office (free slots: bedroom hall L, living hall R), real furniture
  models, corridors and hub on this layout, gain-cap presets on the curves.
- 2026-12-02, Narmeen: prototype, doors fixed in the walls with stride curves
  (`connectors/warp_test/`, run `warp_test.tscn` with F6). `WarpRoom` (extends Room): the z gain
  depends on where you stand on the real floor (points of real z, gain), so the door line is
  the real centre (z = 0) in every room. Lobby: real south half, gain 1 rising to 2 at the
  door (feels 1.9 m deep). Kitchen: real north half at gain 2 (2.5 m deep) plus an alcove at
  gain 0.5 beside the door, where the key is, so you turn round, fetch it, and start the room
  from the real south edge. Each room has its own door Portal at the same spot.
  `WarpStrideScaler` (extends A's StrideScaler, swapped in only by the test scene) applies
  the curves; `SimWalker` makes WASD move the real head in the simulator (DebugLocomotion
  slides the play area, so gains never show there). Portal: preview follows WarpRoom
  curves; objects entirely in front of a portal are left out of its preview (part of B-04);
  a frame exactly on the portal plane no longer cancels a crossing. For the group: A (curve
  in StrideScaler, gain caps), C (rooms on the centre door line), D (does it change the study?).
- 2026-12-01, Narmeen: portal: preview uses the destination room's stride gain (no
  view jump on crossing, no wall seen from outside); a portal can only be entered from its
  front (+Z) in both rooms, the back is a see-through ring that does nothing; `two_way`
  (default on) keeps it in to_room as the way back; `style = MYSTIC` (default) draws
  an oval spark ring that opens up, with spark particles; jumps > 0.75 m never count as a
  crossing. Note for A: with the preview already at the new gain, the StrideScaler fade on
  a portal crossing is not needed.
  Merged main (Sofia lobby, Dario office): a Portal inside a room scene (Sofia gates, office
  return portal) only exists in its own room, never two-way, so the lobby renders 3 previews,
  not 8; a portal disabled with process_mode shows no preview. New default `style = AUTO`: a portal
  inside a room scene is a plain `DOORWAY` (just the view, the door keeps its own frame), one
  outside the rooms gets `MYSTIC`; setting the style by hand still wins. Note for A: RoomManager has no
  unregister, so a freed room stays listed (portal.gd skips it).
- 2026-11-26, Narmeen: B-01 portal preview v0 (`connectors/portal.gd`, `portal.tscn`,
  `portal_screen.gdshader`; test scene `connectors/portal_test.tscn`, run with F6). One
  Portal node joins two rooms and shows the other room through the opening; crossing works
  both ways. Branch `feature/portal-preview`.
- 2026-11-27, Dario: safe moved to the end of the office lane, facing south; one piece slot
  (`PieceSlot`) instead of pieces 6-7 (Sofia's one-piece-per-room flow); opening the safe opens
  the office return portal until piece pickup exists. Code note above the desk.
  Branch `feature/office-safe`.
- 2026-11-27, Dario: office redone on Sofia's lobby plan (Lobby-North-Doors, 25 Nov):
  2.0 x 1.65 m north of the lobby strip, one lane from `Door_lobby` (0, +0.45) to the safe at
  the north end (0, -1.0), freestanding one-way `ReturnPortal` at z -0.17 (closed until
  `open_return_portal()`), desk west wall, shelf east wall. Preview scene shows the lobby strip.
  Branch `feature/office-room`.
- 2026-11-25, Dario: P2 office safe v0 (`extension/puzzles/office_safe/`): keypad pressed by
  touching keys with the hand spheres, code 4719 on a note on the office west wall (static
  stand-in for the portal window), door opens, pieces 6-7 slots inside. Branch
  `feature/office-safe` (on top of `feature/office-room`, merge that first).
- 2026-11-25, Dario: office greybox (`rooms/office.tscn`) on the plan's blueprint: zone
  1.75 x 1.75 m, doors N1 -> hallway and E2 <- bedroom, desk west wall, `SafeSlot` in the SW
  corner. `tests/room_preview.tscn` shows one room with the rig (until RoomSandbox exists).
  Branch `feature/office-room`.
- 2026-11-25, Dario: D-01 EventLogger: `room_entered` logs the connector used as `via`,
  `set_participant()`, event names listed in the header. D-02 debug HUD (autoload `DebugHud`,
  debug builds only, toggle X / H). Smoke test covers both. Branch `feature/logger-hud`.
- 2026-11-25, Ahmed: A-01 to A-09 on branch `feature/a-xr-platform`: hold-to-recenter,
  72 Hz + physics rate, foveation, MSAA 2x, `ScreenFade` (boundary warning + fade on gain
  jumps), gain-cap presets, play-area footprint, `PerfMonitor`, `scripts/build_quest.sh`,
  hands fixed (spheres were stretched to 1 m tall). Smoke test: 23 checks. Needs a Quest test.
- 2026-11-25, Ahmed: added the project plan and all tickets (SET, A, B, C, D, ALL) to this file.
- 2026-11-25, Ahmed: project skeleton in `impossible-spaces/` from `basic-xr-scene`.
  Autoloads `RoomManager` and `EventLogger`; `Room`, `Connector`, `Portal`, `Corridor`,
  `HubDoor`, `RoomLayout`, `PlayArea`; `StrideScaler`, `BoundaryMonitor` and
  `DebugLocomotion` on the XR rig; test rooms `room_01` and `room_02`; `tests/smoke_test.gd`.
  See README for controls.

## Contract changes

Any change to a shared API, signal, scene structure or project setting. Say who is affected.

- 2026-12-06, Narmeen (branch `feature/study-techniques`): the root of `main.tscn` is the study
  app; the apartment is loaded as a layout under `World` (`apartment/layouts/*.tscn`), and
  `apartment.gd` finds the rig through the group `xr_origin`. New: `RoomManager.unregister_room()`
  (rooms unregister on exit, so layouts can be swapped), `EventLogger.event_logged` signal,
  WallFade counts every *active* room (the hub plus its open room). Affects: A (the rig is in
  main.tscn as before), C (corridor and hub layouts exist now: review before building your own),
  D (study data and logging).
- 2026-12-05, Narmeen: `res://main.tscn` is the apartment; the old rig + test rooms scene is
  `res://tests/rig_test.tscn` (same uid, so editor links follow). Load that one for rig tests.
  Affects: A (your test scene moved), everyone (F5 / Quest builds now start in the apartment).
- 2026-12-02, Narmeen: proposed apartment layout (`apartment/`): one door line on the real centre,
  rooms alternate between the real north and south halves, stride gain depends on where you
  stand (`WarpRoom.z_gains`). Replaces lobby_prototype's free-standing return portals (kept for
  now). `run/main_scene` is unchanged (still `main.tscn`): switch it to `apartment/apartment.tscn`
  when the group agrees. Affects: A (WarpStrideScaler extends StrideScaler; the curve should
  move into StrideScaler), C (room layout and furniture now live in the builder table), D
  (study: per-position gains instead of one gain per room).
- 2026-11-26, Narmeen: render layers 11 to 20 are reserved for portal previews; keep room
  content on layers 1 to 10. While a portal is visible, its destination room is shown
  (inactive, no processing) on a preview layer, and the portal removes layers 11 to 20 from
  the main camera's cull mask at runtime. Lights outside rooms (the Sun) also get layers
  11 to 20 so previews are lit. Portals live outside room scenes (child of Main).
  Affects: A (RoomManager visibility, rig camera), C (room scenes, layouts).
- 2026-11-27, Dario: the office expects a room with id `lobby` (door `Door_lobby`, return
  portal `to_room = &"lobby"`). The return portal is a normal `Portal` kept disabled
  (`process_mode`) until `office.open_return_portal()`; whoever builds piece pickup calls it.
  Affects: lobby owner, B (portals), pieces.
- 2026-11-25, Dario: new log event `code_entered` {"id", "ok", "entry"} on every keypad OK;
  the safe also logs `puzzle_solved` {"id": "P2"} itself until PuzzleState does it.
  Narmeen's modulus lock can reuse `code_entered` with id "exit". Affects: A (Narmeen), D.
- 2026-11-25, Dario: new autoload `DebugHud` (`extension/ui/debug_hud.gd`); it attaches a
  Label3D under the active camera at runtime, no rig edit. Left controller X toggles it
  (Y is A's stride cap). It shows the gain applied by `StrideScaler` and the cap.
  Event names and data keys are now listed in `core/event_logger.gd`: please log with those.
  Affects: everyone (left X is taken in debug builds).
- 2026-11-25, Ahmed: `StrideScaler.recalibrate()` is gone; recentering is
  `XROrigin3D.recenter()` (signal `recentered`), which also calls `StrideScaler.reset_base()`.
  New `ScreenFade` under `XRCamera3D`: use `flash()` to hide any jump (B: portal alignment).
  Affects: B, D.
- 2026-11-25, Ahmed: project settings: foveation high + dynamic, MSAA 3D 2x. The physics rate
  follows the headset refresh rate (72 Hz). Affects: everyone.

- 2026-11-25, Ahmed: names differ from the plan doc: `EventLogger` (not `Logger`, which is
  a built-in Godot class) and `RoomManager.prepare_room()` (not `preload()`, a GDScript keyword).
  Affects: everyone.
- 2026-11-25, Ahmed: use `XRCamera3D/HeadArea` (group `player`) for trigger zones; the old
  `Body` area does not follow the head. Affects: B, C.
- 2026-11-25, Ahmed: pinned **Godot 4.7.2 stable**. Affects: everyone.

## Room plan

The apartment as we agree on it. Owner C keeps this table up to date; everyone checks it
before building anything that sits inside a room (portals, puzzles, points of interest).
All rooms are centred on the 2.5 x 2.5 m play area. Stride gain = room size / 2.5 per axis.

| room_id | Name | Size (m) | Stride gain | Doors to | Contents (furniture, POIs, puzzles) | Status |
|---|---|---|---|---|---|---|
| room_01 | (test room) | 2.5 x 2.5 | 1 x 1 | room_02 | | placeholder |
| room_02 | (test room) | 5 x 2.5 | 2 x 1 | room_01 | | placeholder |
| | Entrance / living | | | | | to design |
| | Kitchen | | | | | to design |
| | Bedroom | | | | | to design |
| | Bathroom | | | | | to design |
| office | Office | 2.0 x 1.65 | 1 x 1 | lobby (south door on the lane); return portal -> lobby | desk W wall, shelf E wall, safe at the lane end (P2) | greybox |
| hub | Central hub (hub layout only) | 2.5 x 2.5 | 1 x 1 | 3+ rooms | | to design |

### Layouts (same rooms, different connections)

| Layout | Connections (from -> to : connector) | Owner | Status |
|---|---|---|---|
| Portals | lobby L/C/R -> bedroom/kitchen/living room, bedroom -> main bathroom, living room -> bathroom : door previews | B + C | v0 (`apartment/layouts/portal.tscn`) |
| Corridors | same doors, each through a corridor with an airlock at both ends | C | v0 by B (`apartment/layouts/corridor.tscn`) |
| Hub | lobby = hub with 5 doors (one per room), rooms only through the hub | C | v0 by B (`apartment/layouts/hub.tscn`) |
| Puzzle mode | portals + corridors mix (P2 needs a portal) | C + D | to design |

## Scene ownership

One owner per `.tscn`. Ask the owner before editing; or work in your own child scene.

| Scene | Owner |
|---|---|
| `tests/rig_test.tscn` (old main), `core/xr_rig/xr_origin_3D.tscn` | A |
| `main.tscn` (the apartment), `apartment/` | B |
| `connectors/portal*.tscn` | B |
| `rooms/*.tscn`, `connectors/corridor*.tscn`, hub | C |
| `extension/**` | D (puzzle scenes: whoever builds that puzzle) |

## Ideas

Proposals for the project. Status: `proposed`, `accepted`, `later`, `rejected`.

| Date | Who | Idea | Effort (S/M/L) | Status |
|---|---|---|---|---|
| | | | | |

## Decisions

What we agreed on, so nobody has to ask again.

- 2026-12-08: the study keeps the apartment's stride as built (x gain 1.44, z curve up to 2.0 at the door line, as in the paper), the same for portals, corridors and hub. No gain-cap comparison (A-07 cut). Change the stride only for all three layouts together, agreed with Narmeen.
- 2026-11-25: extension = real-estate walkthrough as the core, puzzle layer on top.
- 2026-11-25: target = Meta Quest standalone; no AI component.
- 2026-11-25: joystick movement is a debug tool only; the experience uses natural walking.

## Blockers and questions

Anything stopping you, or a question for the group. Remove it when solved.

- Dario: Sofia's two sheets disagree. Apartment plan: office, bedroom, kitchen off the lobby,
  bathroom via bedroom (C1), living room via kitchen (C2). Lobby-North-Doors: no office,
  doors bedroom / kitchen / living room, bathroom via living room (C1). Which is final, and
  which lobby door leads to the office? The office follows the lane pattern either way.
- 2026-11-25, Dario: PuzzleState API for the starter kit: the safe calls
  `PuzzleState.set_flag(&"safe_open", true)` if that method exists. OK with that name?
  And who logs `puzzle_solved`: each puzzle, or PuzzleState?

## Integration day checklist (Tue 1 Dec, Fri 4 Dec)

- [ ] Everyone pushed and merged to `main` the evening before
- [ ] `tests/smoke_test.gd` passes on `main`
- [ ] Fresh build deployed to the Quest from `main`
- [ ] Walk the full route in the taped area; note bugs under "Blockers" with an owner
- [ ] Record a 20 to 30 s clip for the final video
- [ ] Update "Status board" and "Milestones"
