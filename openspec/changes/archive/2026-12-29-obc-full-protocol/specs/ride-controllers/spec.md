# Spec Delta

## MODIFIED Requirements

### Requirement: OpenBikeControl buttons
The system SHALL turn OpenBikeControl button messages into the shared controller actions: Shift Up and Increase Difficulty into harder, Shift Down and Decrease Difficulty into easier, and Pause, Lap and Camera View into pause, lap and camera, each following the same rules as its keyboard key. Resume SHALL resume a paused ride and do nothing otherwise. Buttons the app has no use for and other or incomplete messages SHALL do nothing.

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
- **WHEN** the controller reports a steering angle, an emote or an unknown id
- **THEN** nothing changes in the ride

### Requirement: One action per OpenBikeControl press
One press SHALL cause at most one action, even when the controller sends several button ids for it. Holding a button, repeated or changing values while it is held, and releasing it SHALL cause nothing more, except that a new Gear Set value picks that gear and looking follows its button. A button already held when the controller connects or reconnects SHALL cause nothing until it is released and pressed again.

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

### Requirement: OpenBikeControl help on the Devices screen
While an OpenBikeControl controller is connected, its tile on the Devices screen SHALL say, in the app's language, that it can shift, pause, start laps, change the camera, skip workout blocks, switch ERG and move through the menus, and that its buttons are set up on the controller or in its app. It SHALL NOT name Zwift's buttons.

#### Scenario: Controller connected
- **WHEN** an OpenBikeControl controller is connected and the rider opens Devices
- **THEN** its tile shows the controller's name and what its buttons can do

### Requirement: Controller buttons follow the ride keys
A controller button SHALL do exactly what the ride key for the same action does at that moment, or the HUD control when the action has no key, including nothing. Outside a ride, controller buttons SHALL do nothing, except OpenBikeControl's menu buttons.

#### Scenario: Before the start
- **WHEN** the ride has not started and the rider presses A or Z
- **THEN** nothing is recorded and the ride still waits for the first pedal stroke

#### Scenario: Settings open over the ride
- **WHEN** Settings is open over the ride and the rider presses A, Z, Y, B, an arrow or a shifter
- **THEN** the ride stays paused, and no lap, gear, ERG state, block or view changes

#### Scenario: In the menus
- **WHEN** the rider presses A of a Zwift controller on the home screen
- **THEN** nothing happens

## ADDED Requirements

### Requirement: OpenBikeControl workout buttons
During a running workout, Skip Interval SHALL end the current block and Previous Interval SHALL go back one block, each on a single press. Outside a running workout both SHALL do nothing.

#### Scenario: Skipping
- **WHEN** Skip Interval is pressed once during a workout block
- **THEN** the next block starts at once, without a hold

#### Scenario: Press and release together
- **WHEN** the controller sends Skip Interval pressed and released at the same moment
- **THEN** exactly one block is skipped

#### Scenario: Free ride
- **WHEN** Skip Interval is pressed in a free ride
- **THEN** nothing changes

### Requirement: OpenBikeControl ERG buttons
Change Mode SHALL flip the ERG switch wherever the rider could flip it on the screen. In a free ride, Cruise Control pressed SHALL flip it too, and with a value of 10 or more SHALL turn ERG on at 5 W per unit, kept within the free ride's ERG limits. Cruise Control SHALL do nothing in a workout, and values 2 to 9 SHALL do nothing.

#### Scenario: Change Mode in a workout
- **WHEN** Change Mode is pressed during a workout with ERG on
- **THEN** ERG turns off and the screen says so

#### Scenario: Cruise Control at the rider's power
- **WHEN** Cruise Control is pressed in a free ride at a steady 180 W
- **THEN** ERG turns on near 180 W

#### Scenario: Cruise Control with a power
- **WHEN** the controller sends Cruise Control with value 50 in a free ride
- **THEN** ERG holds 250 W

#### Scenario: Power meter only
- **WHEN** either button is pressed with no controllable trainer
- **THEN** nothing changes

### Requirement: OpenBikeControl break button
Take a Break SHALL pause a running ride and SHALL do nothing to a ride that is paused or not started.

#### Scenario: Break
- **WHEN** Take a Break is pressed twice while riding
- **THEN** the ride is paused and stays paused

### Requirement: Direct gear choice
While virtual gears are in use, Gear Set SHALL pick the gear its value names (value 2 is gear 1), the nearest gear when out of range. Values 0 and 1 SHALL do nothing. Without virtual gears it SHALL do nothing.

#### Scenario: Picking a gear
- **WHEN** the controller sends Gear Set with value 13
- **THEN** the gear is 12

#### Scenario: Out of range
- **WHEN** the controller sends Gear Set with value 200
- **THEN** the gear is 24

#### Scenario: Next value without a release
- **WHEN** the value changes from 13 to 14
- **THEN** the gear goes from 12 to 13

### Requirement: Direct camera view
Camera View with value 1 SHALL show the next view. A value from 2 up SHALL show the view at that place in the app's list, value 2 being the first, and SHALL do nothing when there is no such view.

#### Scenario: Naming a view
- **WHEN** the controller sends Camera View with value 3
- **THEN** the Close-up view is shown

#### Scenario: No such view
- **WHEN** the controller sends Camera View with value 30
- **THEN** the view stays as it is

### Requirement: Looking around
During a ride, Look Around SHALL turn the view left or right in proportion to its value, up to 90 degrees, and Left and Right SHALL turn it fully while held. The view SHALL return to straight ahead on release, at the centre value, when the controller disconnects and when the camera view changes. While both are sent, Look Around SHALL win. Looking SHALL NOT change the ride.

#### Scenario: Half way right
- **WHEN** the controller sends Look Around with value 0xBF
- **THEN** the view turns about 45 degrees to the right

#### Scenario: Left held
- **WHEN** Left is held and then released during a ride
- **THEN** the view turns left and comes back

#### Scenario: Controller lost
- **WHEN** the controller disconnects while the view is turned
- **THEN** the view returns to straight ahead

### Requirement: OpenBikeControl screen buttons
During a ride, HUD Toggle SHALL hide or show the whole HUD, Map Toggle the route map, and Menu SHALL open Settings. A pause, a message that needs an answer or the end of the ride SHALL bring a hidden HUD back.

#### Scenario: Hidden HUD
- **WHEN** HUD Toggle is pressed twice
- **THEN** the HUD disappears, then comes back

#### Scenario: Pausing with the HUD hidden
- **WHEN** the HUD is hidden and the ride pauses
- **THEN** the HUD is shown again

#### Scenario: Ride without a map
- **WHEN** Map Toggle is pressed on a ride that has no route map
- **THEN** nothing changes

### Requirement: Screenshot button
Screenshot SHALL save a PNG of what is on the screen during a ride without interrupting it: to the pictures folder on desktop, to Downloads on Android, and as a download in a browser. The app SHALL say where it was saved, or that it failed.

#### Scenario: On desktop
- **WHEN** Screenshot is pressed during a ride on Linux
- **THEN** a PNG named with the date and time is in the pictures folder, no dialog opens and a message names the file

#### Scenario: Folder not writable
- **WHEN** the file can't be written
- **THEN** an error message says so and the ride goes on

### Requirement: Moving through the app with OpenBikeControl
Outside a ride, and while a dialog is open over one, the Up, Down, Left, Right, Select and Back buttons SHALL act like the arrow keys, Enter and Esc. Outside a ride, Home SHALL open the home screen, or act like Back where work may be unsaved. These SHALL take priority over ride actions sent for the same press. In a ride without a dialog, Up and Down SHALL be harder and easier, and Select, Back and Home SHALL do nothing.

#### Scenario: Choosing a workout
- **WHEN** the rider presses Down twice and then Select in the workout list
- **THEN** the focus moves down two rows and that row opens

#### Scenario: One button with several ids
- **WHEN** a button that sends Shift Up and Select is pressed on the home screen
- **THEN** the focused button is pressed once

#### Scenario: Home with unsaved work
- **WHEN** Home is pressed in the workout editor with unsaved changes
- **THEN** the app asks before leaving, as Back does

#### Scenario: Back during a ride
- **WHEN** Back or Home is pressed while riding with no dialog open
- **THEN** the ride goes on

#### Scenario: Settings open over the ride
- **WHEN** Menu is pressed during a ride and then Back
- **THEN** Settings opens, then closes, and the ride resumes

### Requirement: Controller vibration
The system SHALL ask a connected OpenBikeControl controller to vibrate when a shift finds no further gear, when a new workout block starts and when a workout is complete, each with its own pattern. It SHALL NOT send vibrations to a trainer.

#### Scenario: Last gear
- **WHEN** Shift Up is pressed in gear 24
- **THEN** the controller gets the warning pattern

#### Scenario: New block
- **WHEN** a workout moves to its next block
- **THEN** the controller gets the double pulse

#### Scenario: Smart bike
- **WHEN** the buttons belong to the trainer
- **THEN** no vibration is sent

### Requirement: Vibration never costs the buttons
A controller that refuses a vibration SHALL get no more of them until it connects again, with no message to the rider. One that drops soon after a vibration SHALL reconnect and get none until the app restarts.

#### Scenario: Refused
- **WHEN** the controller has no vibration support and rejects the first request
- **THEN** the rider sees no error, no further request is sent and the buttons work

#### Scenario: Dropped
- **WHEN** the controller drops within 40 seconds of a vibration it left unanswered
- **THEN** it reconnects and is not asked to vibrate again
