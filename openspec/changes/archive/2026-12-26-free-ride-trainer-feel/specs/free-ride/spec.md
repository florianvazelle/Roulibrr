# Spec Delta

## MODIFIED Requirements

### Requirement: Road grade to the trainer
During a free ride or a real road ride, the system SHALL keep the grade at the rider's position, scaled as in `trainer-control`, as the road the trainer feels, and SHALL send it as a simulation grade, adjusted for the gear while gears are in use. It SHALL never send a power target on these rides. While the ride is paused or finished, and when the rider leaves it, the road sent SHALL be flat.

#### Scenario: On a climb
- **WHEN** the rider pedals on a 9 % section with the default 75 % difficulty and gears off
- **THEN** the trainer receives a grade of 6.75 %

#### Scenario: Climb on gears
- **WHEN** the rider holds a gear and the road goes from 0 % to 9 %
- **THEN** the simulation grade sent rises and no power target is sent

#### Scenario: Paused on a climb
- **WHEN** the rider pauses on a 9 % section with gears off
- **THEN** the trainer receives a grade of 0 %

#### Scenario: Leaving the ride
- **WHEN** the rider ends a free ride on a climb and goes back to the menus
- **THEN** the trainer is left on a flat road, not on the last climb
