# Design

## Context

- A saved ride is one JSON file in the profile's `rides/` folder. `RideHistory.dir` points at the active profile, set by `RiderProfile.use_profile`.
  - Next to the ride files is `index.json`, one entry per ride: `id, start, title, moving_time, distance, avg_power, tss, has_positions`. `_rebuild_index` regenerates it from the ride files when it is missing or broken.
- What a ride already holds:
  - `start`, as unix seconds;
  - `samples`: `t, distance, power, cadence, speed, hr, lat, lon, alt`;
  - `alt` only on route rides; generated rides set speed only;
  - `summary`: `moving_time, distance, np, tss…`;
  - notes added with `Recorder.note`: `trainer` (`"simulated"` or a device id), `route`, `route_id`, `workout {name, template, segments, …}` and `sprint_seed`.
- Not recorded today: the time of day, which climbs were summited from the foot (only `climbs.json` bests), sprint results (only `sprints.json` bests) and whether a workout was completed (`_player.completed` only finishes the ride).
- `RideMetrics.ramp_ftp(ride)` already works out an FTP test result from the samples.
- `Areas.along(route)` gives one area per 500 m chunk. Workout templates have a `goal` field (`Sweet Spot`, `Threshold`, `VO2max`, …).
- A ride is saved only when the rider presses Save on the report (`ride_report.gd _save`). Discarding saves nothing. Demo rides are never saved.
- Colours live in `data/rider_items.json`: 8 jersey and 6 bike colours, all free. `RiderLook.item()` falls back to the default when an id is missing.

## Goals / Non-Goals

**Goals:**
- One pure function from a list of ride facts to all progress values. Home, the Progress tab and the report all use it, so they can never disagree.
- Old rides count right away, through the existing index rebuild.
- No new file per profile.

**Non-Goals:**
- The cookie shop. Cookies stay as they are, and level unlocks use only new colours, so the shop can sell items later without overlapping.
- Syncing progress or comparing it between riders.
- New art. Monthly jerseys and level unlocks are colours on the existing jersey and bike recolouring.

## Decisions

### 1. Facts per ride live in the index entry
`RideFacts.of(ride) -> Dictionary` runs once per ride, inside `RideHistory._entry`. It is pure, and the result goes into the entry as `facts`:

```
{v, counted, start, end, moving_time, distance, climbed_m,
 route_id, route_name, route_finished, areas: [..],
 workout_template, workout_goal, workout_completed, ftp_test,
 night, summits, sprints_won, sprints_total}
```

- `v` is a facts version. When `RideHistory.list()` finds an entry with an older `v`, or none, it rebuilds those entries once from their files. Old indexes upgrade themselves, and future fact additions only need a higher `v`.
- `climbed_m` is the sum of positive `alt` steps, smoothed the way `Route` processes elevation, so GPS noise doesn't count. It is 0 for generated rides.
- `route_finished` and `areas` are worked out when the ride is saved, from `RouteLibrary.load_route(route_id)`. `areas` comes from the chunks between the first and last distance. They are stored, so deleting an imported route later doesn't matter. If the route can't be loaded during a rebuild, these are false and empty.
- `counted` is `ride.trainer != "simulated" or OS.is_debug_build()`, decided when the facts are made.
  - Rides from before the trainer note existed have no `trainer`. They count, because a missing note means they predate simulated tracking, not that they used it.
  - Facts are rebuilt only when their version changes, so a debug-build index copied to a release build could keep simulated rides counted. That's accepted, since profiles don't move between builds.

*Alternative: read every ride file when progress is shown.* Rejected. Ride files hold every second of samples, so Home would take seconds to open with a long history.

### 2. New notes during the ride
- `ride_screen.gd`: `Recorder.note("time_of_day", Profile.data.time_of_day)` at start. The time of day can't change once pedalling starts, so this is final. Also `Recorder.note("workout_completed", true)` on `_player.completed`.
- `free_ride_world.gd`: `Recorder.note("summits", n)` after each timed summit in `_change_climb`, and `Recorder.note("sprints", {won, total})` in `_end_sprint`.

These are plain notes, so they survive a crash and recovery like the existing ones. Rides without them simply lack those facts. Achievements that need a fact check that it is present, not just false.

### 3. `Progress` is a pure function
`Progress.of(facts: Array, today: Dictionary) -> Dictionary` returns:

```
{xp, level, next_level_xp, streak, best_streak, badges: [{route_id, name}],
 achievements: {id: earned_start}, mission: {month, stages: [{goal, opens, done}]},
 unlocked: [item ids]}
```

- `today` is passed in, never read inside, so tests can pin the date.
- The report calls it twice: once with the saved rides and once with this ride added. It shows the difference.
- Achievements, level unlocks and mission goals are tables of constants with a check function each, in `scripts/progress.gd` and `scripts/missions.gd`.
- Levels: `xp_for(L) = 500 * L * (L - 1)`, with the level capped at 20.

### 4. Missions are chosen from the year and month
- The stage goals come from `Missions.pick(year, month)`: a `RandomNumberGenerator` seeded with `hash([year, month])`, taking three different goals from the pool.
- Each goal is `{id, text, amount, measure: Callable(facts_since_open) -> float}`.
- Stages open on days 1, 8 and 15. The catch-up week starts on day 22.
- A month's result is worked out again from the facts each time, so a past month shows done or not done without being stored.
- The monthly jersey id is `jersey_month_<MM>`. Its display name adds the year of the first month it was earned, which is the earliest completed month with that number.

### 5. Locked items in `rider_items.json`
- New items get an `"unlock"` field: `"level:5"` or `"month:03"`. Items without it are free.
- My rider shows locked items with a lock and the unlock text from the item, and doesn't select them.
- `RiderLook.apply` treats a locked id like a missing one and uses the default colour for that field, but the saved look keeps the id.
- `Progress.of(...).unlocked` is the one place that knows what is unlocked. My rider and `RiderLook.apply` read it from a small cached `Progress.current()`. The cache is cleared when a ride is saved or deleted, or the profile changes.

### 6. Where it shows
- **Home:** a small line under the menu with a streak flame icon, `N weeks`, and `Mission: 2 of 3`.
- **Profile tile:** a level number in the corner of the avatar (`UI.avatar`).
- **Profile screen:** a fourth tab, Progress, next to Rider, Sound and Graphics, using `UI.band_tabs`.
- **Ride report:** a card after the cookies line, in `after_ride` mode only, listing the differences. It calls `celebrate`-style UI motion only when a level or mission completes, following "Reduce motion".

## Risks / Trade-offs

- [The index rebuild for a long history runs once on the first launch after the update and reads every ride file] → It already happens when the index is lost. Done once, then stored. Measured with 200 synthetic one-hour rides on Chianti: 1.8 s on the dev machine, once routes are cached by id in `RideFacts` (9.7 s without the cache).
- [The `hash()` of an Array could change between Godot versions, which would change past missions] → Use our own small integer mix of year and month (`year * 12 + month` through a fixed LCG) instead of `hash()`.
- [Local time: week and month edges move if the rider travels or changes time zone] → Accepted. Progress is worked out again from `start` in local time each time, so it stays consistent with what the rider sees.
- [Deleting a ride can take back a level or a colour being worn] → Handled by the rider-customisation fallback. The look is kept, so earning it again restores it.
- [Summit XP and the newer achievements can't count old rides] → Distance XP dominates (20 per km), so old histories still get most of their level.
- [Debug builds count simulated rides, so a developer's own profile gets inflated progress] → Debug only, which is intended. Facts carry `counted`, so the difference is visible.
