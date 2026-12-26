# Spec Delta

## MODIFIED Requirements

### Requirement: Debug view contents
The debug view SHALL show whether virtual shifting is on and, when it is off, why (no controllable trainer, ERG on, or the switch off); while gears are in use, the gear; and the last resistance command sent to the trainer, its control mode and the road grade. It SHALL replace the panel that only debug builds showed.

#### Scenario: Gears in use
- **WHEN** the rider rides a free ride in gear 12 on an FTMS trainer with the debug view shown
- **THEN** it reads that virtual shifting is on, gear 12/24, and the last simulation grade sent

#### Scenario: ERG on
- **WHEN** a workout block runs with ERG on and the debug view is shown
- **THEN** it reads that virtual shifting is off because ERG is on, and the last ERG target sent

#### Scenario: No trainer
- **WHEN** only a power meter is connected and the debug view is shown
- **THEN** it reads that virtual shifting is off because no controllable trainer is connected
