# User study: portals vs corridors vs central hub

The apartment is built three times, the same rooms each time. Only the way the rooms are
connected changes. Each participant does the same task in all three. We measure how they move
and ask how it felt, then pick the best connection technique for each measure.
Owner: B (Narmeen). Branch `feature/study-techniques`.

## 1. The three techniques (after Rebelo et al. 2025)

All three solve the same problem: a house much larger than the 2.5 x 2.5 m tracked floor.
Rooms are stacked on top of each other on the real floor (*overlapping architecture*), and only
one is shown at a time. The techniques differ in **how and where the swap to the next room
happens**, and in what that costs the user.

| | Portals | Corridors | Central hub |
|---|---|---|---|
| Idea | A doorway shows the next room before you go through | A real passage between rooms. The swap happens out of sight, in the passage | Every room opens off one central room. You always come back to it |
| Swap | At the door plane, while you look into the next room | Inside the passage, while the room you left can't be seen (change blindness) | Behind a closed hub door, before it opens |
| Floor plan | Kept: doors are where they were | Kept: the door positions don't change. Only what lies behind them does | Changed: a star around the hub. Rooms that were next to each other are now reached through the hub |
| Preview of the next room | Yes | No | No (the door is closed until the room is loaded) |
| Extra walking | None | The passage, both ways | Back to the hub between rooms |
| Paper's trade-off | Fast and natural, but the rooms visibly overlap | Natural doorways and a believable plan, but transition areas cost time and space | Simple and robust, but it alters the layout and adds walking |

### Corridors in our apartment (`apartment/layouts/corridor.tscn`)

With three doors next to each other on one wall, three U-shaped corridors can't fit on the real
floor without their visible parts overlapping. So each corridor is two **airlocks** joined by a
lane:

- Behind each doorway is a small vestibule with two sliding door leaves: the room's door and a
  side door into the lane.
- Walk in: the door behind you closes. The room is swapped for the corridor while **both doors
  are shut**. Then the side door opens. Coming back works the same way in reverse.
- So you never see two overlapping spaces at once. This is the change-blindness swap of Suma et
  al. 2011, which the paper uses for corridors.
- The doors stay where they are in the portal apartment: lobby L to the bedroom, C to the
  kitchen, R to the living room; bedroom to main bathroom; living room to bathroom.

There are 5 corridors and 10 airlocks (`apartment/corridor/airlock.gd`, `apartment/door_leaf.gd`).

Sizes on the real floor:
- **Lane:** 0.65 m wide, from 0.85 m north of the door line to 1.0 m south of it.
- **Lobby-side booth:** 0.85 m deep.
- **Room-side booth:** 1.25 m deep.

In this house the rooms beyond the lobby don't squeeze your steps in the back half of the floor
(the portal house does). So the room-side booth looks its real depth, about 1.35 m, with its
side door, marked CORRIDOR, in view.

### Central hub in our apartment (`apartment/layouts/hub.tscn`)

- The lobby is the hub: the real south half of the floor, with **5 doors**. From left to right:
  bedroom, main bathroom, kitchen, bathroom, living room.
- Every room fills the real north half behind its door. The rooms all overlap each other, but
  none of them overlaps the hub.
- Walk up to a door: its room loads while the door is still shut, then the door opens.
- Walk away (or to another door): the door closes, and the next room loads only after that.
- Only one door is open at a time.
- The main bathroom and bathroom no longer hang off the bedroom and living room. They have
  their own hub doors. That is the layout change the paper describes for hubs.

(`apartment/hub/hub_doors.gd`)

### Portals (`apartment/layouts/portal.tscn`)

This is the apartment as it was on main: preview screens in the doorways, with the distance blur
on the room behind the door.

## 2. The study app (`main.tscn` → `study/study_app.gd`)

1. **Name**: type it on the floating keyboard (laser + trigger, or poke). Desktop: type and
   press Enter.
   - It gets an id: P01, P02 and so on. The name goes **only** in `participants.csv`.
2. **Choose a technique**: Portals, Corridors or Central hub.
   - The panel shows the counterbalanced next one ("next"); finished ones are green ("done").
   - Orders cycle through all 6 permutations: P01 gets P-C-H, P02 C-H-P, P03 H-P-C, P04 P-H-C,
     P05 C-P-H, P06 H-C-P.
   - Desktop: 1, 2, 3.
3. **Start**: stand in the green circle in front of the sign and press Start. Desktop: Enter.
4. **Trial**: the apartment loads in the lobby. Task: open the 5 safes (the red button shows the
   code) and bring the 5 pieces to the portrait.
   - The trial ends by itself when the portrait is complete.
   - Abort: hold B on the right controller for 2 s. Desktop: End.
5. **Questionnaire**: 8 statements, each rated 1 (strongly disagree) to 5 (strongly agree).
   Desktop: keys 1 to 5.
6. The trial is saved and you're back at step 2. After all three, press **New participant**.

### What is recorded (one row per trial)

**Quantitative** (`study/study_recorder.gd`)

| Column | Meaning |
|---|---|
| `duration_s` | start to portrait complete (or abort) |
| `completed`, `pieces_placed` | finished the task, pieces in the portrait |
| `safes_opened`, `wrong_codes` | puzzle performance |
| `boundary_hits`, `boundary_time_s` | times the head left the real square minus a 0.2 m margin (same rule as BoundaryMonitor), and time spent outside |
| `wall_entries`, `wall_time_s` | times the head went into a virtual wall or furniture (view more than half dark), and time inside |
| `room_entries`, `rooms_visited` | room changes, and different rooms entered (of 6) |
| `corridor_entries`, `corridor_time_s` | corridor layout only |
| `real_distance_m`, `virtual_distance_m` | walked on the floor, and covered in the apartment |
| `fps_mean`, `fps_min` | frame rate (min over 1 s windows) |
| `recenters` | recalibrations during the trial |

**Questionnaire** (1 to 5)

| Column | Statement |
|---|---|
| `q_presence` | I felt like I was really inside the apartment. |
| `q_natural` | Going from one room to the next felt natural. |
| `q_oriented` | I always knew where I was in the apartment. |
| `q_floorplan` | I could draw the apartment's floor plan from memory. |
| `q_spacious` | The rooms felt spacious, not cramped. |
| `q_sick` | I felt dizzy, sick or uncomfortable. *(lower is better)* |
| `q_effort` | Finding my way around took a lot of effort. *(lower is better)* |
| `q_enjoy` | I enjoyed walking through the apartment. |

### Files (`user://study/`, on the Quest `/sdcard/Android/data/fr.ubx.impossiblespaces/files/study/`)

| File | Contents |
|---|---|
| `participants.csv` | participant_id, name, created, order. **Private: don't commit, don't share.** |
| `results_PORTAL.csv`, `results_CORRIDOR.csv`, `results_HUB.csv` | one row per trial, per technique |
| `results_all.csv` | every trial in one file (same columns) |

The event logs in `user://logs/` and the results use only the participant id.

## 3. Running the study (5 to 6 people)

1. **Before**:
   - Clear the 2.5 x 2.5 m area and set the Quest's stationary boundary.
   - Install the build. Check that `results_all.csv` from earlier pilots has been pulled and
     backed up.
2. **Each participant** (about 25 minutes):
   - Consent. Explain the task once.
   - Type the name.
   - Run the three techniques in the suggested order, with the questionnaire after each.
   - Offer a short break between techniques.
   - Watch the cable and the walls. Abort (hold B) if they feel unwell.
3. **After**: pull the data and analyse it:
   ```
   adb pull /sdcard/Android/data/fr.ubx.impossiblespaces/files/study/ study_data
   godot --headless --path impossible-spaces -s study/analyze_study.gd -- study_data
   ```
   This writes `study_data/summary.md` (tables for the paper) and `study_data/summary.csv`.
   - **Per technique**: n, mean (SD) and median of every measure, with the best one in bold.
     Lower is better for time, boundary, walls, wrong codes, distance, sickness and effort;
     higher for the rest. Virtual distance is descriptive only, and a tie gets no winner.
   - **Best per measure**: how many measures each technique wins.
   - **Within participants**: each person ranks the three techniques on each measure. The
     summary gives the mean rank and a Friedman test (df = 2).
   - With 5 or 6 people, p < 0.05 needs a very consistent ranking. Report the results as
     trends.

**Choosing the best technique**: report the per-measure winners. Then for the paper, give one
recommendation per goal: comfort (boundary, walls, sickness), efficiency (time, distance,
effort) and experience (presence, natural, oriented, spacious, enjoy).

## 4. Tests

Run from `impossible-spaces/`. Each test's exit code is its number of failures.

```
godot --headless --xr-mode off --path . -s tests/apartment_walk_test.gd   # portals
godot --headless --xr-mode off --path . -s tests/corridor_walk_test.gd    # corridors
godot --headless --xr-mode off --path . -s tests/hub_walk_test.gd         # hub
godot --headless --xr-mode off --path . -s tests/study_flow_test.gd       # app + CSV
godot --headless --xr-mode off --path . -s tests/smoke_test.gd
```

The layouts are generated by `apartment/tools/build_apartment.gd`. Re-run it after changing a
room:

```
godot --headless --path . -s apartment/tools/build_apartment.gd
```
