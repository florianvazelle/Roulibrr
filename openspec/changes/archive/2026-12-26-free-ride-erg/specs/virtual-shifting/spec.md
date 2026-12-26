# Spec Delta

## MODIFIED Requirements

### Requirement: When gears are in use
Virtual gears SHALL be in use whenever the Virtual shifting switch is on, a controllable trainer (a connected FTMS trainer or the simulated trainer) is in use and ERG is off: on every free ride and real road ride while its ERG switch is off, and in a workout while its ERG switch is off or during a free ride or on-feel block. They SHALL NOT be in use with a power-only source, with no trainer, while ERG is on, or while the switch is off.

#### Scenario: First free ride
- **WHEN** the app starts for the first time with an FTMS trainer connected and the rider starts a free ride
- **THEN** the HUD shows "Gear 17/24" and the trainer receives simulation grades that follow the gear

#### Scenario: Real road
- **WHEN** the rider starts a real road ride with a controllable trainer
- **THEN** gears are in use

#### Scenario: Workout with ERG on
- **WHEN** a workout block with a target runs with ERG on
- **THEN** gears are not in use and the trainer holds the block target

#### Scenario: Free ride with ERG on
- **WHEN** the rider turns ERG on during a free ride
- **THEN** gears are not in use and no gear is shown, and turning ERG off brings back the same gear

#### Scenario: Power meter only
- **WHEN** the trainer slot holds a power-only source
- **THEN** gears are not in use and no gear is shown

#### Scenario: Switch turned off
- **WHEN** the rider has turned Virtual shifting off and starts a free ride with an FTMS trainer
- **THEN** no gear is shown and the trainer receives the scaled road grade as a simulation command
