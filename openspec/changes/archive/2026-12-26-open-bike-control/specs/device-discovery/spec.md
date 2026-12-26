# Spec Delta

## MODIFIED Requirements

### Requirement: Slot chosen from services
Once a picked device's services are read, it SHALL go into the first slot that matches: trainer for Fitness Machine, power meter for Cycling Power, heart rate strap for Heart Rate, speed and cadence sensor for Cycling Speed and Cadence, ride controller for Zwift or OpenBikeControl. If that slot already holds a device, that one SHALL be disconnected; other slots SHALL stay connected. A device with none of these services SHALL be disconnected and the rider told what it is not.

#### Scenario: Add a power meter to a trainer
- **GIVEN** a KICKR is connected as the trainer
- **WHEN** the rider taps an Assioma power meter in the list
- **THEN** the Assioma becomes the power meter and the KICKR stays the trainer

#### Scenario: Replace a trainer
- **GIVEN** a KICKR is connected as the trainer
- **WHEN** the rider taps another FTMS trainer in the list
- **THEN** the KICKR is disconnected and the new one becomes the trainer

#### Scenario: Replace a power meter
- **GIVEN** an Assioma is connected as the power meter
- **WHEN** the rider picks another power meter
- **THEN** the Assioma is disconnected and the new one takes its slot

#### Scenario: Trainer that advertises only power
- **WHEN** the rider picks a device listed as a power meter whose services turn out to include Fitness Machine
- **THEN** it connects as the trainer and the picker closes

#### Scenario: Replace a controller
- **GIVEN** a Zwift Click is connected as the ride controller
- **WHEN** the rider taps an OpenBikeControl controller in the list
- **THEN** the Click is disconnected and the OpenBikeControl controller takes its slot

#### Scenario: Smart bike listed as a controller
- **WHEN** the rider picks a device listed as a controller whose services turn out to include Fitness Machine beside OpenBikeControl
- **THEN** it connects as the trainer and the controller slot is left as it was

#### Scenario: Unknown device refused
- **WHEN** "Show all devices" is on and the rider taps a speaker with none of the app's services
- **THEN** it is disconnected and the rider is told it is not a trainer, sensor or controller
