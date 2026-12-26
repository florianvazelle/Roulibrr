# Spec Delta

## ADDED Requirements

### Requirement: Tacx trainers without FTMS
The list SHALL say, for each Tacx model controlled through Tacx's own Bluetooth protocol, that it uses that protocol, that nobody has confirmed it yet, and that calibration is done in the Tacx app. These models SHALL be "Should work" until confirmed on real hardware. A Tacx model whose resistance is set by hand SHALL stay "Power only".

#### Scenario: Vortex
- **WHEN** the user opens the note of the Vortex Smart
- **THEN** it doesn't promise FTMS, and says that ERG and simulation should work but are unconfirmed

#### Scenario: Satori
- **WHEN** the user searches "satori"
- **THEN** the Satori Smart is listed as "Power only"
