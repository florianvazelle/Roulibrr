# ride-keys Specification

## Purpose

Defines the keys that work during a ride, how the rider finds them, and how a page-turner remote or a touch screen does the same things.

## Requirements

### Requirement: Harder and easier keys
During a ride, Up and Page Up SHALL be the "harder" key and Down and Page Down the "easier" key, each doing the same thing: shift one gear while gears are in use; otherwise change the target power by 10 W while ERG is on in a free ride; otherwise change the simulated rider's cadence by 5 rpm with the simulated trainer; otherwise act as the HUD's trainer-side + and − (the workout intensity). A handlebar controller's + and − SHALL follow the same rule. Holding a key SHALL repeat it.

#### Scenario: Page-turner in an ERG ride
- **WHEN** the rider presses Page Down on a remote during a workout with ERG on, at intensity 0 %
- **THEN** the intensity becomes -5 %, exactly as pressing Down does

#### Scenario: Route ride with virtual shifting
- **WHEN** a real road ride runs on a controllable trainer, so gears are in use, and the rider presses Up
- **THEN** the gear goes up by one, exactly as pressing Page Up does

#### Scenario: ERG on a free ride
- **WHEN** ERG is on at 180 W in a free ride, on a real or the simulated trainer, and the rider presses Up
- **THEN** the target becomes 190 W, exactly as the HUD's + does

#### Scenario: Keys work with a button focused
- **WHEN** the rider has just clicked a HUD button and presses Down
- **THEN** the ride action runs and focus does not move between buttons

#### Scenario: Controller matches the keys
- **WHEN** a workout runs on the simulated trainer with ERG on and the rider presses + on a controller
- **THEN** the simulated cadence rises by 5 rpm, exactly as pressing Up does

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

### Requirement: Touch equivalents
Every ride key's action SHALL also have an on-screen button. On a touch screen, the HUD SHALL hide key names from its hints and hide the "?" button.

#### Scenario: Tablet
- **WHEN** a ride is shown on a touch screen
- **THEN** the hints read like "− +: your effort" with no key names, and harder/easier can be done with the HUD's − and + buttons

### Requirement: Pause and lap keys
During a ride, Space SHALL pause a recording ride and resume a paused one, and L SHALL mark a new lap while recording. No key SHALL finish the ride. Any ride key SHALL also bring back the HUD controls when they are hidden.

#### Scenario: Pausing from the keyboard
- **WHEN** the ride is recording and the rider presses Space
- **THEN** the ride pauses, and pressing Space again resumes it

#### Scenario: Marking a lap
- **WHEN** the ride is recording on lap 2 and the rider presses L
- **THEN** the lap card shows lap 3 starting at 0:00

#### Scenario: Before the start
- **WHEN** the ride has not started and the rider presses Space or L
- **THEN** nothing is recorded and the ride still waits for the first pedal stroke
