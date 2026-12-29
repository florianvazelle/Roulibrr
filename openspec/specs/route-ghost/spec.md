# route-ghost Specification

## Purpose

Lets the rider race their own fastest ride of a route: a see-through rider replays it on the road, and the HUD shows the time gap to it.

## Requirements

### Requirement: Best ride of a route
The best ride of a route SHALL be the active profile's saved ride of that route with the shortest moving time, among those whose recorded distance is within 100 m of the route's current length. Rides saved before this feature SHALL count.

#### Scenario: Fastest of several
- **WHEN** the history holds complete rides of a route in 52:10, 49:30 and 55:00
- **THEN** the best is the 49:30 ride

#### Scenario: Stopped part way
- **WHEN** the only saved ride of a 15 km route was finished by hand after 9 km
- **THEN** the route has no best

#### Scenario: Best ride deleted
- **WHEN** the 49:30 ride is deleted from the history and the route is ridden again
- **THEN** the best is the 52:10 ride

#### Scenario: Ride not saved
- **WHEN** the rider beats their best and discards the ride
- **THEN** the best stays as it was

#### Scenario: Route redrawn
- **WHEN** a drawn route is edited from 20 km to 25 km
- **THEN** its earlier rides no longer count

#### Scenario: Another profile
- **WHEN** a second profile rides a route only the first profile has completed
- **THEN** there is no best for the second profile

### Requirement: Ghost on the road
On a route with a best ride, the world SHALL show a see-through rider beside the rider's line, at the distance the best ride had reached after the same moving time. It SHALL pedal at the cadence recorded in that ride. It SHALL wait at the start line until the ride begins, and at the end of the route once it has arrived.

#### Scenario: Same moment of the best ride
- **WHEN** the best ride had covered 4.2 km after 10:00 and the rider has been riding for 10:00
- **THEN** the ghost is at 4.2 km

#### Scenario: Before the first pedal stroke
- **WHEN** a route with a best is loaded and the rider has not started pedalling
- **THEN** the ghost stands beside the rider at the start line

#### Scenario: Out of reach
- **WHEN** the ghost is beyond the road drawn around the rider
- **THEN** it is not drawn, and it appears again once the rider gets close enough

#### Scenario: First time on a route
- **WHEN** the rider rides a route they have never completed
- **THEN** no ghost and no gap are shown

### Requirement: Ghost only on route rides
Indoor rides without a route, workouts and the demo SHALL have no ghost.

#### Scenario: Demo
- **WHEN** the climb demo runs on a route the rider has completed
- **THEN** no ghost and no gap are shown

### Requirement: Ghost keeps ride time
The ghost SHALL move only while the ride is recording. A ride continued after an interruption SHALL find the ghost where it was at that moving time.

#### Scenario: Paused
- **WHEN** the rider pauses for 2 minutes, or the ride pauses by itself
- **THEN** the ghost stops, and the gap is the same when the ride resumes

#### Scenario: Continued after a crash
- **WHEN** the app closes 12:00 into a route ride and the ride is continued
- **THEN** the ghost is where the best ride was after 12:00

### Requirement: Gap to the best
On a route with a best, the lap card SHALL show the gap in time: the moving time the best ride took to reach the rider's position, compared with the rider's own. It SHALL say whether the rider is ahead or behind, and SHALL stay visible on climbs, in sprints and in small windows.

#### Scenario: Ahead
- **WHEN** the rider reaches 5 km after 11:48 and the best ride took 12:00 to get there
- **THEN** the lap card shows "0:12 ahead of your best"

#### Scenario: Behind
- **WHEN** the rider reaches 5 km after 13:05 and the best ride took 12:00 to get there
- **THEN** the lap card shows "1:05 behind your best"

#### Scenario: Level
- **WHEN** the gap rounds to 0 seconds
- **THEN** the lap card shows "level with your best"

#### Scenario: Smallest window
- **WHEN** a route ride with a gap is shown in an 800×480 window
- **THEN** the lap card lies inside the window and overlaps nothing

### Requirement: Final gap
When the rider reaches the end of a route with a best, the message that the route is complete SHALL also give the final gap.

#### Scenario: Faster than the best
- **WHEN** the rider completes in 48:56 a route whose best is 49:30
- **THEN** the message says the route is complete, 0:34 ahead of the best

### Requirement: One see-through rider at a time
During a sprint the ghost SHALL give way to the sprint rival, and SHALL come back at its own place after the sprint line.

#### Scenario: Sprint with a ghost beside the rider
- **WHEN** a sprint starts while the ghost is next to the rider
- **THEN** only the rival is shown until the line, the lap card still shows the gap, and the ghost then returns where the best ride was at that time
