# Design

## Context

- A saved ride (`RideHistory`, one JSON file each) already holds everything a ghost needs: one sample per recorded second with cumulative `distance`, `cadence` and `power`, plus `route_id`. Nothing is sampled while paused, so the sample index is the moving time.
- The history index has `distance` and `moving_time` for each ride but not `route_id`.
- `FreeRideWorld` has a see-through second rider, `_rival`, placed at `_rival_distance` and animated at `_rival_speed`, and hidden outside sprints.
- The rider model has 27 surfaces, so each one in view costs about 27 draw calls. Low is already at about 130–150 of its 150 budget.
- A ride finishes by itself at the end of the route, so a complete ride's `moving_time` is its route time.

## Goals / Non-Goals

**Goals:**
- Reuse the saved rides and the rival model: no new stored data, no third rider in the scene.
- Keep choosing the best and reading its trace as pure functions, testable in `run_tests.gd`.

**Non-Goals:**
- Replaying the best ride's look, bike or posture.
- Tenths of a second: samples are one second apart.

## Decisions

**Find the best in the history, when the world loads.** `RouteGhost.best(route_id, length)` keeps the index entries within 100 m of the route's length, sorts them by `moving_time`, and loads files in that order until one has the right `route_id`. Usually that reads one file, behind the loading cover. Unreadable entries have no `distance` and are skipped.
- Alternative: a `ghosts/` folder with the best trace per route. Rejected: it duplicates data, starts empty for existing riders, and goes stale when a ride is deleted.
- Alternative: add `route_id` to the index. Rejected: old entries would need a migration, to save a few file reads at most.

**Within 100 m, then stretched to fit.** Recorded distance sums one speed a second, while the world adds up every frame, so the two differ slightly. `RouteGhost.trace(ride, length)` returns the cumulative distances with a 0 in front (index = seconds), scaled so the last one is exactly the route's length. The ghost then reaches the line at its real time. The length test also rejects rides stopped early, routes redrawn to another length, and debug fast-move rides, whose recorded distance falls far short.

**Two lookups on the trace.** `distance_at(trace, seconds)` interpolates between two samples and places the ghost. `time_at(trace, distance)` finds the sample with `bsearch`, interpolates, and gives the gap: `time_at(rider's distance) − clock`, positive when ahead.

**The clock.** `_ghost_clock` starts at the number of samples already recorded (0 for a new ride) and grows by `delta` while `RECORDING`, as `_sprint_clock` does. That covers pauses and continued rides with no extra code.

**One model for both roles.** Outside a sprint, the world sets `_rival_distance` and `_rival_speed` from the trace and shows `_rival`. `_start_sprint` already takes over those variables and `_end_sprint` gives them back. `_animate` uses the recorded cadence and power for the ghost instead of the rival's 150 % FTP. The ghost shows only when the road chunk under it is built, so it never floats over missing ground.
- Alternative: a second see-through rider. Rejected: 27 more draw calls, and two identical riders side by side are confusing.

**Side offset from its own heading.** `_place` shifts the rival by 1 m using the rider's direction. That is fine a few metres away in a sprint, but wrong round a bend, so it will use the direction at `_rival_distance`.

**The gap goes in the lap card.** Under the route map, wrapped to two lines, filled by `HudFormat.ghost_line(gap)`: one more line under the distance left makes the card too tall for an 800×480 window. The route banner was the other candidate, but climbs replace its text. The finish message reuses the same line after "Route complete.". In small windows the line uses the 13 px size the other secondary HUD text has there.

**See-through copies ignore the vertex colour.** The rider model's vertex alpha is the pipeline's wind weight, 0 on a rider, so a see-through copy that uses it is invisible. The sprint rival had this fault too, and is visible again.

**No ghost in the demo.** The world skips the search when `Demo.active`, or when `selected_id` is empty (a GPX opened by the benchmark). Generated roads return before the route-only code.

**Tests and the benchmark use their own history.** `bench.gd` and `world_load_check.gd` ride real route ids with `Demo.active = false`, so they would pick up the rider's own rides. Both must point `RideHistory.dir` at `user://tests/...`.

## Risks / Trade-offs

- [The ghost adds 27 draw calls while in view] → Measured on Low with the ghost in view for the whole benchmark: 145 at the busiest spot (118 without), inside the 150 budget, and 115 fps instead of 120. Its shadows are off, which would add more on Medium and High.
- [Rides on the simulated trainer count, so a pretend 400 W ride can become an unbeatable ghost] → Same rule as climb and sprint bests. Deleting that ride from the history fixes it.
- [A drawn route edited to a different road of nearly the same length keeps its old bests] → The ghost still follows the new road by distance. Accepted as rare.
- [A ride stopped by hand in the last 100 m counts as complete] → It gains a few seconds at most. Accepted.
- [The recording drifts from the world's distance] → Measured on two whole 1.5 km simulated rides: 3–5 m short. At most about one second of riding is lost at the end, so 100 m is ample.
