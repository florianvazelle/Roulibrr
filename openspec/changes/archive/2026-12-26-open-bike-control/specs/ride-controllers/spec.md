# Spec Delta

## MODIFIED Requirements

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

## ADDED Requirements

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
