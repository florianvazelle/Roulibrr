# Spec Delta

## ADDED Requirements

### Requirement: Back to the previous block
The player SHALL be able to go back to the start of the previous block, with that block's target, starting a new lap. In the first block it SHALL restart that block. Recorded data SHALL be kept. It SHALL do nothing once the workout is complete or during a ramp test.

#### Scenario: Going back
- **WHEN** the rider goes back 20 seconds into the third block
- **THEN** the second block starts again from its beginning with its own target, in a new lap

#### Scenario: First block
- **WHEN** the rider goes back during the first block
- **THEN** the first block starts again

#### Scenario: Ramp test
- **WHEN** the rider goes back during a ramp test
- **THEN** the test goes on unchanged
