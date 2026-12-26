# Spec Delta

## ADDED Requirements

### Requirement: Pause, lap and camera buttons
During a ride, on controllers that have them, A and the right arrow SHALL pause or resume the ride, Z SHALL start a new lap, and the left arrow SHALL show the next camera view. The mapping SHALL be the same for Click v2, Play and Ride.

#### Scenario: Pausing from a Ride
- **WHEN** the ride is recording and the rider presses A on a Zwift Ride
- **THEN** the ride pauses, and pressing A again resumes it

#### Scenario: Lap from the right Play
- **WHEN** the ride is recording on lap 2 and the rider presses Z on the right Zwift Play
- **THEN** lap 3 starts

#### Scenario: Camera from the left Play
- **WHEN** the rider presses the left arrow on the left Zwift Play during a ride
- **THEN** the next camera view is shown

#### Scenario: Button held
- **WHEN** the rider holds A for three seconds
- **THEN** the ride pauses once and stays paused

### Requirement: Minus on a Click v2
On a controller that answers the handshake as a Click v2, the − button, which arrives as the Ride's left shift-up, SHALL make it easier. On a Zwift Ride, the left shift-up button SHALL make it harder.

#### Scenario: Click v2
- **WHEN** gears are in use and the rider presses − on a Click v2
- **THEN** the gear goes down by one

#### Scenario: Zwift Ride
- **WHEN** gears are in use and the rider presses the left shift-up button on a Zwift Ride
- **THEN** the gear goes up by one

### Requirement: Controller buttons follow the ride keys
A controller button SHALL do exactly what the ride key for the same action does at that moment, including nothing. Outside a ride, controller buttons SHALL do nothing.

#### Scenario: Before the start
- **WHEN** the ride has not started and the rider presses A or Z
- **THEN** nothing is recorded and the ride still waits for the first pedal stroke

#### Scenario: Settings open over the ride
- **WHEN** Settings is open over the ride and the rider presses A, Z or a shifter
- **THEN** the ride stays paused, and no lap, gear or view changes

#### Scenario: In the menus
- **WHEN** the rider presses A on the home screen
- **THEN** nothing happens

### Requirement: Controller help on the Devices screen
The Devices screen SHALL say in the controller's tile, while one is connected, what its buttons do, in the app's language.

#### Scenario: Controller connected
- **WHEN** a Zwift Ride is connected and the rider opens Devices
- **THEN** the controller tile says which buttons shift, pause, start a lap and change the camera

## MODIFIED Requirements

### Requirement: Button decoding
The system SHALL decode Zwift Click (+ and −), Zwift Ride (button bit map) and Zwift Play (per-side buttons) notifications into button presses, and SHALL act once per press: a button held down across several notifications counts once, and releasing it does nothing.

#### Scenario: Click plus pressed and held
- **WHEN** a Click sends two notifications with + pressed, then one with nothing pressed
- **THEN** exactly one shift-up press is reported

#### Scenario: Ride shifter
- **WHEN** a Zwift Ride reports its right shift-down button pressed
- **THEN** a shift-down press is reported

#### Scenario: Second button while one is held
- **WHEN** the rider holds Up on a Zwift Ride and then presses its right shift-up button
- **THEN** two harder presses are reported, one for each button
