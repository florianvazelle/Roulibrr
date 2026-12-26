# Spec Delta

## MODIFIED Requirements

### Requirement: Ride state prompts
The HUD banner SHALL say "Start pedalling to begin" before the ride starts, "Paused · Start pedalling to resume" while auto-paused, and "Your power meter went quiet" whenever a trainer or power meter in use has sent power but none of them does any more (disconnected or quiet), in place of the pedalling prompts. Otherwise the banner shows its usual context.

#### Scenario: Waiting for the first stroke
- **WHEN** a workout ride screen opens and the rider has not pedalled yet
- **THEN** the banner reads "Start pedalling to begin" and there is no Start button

#### Scenario: Data stops
- **WHEN** the only power source goes quiet during a ride
- **THEN** the banner reads "Your power meter went quiet", not "Start pedalling"

#### Scenario: Trainer takes over
- **WHEN** the power meter goes quiet while the trainer still sends power
- **THEN** the ride goes on with the trainer's power and the banner keeps its usual context

#### Scenario: Back to the context
- **WHEN** the rider resumes pedalling after an auto-pause on a route
- **THEN** the banner shows the route progress again

