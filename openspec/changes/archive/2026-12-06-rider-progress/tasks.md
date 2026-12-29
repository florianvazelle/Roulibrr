# Tasks

## 1. New notes during the ride

- [x] 1.1 In `scenes/ride_screen.gd`, note `time_of_day` when the ride starts (next to the `trainer` note) and `workout_completed: true` on `_player.completed`. Verify: a new test in `tests/test_recording.gd` checks that a recorded ride's JSON has both notes after recovery from `current.jsonl`.
- [x] 1.2 In `scenes/free_ride_world.gd`, note `summits` (a running count) after each timed summit in `_change_climb`, and `sprints: {won, total}` in `_end_sprint`. Verify: `tests/world_load_check.gd`, or a new `-s` check, rides a short climb and a sprint by setting `distance`, then reads both notes from `Recorder.ride`.

## 2. Facts per ride in the index

- [x] 2.1 Add `scripts/ride_facts.gd` (`RideFacts.of(ride)`), giving the fields in design decision 1:
  - `climbed_m` from smoothed `alt`;
  - `route_finished` within 50 m;
  - `areas` from `Areas.along`;
  - `ftp_test` from `RideMetrics.ramp_ftp`;
  - `workout_goal` from `WorkoutLibrary.template`;
  - `counted` following the trainer rule and `OS.is_debug_build()`.

  Verify: new `tests/test_progress.gd` cases cover a synthetic route ride (finished and short of the end), a generated ride (`climbed_m == 0`), a simulated ride and an old ride without notes.
- [x] 2.2 Store `facts` and a facts version in `RideHistory._entry`. Make `list()` upgrade entries with an older or missing version from their files, once. Verify: a test writes an index without facts and checks that `list()` returns facts for every readable ride and rewrites `index.json` only once.
- [x] 2.3 Time the upgrade with 200 synthetic one-hour rides. Verify: under 5 s on the dev machine; record the figure in the design's risks.

## 3. Level and streak

- [x] 3.1 Add `scripts/progress.gd`: `Progress.of(facts, today)` with XP (20/km, 50/summit, 100/completed workout), levels 1–20 at `500·L·(L−1)`, and the current and best week streak (Monday weeks, 20 min, the current week can't break it). Verify: tests cover a first level-up at 50 km, the level 20 cap, a streak alive on a Tuesday, 12 + 10 min making a week, and a gap resetting the current streak while keeping the best.
- [x] 3.2 Add `Progress.current()` with a cache, cleared by `RideHistory.save`, `RideHistory.delete` and `RiderProfile.use_profile`. Verify: a test saves, deletes and switches profiles and sees the right level each time.

## 4. Route badges and achievements

- [x] 4.1 Add route badges to `Progress.of`, keyed by `route_id` and named from the facts. Verify: tests cover a finished Alpe d'Huez, Chianti 2 km short, and an imported route whose file was deleted (the badge is kept).
- [x] 4.2 Add the achievements table: 7 per-ride, 5 long-term and 3 secret, each with a check. Detail-based ones require the fact to be present. Verify: one test per achievement, plus the old night ride that earns 1,000 km progress but not Night owl.

## 5. Monthly missions

- [x] 5.1 Add `scripts/missions.gd`: a pool of at least 8 goals, `pick(year, month)` with a fixed integer mix instead of `hash()`, stages opening on days 1/8/15, and the catch-up week from day 22. Verify: tests cover the same pick for the same month twice and three different goals, a ride before stage 2 opened not counting for it, a late start finishing in the catch-up week, and a finished month unlocking `jersey_month_MM`.
- [x] 5.2 Add the past-month result and the jersey name with the year it was first earned. Verify: a test shows March 2027 at 2 of 3 after April starts, with no way to complete it.

## 6. Unlockable colours

- [x] 6.1 Add 7 level colours and 12 monthly jersey colours to `data/rider_items.json` with `unlock` fields. Make `RiderLook.apply` use the default colour for a locked id while keeping the saved look. Verify: `tests/test_rider.gd` covers a locked jersey falling back while the pattern stays, and an unlocked one applying.
- [x] 6.2 On My rider (`scenes/my_rider.gd`), show locked colours with a lock icon and their unlock text, and make them unselectable. Verify: a menu-screenshots capture of my_rider in English and French at 800×480 shows the locks with no LayoutCheck problems.

## 7. Showing progress

- [x] 7.1 Ride report: an `after_ride` card that lists the difference between `Progress.of` with and without this ride, or a one-line "doesn't count" note for a simulated ride in a release build. Celebrate a new level or a finished mission, following "Reduce motion". Verify: a scratch-scene capture of the report for a synthetic ride that levels up shows the card. A `tests/ui_check.gd` case checks that History mode shows no card.
- [x] 7.2 Home: the streak and mission line. The profile picker and Home avatar: a level badge. Verify: a menu-screenshots capture of main_menu and profile_picker at 800×480 in English and French, with no LayoutCheck problems.
- [x] 7.3 Profile screen: a Progress tab with the level bar, streaks, badges, achievements (greyed with how to earn them; secret ones as "?") and this month's mission, marking the catch-up week. Verify: a design-canvas-sync probe or scratch capture of the tab with synthetic facts, in both languages at 800×480 and 1280×720.
- [x] 7.4 Add every new string to `assets/i18n/strings.csv` with French, then reimport. Verify: `just test` passes, including `tests/test_language.gd`.

## 8. Integration checks

- [x] 8.1 `just test` passes, with the full log grepped for `FAIL|failure`.
- [x] 8.2 In a debug build, ride the simulated trainer on Chianti far enough to finish a short stage, save, and check that the report card, Home line, avatar level and Progress tab agree. Verify: screenshots of each.
- [x] 8.3 Check the release-build rule: export Linux (`just export Linux`), ride on the simulated trainer, save. Verify: the report shows the "doesn't count" line, and Home and Progress are unchanged.
