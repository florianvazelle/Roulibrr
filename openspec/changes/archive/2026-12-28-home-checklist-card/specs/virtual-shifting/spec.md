# Spec Delta

## MODIFIED Requirements

### Requirement: Virtual shifting on the home screen
While the Virtual shifting switch is on and a controllable trainer is connected, the trainer's row in the home screen's checklist card SHALL show a cassette icon, in small and large windows alike, with "Virtual shifting" in the devices button's tooltip. With the switch off, no controllable trainer, or a power-only source, the card SHALL NOT show it.

#### Scenario: Trainer connected
- **WHEN** an FTMS trainer is connected and the switch is on
- **THEN** the trainer's row on the home screen shows the cassette icon, in an 800×480 window too

#### Scenario: Power meter only
- **WHEN** only a power meter is connected
- **THEN** the card shows no cassette icon

#### Scenario: Switch off
- **WHEN** the rider turns the switch off on the Devices screen and returns home
- **THEN** the card no longer shows the cassette icon
