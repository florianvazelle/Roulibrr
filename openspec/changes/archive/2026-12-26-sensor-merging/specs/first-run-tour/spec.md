# Spec Delta

## MODIFIED Requirements

### Requirement: Devices step
After step 1, the tour SHALL open Devices as step 2 unless a trainer or power meter is connected. A remembered one that is not connected (off or out of range) SHALL still show the step. During the tour Devices SHALL show "Step 2 of 3" and a "Next" main action that continues the tour; Back and Esc SHALL return to step 1.

#### Scenario: No trainer yet
- **GIVEN** no trainer or power meter is connected, even if one is remembered from an earlier ride
- **WHEN** the rider finishes step 1
- **THEN** Devices opens with "Step 2 of 3" and "Next"

#### Scenario: Trainer known
- **GIVEN** a trainer is connected (the simulated trainer chosen this session counts), or a power meter
- **WHEN** the rider finishes step 1
- **THEN** Devices is skipped
