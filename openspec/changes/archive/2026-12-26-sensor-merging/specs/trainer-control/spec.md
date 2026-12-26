# Spec Delta

## ADDED Requirements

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
