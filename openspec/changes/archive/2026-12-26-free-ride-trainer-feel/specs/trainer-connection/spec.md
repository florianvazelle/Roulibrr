# Spec Delta

## MODIFIED Requirements

### Requirement: Simulated trainer
The system SHALL offer a simulated trainer with the same capabilities as a controllable trainer. Its effort SHALL be the pretend rider's cadence (0–150 rpm, 0 meaning not pedalling), changed in 5 rpm steps by the HUD's effort − and + buttons and by the harder and easier keys when gears are not in use. While pedalling it SHALL report the power the scaled road needs at the speed that cadence gives in the gear in use (the starting gear while gears are not in use), or the ERG target in ERG.

#### Scenario: Riding without hardware
- **WHEN** the user selects the simulated trainer, starts a free ride and presses effort + 18 times
- **THEN** live cadence is 90 rpm, live power is what the road needs in that gear at 90 rpm, and a ride can be recorded

#### Scenario: Harder gear on the simulated trainer
- **WHEN** the simulated rider pedals at 90 rpm on the flat and shifts from gear 12 to gear 13
- **THEN** live power rises and cadence stays 90 rpm

#### Scenario: Page-turner on the simulated trainer
- **WHEN** a workout runs on the simulated trainer with ERG on and the user presses Page Up 5 times
- **THEN** the simulated cadence rises by 25 rpm

#### Scenario: ERG on the simulated trainer
- **WHEN** a workout runs with ERG on at 200 W and the simulated rider pedals at 70 rpm
- **THEN** live power is 200 W and cadence 70 rpm
