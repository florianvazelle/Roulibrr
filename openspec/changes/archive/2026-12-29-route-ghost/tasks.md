# Tasks

## 1. Best ride and trace

- [x] 1.1 Add `scripts/route_ghost.gd` (`RouteGhost`, static functions) with `best(route_id, length)`. Verify in a new `tests/test_route_ghost.gd`, with `RideHistory.dir` under `user://tests/`: fastest of three, a ride stopped part way, a ride of another route with the same length, a length changed by 5 km, an unreadable index entry, an empty history, and the next best after a delete
- [x] 1.2 Add `trace`, `distance_at` and `time_at`. Verify by tests: the trace starts at 0 and ends at the route's length, a time between two samples interpolates, times past the end stay at the end, `time_at` undoes `distance_at`, and a stretch where the best ride stood still gives a finite time

## 2. Ghost in the world

- [x] 2.1 Point `RideHistory.dir` at a test folder in `scripts/bench.gd` and `tests/world_load_check.gd`. Verify that neither lists the rider's own rides
- [x] 2.2 In `scenes/free_ride_world.gd`, load the trace during the build (not in the demo or without a route id), run `_ghost_clock`, and drive `_rival` from the trace outside sprints, only on built chunks. Verify in `tests/world_load_check.gd` with a saved ride: ghost at the start line before the start, at the recorded distance after some seconds, still while paused, hidden far away, at the right place in a continued ride, absent in the demo, and handed to the rival and back around a sprint
- [x] 2.3 Offset the see-through rider by its own heading, and turn off its shadows. Verify with screenshots of the ghost beside the rider and ahead of it round a bend, in the far and side views
- [x] 2.4 Ride a whole short route at a steady simulated power, save it, and compare its recorded distance with the route's length. Verify it is well under 100 m off; if not, widen the limit in the code, the spec and the design
- [x] 2.5 Measure draw calls and fps on Low with the ghost in view at the benchmark's busiest spot. Verify the frame rate holds and report the draw calls to the user if they pass 150

## 3. Gap on the HUD

- [x] 3.1 Add `HudFormat.ghost_line(gap)` with its strings in all 7 languages in `assets/i18n/strings.csv`. Verify with tests in `tests/test_layout.gd` for ahead, behind and level, and that `test_language.gd` passes
- [x] 3.2 Show the line in the lap card, hidden without a best, and add it to the "Route complete." message. Verify in `tests/hud_fit_check.gd` with a wide gap ("59:59 behind your best") at 593×356 and 1280×720, and at 1152×648 in every language

## 4. Whole ride

- [x] 4.1 Run `just test` and verify every suite passes
- [x] 4.2 Ride a short route twice on the simulated trainer, harder the second time, with test folders for the history and bests. Verify the first ride has no ghost, the second passes it, and the final message gives the gap

## Workflow follow-up

- Once implemented, add a sentence about the ghost to the user guide (`content/docs.md` in the website repo), next to the one about sprints, and mention the gap in its lap card item.
- Check on a real trainer that the ghost reads clearly from the saddle before archiving.
