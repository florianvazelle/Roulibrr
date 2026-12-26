# Spec Delta

## MODIFIED Requirements

### Requirement: Key list
During a ride, pressing "?" or the HUD's "?" button SHALL open a card listing every ride key with what it does in plain words, closed by Esc, "?" again or its Close button. The list SHALL be built from the same table the key handling uses, so a key cannot be handled without being listed. While a Zwift controller is connected, the pause, lap and camera rows SHALL also show the controller buttons that do the same.

#### Scenario: Opening the list
- **WHEN** the rider presses "?" during a ride
- **THEN** a card lists Up / Page Up, Down / Page Down, Space, L, V and "?" with their actions, and the ride keeps recording

#### Scenario: Controller connected
- **WHEN** a Zwift controller is connected and the rider opens the list
- **THEN** the pause row also shows A and a right arrow, the lap row Z, and the camera row a left arrow

#### Scenario: No controller
- **WHEN** no controller is connected and the rider opens the list
- **THEN** it shows only keys

#### Scenario: Smallest window
- **WHEN** the list opens in an 800×480 window with a controller connected, in any of the app's languages
- **THEN** the whole card lies inside the window
