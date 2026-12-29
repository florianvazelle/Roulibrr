# Proposal

## Why

Riding a route again gives the rider nothing to measure against until the ride is over: climbs and sprints have bests, the whole route has none. A ghost that replays the rider's own fastest ride shows, at every moment, whether this ride is a better one.

## What Changes

- On a route the rider has already completed, a see-through rider replays their fastest saved ride of that route, second by second, from the start.
- The lap card shows how far ahead of or behind that best the rider is, in time. The end of the route gives the final gap.
- The best comes from the rides already in the history, so rides saved before this change count, and deleting a ride removes it from the running.
- During a sprint the sprint rival takes the ghost's place, so there is never more than one see-through rider on the road.

Out of scope: ghosts for single climbs or sprints, other riders' ghosts, choosing which ride to race, a best time shown on the Routes screen, and a switch to turn the ghost off.

## Capabilities

### New Capabilities
- `route-ghost`: which saved ride is the best for a route, the ghost that replays it, and the time gap to it.

### Modified Capabilities

None. The sprint rival, the ride history and the rest of the lap card keep their current requirements.

## Impact

- New `scripts/route_ghost.gd`: finds the best ride and reads its position and time.
- `scenes/free_ride_world.gd`: loads the best while the world loads, and drives the existing rival model with it outside sprints.
- `scenes/ride_screen.gd`, `scripts/hud_format.gd`, `assets/i18n/strings.csv`: the gap line, in 7 languages.
- `scripts/bench.gd`, `tests/world_load_check.gd`: must stop reading the rider's real history, or results would depend on whose computer runs them.
- No new dependency, file format, saved data or model.
