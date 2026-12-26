# Spec Delta

## MODIFIED Requirements

### Requirement: Button actions
Shift-up and shift-down buttons SHALL shift virtual gears when gears are in use, and otherwise act as + and −. Up/Y buttons SHALL act as + and down/B buttons as −. + and − SHALL do what the HUD's own − and + do in that ride: the gear while gears are in use, the target power while ERG is on in a free ride, the workout intensity in a workout with ERG on, or the simulated trainer's cadence.

#### Scenario: Click in an ERG ride
- **WHEN** the rider presses + on a Click during a free ride with ERG on at 180 W
- **THEN** the target becomes 190 W, and shift-up does the same

#### Scenario: Click in a workout
- **WHEN** the rider presses − on a Click during a workout with ERG on
- **THEN** the workout intensity drops by 5 %

#### Scenario: Click in a workout with ERG off
- **WHEN** the rider presses − on a Click during a workout with ERG off
- **THEN** the gear goes down by one
