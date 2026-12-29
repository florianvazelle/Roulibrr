# Spec Delta

## MODIFIED Requirements

### Requirement: Key list
During a ride, pressing "?" or the HUD's "?" button SHALL open a card listing every ride key with what it does in plain words, closed by Esc, "?" again or its Close button. The list SHALL be built from the same table the key handling uses, so a key cannot be handled without being listed. While a Zwift controller is connected, the pause, lap and camera rows SHALL also show the button that does the same, if that controller has one.

#### Scenario: Opening the list
- **WHEN** the rider presses "?" during a ride
- **THEN** a card lists Up / Page Up, Down / Page Down, Space, L, V and "?" with their actions, and the ride keeps recording

#### Scenario: Controller connected
- **WHEN** a Zwift Ride is connected and the rider opens the list
- **THEN** the pause row also shows A, the lap row Z, and the camera row a left arrow

#### Scenario: Left Play connected
- **WHEN** a left Zwift Play that has reported its half is connected and the rider opens the list
- **THEN** the pause row shows a right arrow, the camera row a left arrow, and the lap row no button

#### Scenario: Plain Click connected
- **WHEN** a Zwift Click is connected and the rider opens the list
- **THEN** it shows only keys

#### Scenario: No controller
- **WHEN** no controller is connected and the rider opens the list
- **THEN** it shows only keys

#### Scenario: Smallest window
- **WHEN** the list opens in an 800×480 window with a controller connected, in any of the app's languages
- **THEN** the whole card lies inside the window
