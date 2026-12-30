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
After connecting, the system SHALL subscribe to the controller's notifications and write the "RideOn" handshake to it, without any Zwift account or online service. When a Click v2 (a "Zwift Click" with the Zwift Ride's service) answers with "RideOn", whatever follows it, the system SHALL also send the Click v2 start command.

#### Scenario: Handshake on connect
- **WHEN** a controller connects
- **THEN** the bytes "RideOn" are written to its command characteristic

#### Scenario: Click v2 with a bare answer
- **WHEN** a Click v2 answers "RideOn" with nothing after it
- **THEN** the start command is sent and − makes it easier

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
Shift-up and shift-down buttons SHALL shift virtual gears when gears are in use, and otherwise act as + and −. Up SHALL act as +. Down on a Zwift Ride or Click v2 and B on a right Play SHALL act as −. The side button of a Play SHALL act as + on the right half and − on the left. + and − SHALL do what the HUD's own − and + do in that ride: the gear while gears are in use, the target power while ERG is on in a free ride, the workout intensity in a workout with ERG on, or the simulated trainer's cadence.

#### Scenario: Click in an ERG ride
- **WHEN** the rider presses + on a Click during a free ride with ERG on at 180 W
- **THEN** the target becomes 190 W, and shift-up does the same

#### Scenario: Click in a workout
- **WHEN** the rider presses − on a Click during a workout with ERG on
- **THEN** the workout intensity drops by 5 %

#### Scenario: Click in a workout with ERG off
- **WHEN** the rider presses − on a Click during a workout with ERG off
- **THEN** the gear goes down by one

#### Scenario: One Play half shifts both ways
- **WHEN** gears are in use and the rider presses Up and then the side button on the left Zwift Play
- **THEN** the gear goes up by one, then down by one

### Requirement: Controller drops
A controller that disconnects SHALL be reported to the user and SHALL NOT stop or change the ride.

#### Scenario: Battery dies mid-ride
- **WHEN** the controller disconnects while a ride is recording
- **THEN** the recording continues and the user is told the controller disconnected

### Requirement: Pause, lap and camera buttons
During a ride, on controllers that have them, A SHALL pause or resume the ride, Z SHALL start a new lap, and the left arrow SHALL show the next camera view. On the left Play, which has no A, the right arrow SHALL pause or resume.

#### Scenario: Pausing from a Ride
- **WHEN** the ride is recording and the rider presses A on a Zwift Ride
- **THEN** the ride pauses, and pressing A again resumes it

#### Scenario: Pausing from the left Play
- **WHEN** the ride is recording and the rider presses the right arrow on the left Zwift Play
- **THEN** the ride pauses

#### Scenario: Lap from the right Play
- **WHEN** the ride is recording on lap 2 and the rider presses Z on the right Zwift Play
- **THEN** lap 3 starts

#### Scenario: Camera from the left Play
- **WHEN** the rider presses the left arrow on the left Zwift Play during a ride
- **THEN** the next camera view is shown

#### Scenario: Button held
- **WHEN** the rider holds Z for three seconds
- **THEN** one lap starts

### Requirement: Minus on a Click v2
On a Click v2, the − button, which arrives as the Ride's left shift-up, SHALL make it easier. On a Zwift Ride, the left shift-up button SHALL make it harder.

#### Scenario: Click v2
- **WHEN** gears are in use and the rider presses − on a Click v2
- **THEN** the gear goes down by one

#### Scenario: Zwift Ride
- **WHEN** gears are in use and the rider presses the left shift-up button on a Zwift Ride
- **THEN** the gear goes up by one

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

### Requirement: Controller help on the Devices screen
The Devices screen SHALL say in the controller's tile, while one is connected, what its buttons do, in the app's language. For a Zwift controller it SHALL say that the ride screen shows the buttons.

#### Scenario: Controller connected
- **WHEN** a Zwift Ride is connected and the rider opens Devices
- **THEN** the controller tile says it can shift, pause, start a lap, change the camera, switch ERG and finish the ride, and that the ride screen shows which button does what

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
While an OpenBikeControl controller is connected, its tile on the Devices screen SHALL say, in the app's language, that it can shift, pause, start laps, change the camera, skip workout blocks, switch ERG and move through the menus, and that its buttons are set up on the controller or in its app. It SHALL NOT name Zwift's buttons.

#### Scenario: Controller connected
- **WHEN** an OpenBikeControl controller is connected and the rider opens Devices
- **THEN** its tile shows the controller's name and what its buttons can do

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

### Requirement: ERG button
During a ride, Y on a Zwift Ride, Click v2 or right Play, and Down on a left Play, SHALL turn ERG on or off exactly as the HUD's ERG switch does, and the HUD SHALL say the new state. It SHALL do nothing when the ride has no usable ERG switch.

#### Scenario: ERG in a free ride
- **WHEN** a free ride runs on a controllable trainer with ERG off and the rider presses Y on a Zwift Ride
- **THEN** ERG turns on, the switch shows it, and a short message says ERG is on

#### Scenario: Left Play
- **WHEN** ERG is on and the rider presses Down on the left Zwift Play
- **THEN** ERG turns off

#### Scenario: Free ride block
- **WHEN** a workout is in a free ride block, so the ERG switch is locked, and the rider presses Y
- **THEN** nothing changes

#### Scenario: Workout not started
- **WHEN** a workout waits for the first pedal stroke and the rider presses Y
- **THEN** nothing changes and the workout still starts in ERG

#### Scenario: Power meter only
- **WHEN** the ride has no controllable trainer and the rider presses Y
- **THEN** nothing changes

### Requirement: Workout block buttons
During a workout, holding the right arrow of a Zwift Ride or Click v2 for 1 s SHALL skip the current block, and pressing B SHALL add one minute to it, as the HUD's Skip and +1 min do. Releasing the arrow early SHALL skip nothing and say to hold it. Outside a running workout both SHALL do nothing.

#### Scenario: Skip held
- **WHEN** the rider holds the right arrow for 1 s during a workout
- **THEN** the next block starts, and holding on skips no further block

#### Scenario: Skip tapped
- **WHEN** the rider taps the right arrow during a workout
- **THEN** the block goes on and the HUD shows "Hold to skip"

#### Scenario: One more minute
- **WHEN** the rider presses B during a block with 2:00 left
- **THEN** the block has 3:00 left

#### Scenario: Free ride
- **WHEN** the rider presses B or holds the right arrow in a free ride
- **THEN** nothing changes

### Requirement: Finish from a Zwift controller
Holding a Zwift controller's pause button for 2 s SHALL finish a started ride and open its report. The press itself SHALL still pause or resume at once. Releasing the button, losing the controller or opening Settings before the 2 s are over SHALL cancel the finish.

#### Scenario: Finishing
- **WHEN** the ride is recording and the rider holds A for 2 s
- **THEN** the ride pauses at once, then finishes, and its report opens

#### Scenario: Released early
- **WHEN** the rider holds A for 1 s and lets go
- **THEN** the ride is paused and not finished

#### Scenario: Controller lost while holding
- **WHEN** the controller disconnects 1 s into the hold
- **THEN** the ride is paused and not finished

#### Scenario: Before the start
- **WHEN** the ride has not started and the rider holds A for 2 s
- **THEN** nothing happens

### Requirement: Right half of a Click v2
A Click v2 SHALL be usable by its right half alone, which Zwift does not lock: + makes it harder, B easier, A pauses, Y switches ERG and Z starts a lap, and the HUD SHALL name only those buttons. A Click v2 whose half is unknown SHALL count as the right one. A connected left half SHALL keep the full Click v2 mapping, B adding a minute, and the Devices screen SHALL say that it stops after about a minute without a recent unlock in the Zwift app and advise the right half.

#### Scenario: B on the right half
- **WHEN** gears are in use and the rider presses B with only the right half connected
- **THEN** the gear goes down by one, and the HUD shows B on that control

#### Scenario: Left half connected
- **WHEN** the rider opens Devices with the left half connected
- **THEN** its tile warns about the lock and advises the right half

### Requirement: Click v2 kept awake
While a Click v2 is connected, the system SHALL repeat its handshake every 25 seconds, as it switches itself off about a minute after the last one.

#### Scenario: Long block without a press
- **WHEN** a Click v2 has been connected for a minute
- **THEN** its handshake was sent again twice

### Requirement: Devices let go on quit
On desktop, the system SHALL disconnect its Bluetooth devices when the app quits, waiting at most 1.5 seconds, so the next start opens a new connection.

#### Scenario: Restart with a Click v2
- **WHEN** the rider quits the app with a Click v2 connected and starts it again
- **THEN** the Click connects afresh rather than in its old session
