# Spec Delta

## ADDED Requirements

### Requirement: Freewheeling
In simulation mode, while the rider is not pedalling, the system SHALL send any uphill grade as 0 % and pass descents through. Not pedalling means cadence under 10 rpm with power under 40 W, or power under 5 W when there is no cadence reading. Once the rider pedals, the uphill grade SHALL rise linearly back to its full value over 2 seconds.

#### Scenario: Stopping on a climb
- **WHEN** the trainer holds a 6 % grade and the rider stops pedalling
- **THEN** the trainer receives a grade of 0 %

#### Scenario: Pedalling again
- **WHEN** the rider starts pedalling again where the full grade is 6 %
- **THEN** the grade sent is about 3 % after 1 second and 6 % after 2 seconds

#### Scenario: Coasting downhill
- **WHEN** the grade to send is -3 % and the rider stops pedalling
- **THEN** the trainer keeps receiving -3 %

#### Scenario: Flywheel spinning down
- **WHEN** cadence is 0 and the trainer still reports 25 W
- **THEN** the rider counts as not pedalling

### Requirement: Simulation send rate
During a ride in the 3D world, the system SHALL send the simulation command once a second, whether or not it changed. After a gear shift, or while the grade eases out or back in around a stop in pedalling, it SHALL send within 250 ms, and never more than four times a second. A change of control mode SHALL be sent at once.

#### Scenario: Steady road
- **WHEN** a rider holds the same grade, gear and speed for 10 seconds
- **THEN** the trainer receives about 10 simulation commands

#### Scenario: Quick shifts
- **WHEN** the rider shifts five times within 200 ms
- **THEN** the trainer receives the last gear's command within 250 ms, without one command per shift

#### Scenario: Outside a ride
- **WHEN** the rider is in the menus with a trainer connected
- **THEN** no command is repeated every second

### Requirement: Repeated rejection
When a trainer rejects the same kind of command several times in a row, the system SHALL tell the user once, and again only after that kind of command has succeeded in between.

#### Scenario: Trainer without simulation
- **WHEN** a trainer rejects every simulation command during a ride
- **THEN** the user is told once and the ride continues

## MODIFIED Requirements

### Requirement: Simulation mode and grade difficulty
In simulation mode the system SHALL send grade, wind speed, rolling resistance (0.004) and wind resistance (0.20 kg/m). The road grade SHALL be multiplied by the grade difficulty (0–100%, default 75%), halved downhill, multiplied by rider plus bike weight over the trainer mass when one is set (40–150 kg, default unset), then clamped to ± the max grade (5–20%, default 15%). Gears and freewheeling apply to the result. The three settings SHALL be stored on the device.

#### Scenario: Default difficulty
- **WHEN** the rider pedals on a road grade of 8% with the default difficulty, gears off and no trainer mass set
- **THEN** the trainer receives a grade of 6%

#### Scenario: Descent
- **WHEN** the road grade is -8% with the default difficulty, gears off and no trainer mass set
- **THEN** the trainer receives a grade of -3%

#### Scenario: Very steep road
- **WHEN** the rider pedals on a road grade of 30% with difficulty 100%, gears off and the default max grade
- **THEN** the trainer receives a grade of 15%

#### Scenario: Heavier rider than the trainer assumes
- **WHEN** the rider pedals on a road grade of 6% with difficulty 100%, gears off, the rider plus bike weigh 90 kg and the trainer mass is 75 kg
- **THEN** the trainer receives a grade of 7.2%

#### Scenario: Lower max grade
- **WHEN** the rider pedals with the max grade at 12% on a road grade of 18% with difficulty 100%, gears off and no trainer mass set
- **THEN** the trainer receives a grade of 12%

#### Scenario: Settings from an older build
- **WHEN** the settings file holds a grade difficulty of 50% and a max grade of 20%
- **THEN** both values are kept
