# ride-controllers Specification

## Purpose

Lets the rider pair a Bluetooth ride controller (Zwift Click, Click v2, Ride or Play) and use its buttons to shift and to change the ride's targets without touching the screen.

## Requirements

### Requirement: Pairing a controller
The devices screen SHALL offer a ride controller slot beside the trainer and heart rate strap. Scanning for it SHALL find devices advertising the Zwift controller service or the OpenBikeControl service, on desktop, Android and the web, connect the one the user picks, remember it like the other devices, and show it as connected. A device with neither service SHALL be refused with a message.

#### Scenario: Pairing a Zwift Click
- **WHEN** the user presses Connect on the controller card and picks a Zwift Click
- **THEN** the card shows the Click as connected, and Reconnect is offered for it in a later session

#### Scenario: Pairing an OpenBikeControl controller
- **WHEN** a search runs near a controller advertising the OpenBikeControl service and the user picks it
- **THEN** the controller card shows it as connected by its own name, and Reconnect is offered for it in a later session

#### Scenario: Not a controller
- **WHEN** the device picked for the controller slot exposes neither the Zwift controller service nor the OpenBikeControl service
- **THEN** the user is told it is not a ride controller and it is disconnected

### Requirement: Controller handshake
After connecting, the system SHALL subscribe to the controller's notifications and write the "RideOn" handshake to it, without any Zwift account or online service. When the controller answers as a Click v2, the system SHALL also send the Click v2 start command.

#### Scenario: Handshake on connect
- **WHEN** a controller connects
- **THEN** the bytes "RideOn" are written to its command characteristic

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

### Requirement: Controller drops
A controller that disconnects SHALL be reported to the user and SHALL NOT stop or change the ride.

#### Scenario: Battery dies mid-ride
- **WHEN** the controller disconnects while a ride is recording
- **THEN** the recording continues and the user is told the controller disconnected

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

### Requirement: OpenBikeControl buttons
The system SHALL turn OpenBikeControl button messages into the shared controller actions: Shift Up and Increase Difficulty into harder, Shift Down and Decrease Difficulty into easier, and Pause, Lap and Camera View into pause, lap and camera, each following the same rules as its keyboard key. Resume SHALL resume a paused ride and do nothing otherwise. Other button ids and other or incomplete messages SHALL do nothing.

#### Scenario: Shift up
- **WHEN** gears are in use and the controller reports Shift Up pressed
- **THEN** the gear goes up by one

#### Scenario: Resume while riding
- **WHEN** the controller reports Resume pressed while the ride is recording
- **THEN** the ride keeps recording

#### Scenario: Resume while paused
- **WHEN** the controller reports Resume pressed while the ride is paused
- **THEN** the ride resumes

#### Scenario: Unsupported button
- **WHEN** the controller reports Skip Interval, a steering angle or an unknown id
- **THEN** nothing changes in the ride

### Requirement: One action per OpenBikeControl press
One press SHALL cause at most one action, even when the controller sends several button ids for it. Holding a button, repeated or changing values while it is held, and releasing it SHALL cause nothing more. A button already held when the controller connects or reconnects SHALL cause nothing until it is released and pressed again.

#### Scenario: One button with several ids
- **WHEN** one message reports Shift Up, Increase Difficulty and Select pressed together
- **THEN** exactly one harder action happens

#### Scenario: Button held down
- **WHEN** Shift Up is reported pressed three times and then released
- **THEN** exactly one harder action happens

#### Scenario: Second button while one is held
- **WHEN** Lap is pressed while Shift Up is still held
- **THEN** one lap action happens

#### Scenario: Held at connection
- **WHEN** a controller reports Pause pressed as its current state right after connecting, then reports it released, then pressed two seconds later
- **THEN** exactly one pause action happens, on the second press

### Requirement: Buttons on a trainer
A trainer that also offers the OpenBikeControl service SHALL take the trainer slot and be controlled like any other, and its buttons SHALL follow the same rules as those of an OpenBikeControl controller. A separate ride controller SHALL still be usable beside it.

#### Scenario: Smart bike with buttons
- **WHEN** a Stages SB200 is connected as the trainer and the rider presses its Shift Up button in a ride with gears
- **THEN** the gear goes up by one and the trainer gets the new resistance

#### Scenario: Beside a controller
- **WHEN** the smart bike is the trainer and the rider also connects a Zwift Click
- **THEN** the buttons of both act

### Requirement: Buttons never cost trainer control
If a trainer refuses the button notifications or the app information, the rider SHALL be told and trainer control SHALL go on. A trainer that drops soon after connecting SHALL reconnect without its buttons, so that they can't make it drop each time.

#### Scenario: Buttons refused
- **WHEN** the trainer rejects the button notifications or the app information
- **THEN** an error message is shown, and ERG and simulation work

#### Scenario: Buttons unanswered
- **WHEN** the trainer drops 10 seconds after connecting because it left the app information unanswered
- **THEN** it reconnects and is controlled without its buttons

### Requirement: App information for OpenBikeControl
After connecting to an OpenBikeControl controller or a trainer that offers the service, the system SHALL send it the app's name, the app's version and the button ids the app uses. It SHALL NOT send anything about the rider or their devices. A controller that refuses this information SHALL still have working buttons.

#### Scenario: Information sent
- **WHEN** an OpenBikeControl controller connects
- **THEN** it receives "roulibrr", the app version and the ids of the supported buttons, and nothing else

#### Scenario: Information refused
- **WHEN** the controller rejects that message
- **THEN** its buttons still act in the ride

### Requirement: OpenBikeControl help on the Devices screen
While an OpenBikeControl controller is connected, its tile on the Devices screen SHALL say, in the app's language, that it can shift, pause, start laps and change the camera, and that its buttons are set up on the controller or in its app. It SHALL NOT name Zwift's buttons.

#### Scenario: Controller connected
- **WHEN** an OpenBikeControl controller is connected and the rider opens Devices
- **THEN** its tile shows the controller's name and what its buttons can do
