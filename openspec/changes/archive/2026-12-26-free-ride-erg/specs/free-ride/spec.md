# Spec Delta

## ADDED Requirements

### Requirement: ERG on a free ride
During a free ride or a real road ride on a controllable trainer, the rider SHALL be able to turn ERG on, so the trainer holds a target power whatever the road does, and off again. ERG SHALL be off at the start of every ride, including one continued after an interruption. Each time it is turned on, the target SHALL ease in from 50 % to 100 % over 6 seconds of pedalling, as in a workout.

#### Scenario: Holding power on a climb
- **WHEN** ERG holds 180 W and the road goes from 0 % to 8 %
- **THEN** the trainer keeps its 180 W target, receives no grade, and the avatar slows down

#### Scenario: Turned on while pedalling
- **WHEN** the rider pedals at 90 rpm and turns ERG on with a 180 W target
- **THEN** the trainer receives 90 W first and 180 W after 6 seconds

#### Scenario: Trainer without cadence
- **WHEN** the trainer reports power but no cadence and the rider pedals with ERG on at 180 W
- **THEN** the trainer receives 180 W after 6 seconds

#### Scenario: Next ride
- **WHEN** the rider ends a ride with ERG on and starts another free ride
- **THEN** ERG is off and the trainer follows the road

### Requirement: Starting target
When the rider turns ERG on during a free ride, the target SHALL be the average power of the last 30 recorded seconds. With less than 10 recorded seconds, or an average under 50 W, it SHALL be 60 % of FTP. It SHALL be rounded to 10 W and stay within the target limits.

#### Scenario: Riding along
- **WHEN** the rider has averaged 184 W over the last 30 seconds and turns ERG on
- **THEN** the target is 180 W

#### Scenario: Before the start
- **WHEN** a rider with an FTP of 200 W turns ERG on before the first pedal stroke
- **THEN** the target is 120 W

### Requirement: Changing the target
While ERG is on in a free ride, harder and easier SHALL change the target by 10 W, between 50 W and 1000 W. Quick repeats SHALL reach the trainer as the last target rather than one command per step.

#### Scenario: One step
- **WHEN** the target is 180 W and the rider presses + on the HUD
- **THEN** the target is 190 W and the trainer receives it

#### Scenario: Limits
- **WHEN** the target is 50 W and the rider presses −
- **THEN** the target stays 50 W

#### Scenario: Key held down
- **WHEN** the rider holds Up from 150 W to 250 W within half a second
- **THEN** the trainer receives 250 W within a second, without a command per step

### Requirement: ERG lets go when not recording
While ERG is on in a free ride and the ride is waiting to start, paused, auto-paused or finished, the trainer SHALL receive a flat road within a second and no target power. When recording starts or resumes, the same target SHALL ease in again. Leaving the ride SHALL end ERG and leave the trainer on a flat road.

#### Scenario: Paused
- **WHEN** the rider pauses a ride with ERG at 200 W
- **THEN** the trainer receives a grade of 0 % and no target power until the ride resumes

#### Scenario: Auto-pause and back
- **WHEN** the rider stops pedalling until the ride pauses by itself, then pedals again
- **THEN** the pedals are free, the ride resumes, and the trainer receives 100 W rising to 200 W over 6 seconds

#### Scenario: Leaving with ERG on
- **WHEN** the rider finishes a free ride with ERG on and goes back to the menus
- **THEN** the trainer is in simulation on a flat road

### Requirement: Back to the road grade
When the rider turns ERG off during a free ride, the trainer SHALL return to the road grade, and to the gear while virtual shifting is on, with any uphill grade rising from 0 % to its full value over 2 seconds.

#### Scenario: Turned off on a climb
- **WHEN** the rider turns ERG off while pedalling where the grade to send is 6 %
- **THEN** the grade sent is about 3 % after 1 second and 6 % after 2 seconds

## MODIFIED Requirements

### Requirement: Road grade to the trainer
During a free ride or a real road ride, the system SHALL keep the grade at the rider's position, scaled as in `trainer-control`, as the road the trainer feels, and while ERG is off SHALL send it as a simulation grade, adjusted for the gear while gears are in use. It SHALL never send a power target on these rides unless the rider has turned ERG on. While the ride is paused or finished, and when the rider leaves it, the road sent SHALL be flat.

#### Scenario: On a climb
- **WHEN** the rider pedals on a 9 % section with the default 75 % difficulty and gears off
- **THEN** the trainer receives a grade of 6.75 %

#### Scenario: Climb on gears
- **WHEN** the rider holds a gear with ERG off and the road goes from 0 % to 9 %
- **THEN** the simulation grade sent rises and no power target is sent

#### Scenario: Paused on a climb
- **WHEN** the rider pauses on a 9 % section with gears off
- **THEN** the trainer receives a grade of 0 %

#### Scenario: Leaving the ride
- **WHEN** the rider ends a free ride on a climb and goes back to the menus
- **THEN** the trainer is left on a flat road, not on the last climb
