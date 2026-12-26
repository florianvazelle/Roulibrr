# Spec Delta

## ADDED Requirements

### Requirement: Controlling a Tacx FE-C trainer
On a Tacx FE-C trainer, ERG targets and simulation commands SHALL carry the same target, grade, wind, rolling resistance and wind resistance as on an FTMS trainer. The system SHALL send without requesting control first, at most 4 messages a second, and always the latest value.

#### Scenario: ERG
- **WHEN** ERG is set to 225 W while the rider is pedalling
- **THEN** the trainer receives a target power of 225 W

#### Scenario: Road grade
- **WHEN** the grade to send is 4 %
- **THEN** the trainer receives a grade of 4 %, rolling resistance 0.004 and, before the first grade, wind resistance 0.20 kg/m

#### Scenario: Quick shifts
- **WHEN** the rider shifts five times within 200 ms
- **THEN** the trainer receives the last gear's grade, and no more than 4 messages in any second

#### Scenario: ERG replaces the road
- **WHEN** ERG turns on while a grade is still waiting to be sent
- **THEN** the trainer receives the target and not that grade

### Requirement: Commands repeated to a Tacx FE-C trainer
While a Tacx FE-C trainer is connected and nothing else is waiting to be sent, the system SHALL send its current target power or grade again about every 2 seconds, so a lost message is made up for. FTMS trainers SHALL NOT get these repeats.

#### Scenario: Lost release
- **WHEN** a free ride's ERG is paused and the message that sets a flat road is lost
- **THEN** the trainer receives the flat road again about 2 seconds later

#### Scenario: Steady target
- **WHEN** an ERG target stays at 200 W
- **THEN** the trainer receives 200 W again about every 2 seconds

#### Scenario: After ERG
- **WHEN** ERG has been turned off
- **THEN** only the grade is repeated, and no target power

### Requirement: Weight sent to a Tacx FE-C trainer
The system SHALL tell a Tacx FE-C trainer the weight to simulate: the trainer mass setting when set, else rider plus bike weight. It SHALL send it after connecting, when it changes, and when the trainer asks, at most every 10 seconds.

#### Scenario: After connecting
- **WHEN** a Tacx FE-C trainer connects, the rider plus bike weigh 85 kg and no trainer mass is set
- **THEN** the trainer receives a total weight of 85 kg

#### Scenario: Trainer keeps asking
- **WHEN** the trainer asks for the weight in every message for 25 seconds after connecting
- **THEN** it receives the weight 3 times

## MODIFIED Requirements

### Requirement: Spin-down calibration
For a connected FTMS trainer, the trainer details SHALL offer Calibrate, which asks for a spin-down. The system SHALL tell the rider the speed to reach, then to stop pedalling, then the result, from the trainer's replies, and control modes SHALL resume afterwards. A trainer that refuses it SHALL be reported as not supporting it. For a Tacx FE-C trainer, the details SHALL say to calibrate in the maker's app instead.

#### Scenario: Successful spin-down
- **WHEN** the user presses Calibrate and the trainer accepts with a target of 32–36 km/h, then reports stop pedalling, then success
- **THEN** the user sees "Speed up to 32–36 km/h", then "Stop pedalling", then "Calibration done"

#### Scenario: Trainer without spin-down
- **WHEN** the user presses Calibrate and the trainer answers that the operation is not supported
- **THEN** the user is told this trainer can't be calibrated from the app and to use its maker's app

#### Scenario: Not offered without a trainer
- **WHEN** the trainer slot holds a power meter, the simulated trainer, or nothing
- **THEN** Calibrate is not shown

#### Scenario: Tacx FE-C trainer
- **WHEN** the trainer details are open with a Tacx FE-C trainer connected
- **THEN** there is no Calibrate button and the text says to use the maker's app
