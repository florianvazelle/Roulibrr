# trainer-control Specification

## Purpose

Defines the control modes the app sends to a controllable trainer (ERG, resistance level, simulation), their limits, and the rider's grade difficulty setting.

## Requirements

### Requirement: Taking control
Before the first control command, the system SHALL request control of an FTMS trainer and start it. When the trainer refuses control or reports that control was lost, the system SHALL treat it as held by another app: keep recording live data, keep only the latest wanted command, ask for control again every 10 seconds, and on success start the trainer, send that command and tell the user control is back. Any other rejected command SHALL be reported to the user, and the ride SHALL continue.

#### Scenario: Control rejected
- **WHEN** the trainer answers a control request with a failure result
- **THEN** the user is told another app holds the trainer and live data keeps being recorded

#### Scenario: Other app lets go
- **WHEN** control was refused, ERG is set to 200 W, and 10 seconds later the trainer grants control
- **THEN** the trainer receives start and a target power of 200 W, and the user is told ERG is back

#### Scenario: Control lost during a ride
- **WHEN** the trainer's status reports control permission lost
- **THEN** the trainer is shown as held by another app and control is requested again 10 seconds later

### Requirement: ERG mode
The system SHALL set a target power on the trainer in ERG mode. When the rider starts pedalling from a standstill (cadence below 20 rpm), the sent target SHALL start at 50% and rise linearly to 100% over 6 seconds.

#### Scenario: Target power
- **WHEN** ERG is set to 225 W while the rider is pedalling
- **THEN** the trainer receives a target power of 225 W

#### Scenario: Start from standstill
- **WHEN** ERG is 200 W and the rider starts pedalling from standstill
- **THEN** the trainer receives 100 W first and 200 W after 6 seconds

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

### Requirement: Calibration without an answer
When the trainer sends no reply within 10 seconds of a calibration request, or nothing more about the calibration for 120 seconds after its last reply or status, the system SHALL end the calibration, tell the rider that the trainer didn't answer, and resume the control mode at once.

#### Scenario: Trainer never replies
- **WHEN** the rider presses Calibrate during simulation and the trainer sends no reply for 10 seconds
- **THEN** an error notification says the trainer didn't answer, and the trainer receives simulation commands again

#### Scenario: Slow spin-down
- **WHEN** the trainer accepts, reports stop pedalling 100 seconds later, and reports success 100 seconds after that
- **THEN** the rider sees "Calibration done" and no timeout message

#### Scenario: Trainer goes silent part-way
- **WHEN** the trainer accepts the calibration and then reports nothing about it for 120 seconds
- **THEN** the calibration ends with the same message and the control mode resumes

#### Scenario: Trainer drops while calibrating
- **WHEN** the trainer disconnects during a calibration
- **THEN** the rider is told it disconnected, with no calibration message after it

### Requirement: Control with separate sensors
Control commands SHALL go only to the trainer, whichever devices supply power and cadence. The ERG target SHALL be sent as set, without correcting for a difference between the power meter and the trainer. The ERG start from standstill SHALL use the live cadence from any source, and losing the cadence reading SHALL NOT lower a target already reached.

#### Scenario: ERG with a power meter
- **WHEN** ERG is 200 W, the rider has pedalled for 10 seconds, the trainer measures 200 W and the power meter 210 W
- **THEN** the trainer's target is 200 W, nothing is sent to the power meter, and live power is 210 W

#### Scenario: Cadence sensor with a trainer that sends no cadence
- **WHEN** ERG is 200 W and a cadence sensor reports 85 rpm from a standing start
- **THEN** the trainer receives 100 W first and 200 W after 6 seconds

#### Scenario: Cadence sensor fails in an interval
- **GIVEN** the trainer holds a 200 W target and only the cadence sensor supplies cadence
- **WHEN** the cadence sensor goes quiet
- **THEN** the target stays 200 W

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
