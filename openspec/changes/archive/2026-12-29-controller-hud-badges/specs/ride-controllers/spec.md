# Spec Delta

## ADDED Requirements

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

### Requirement: Devices let go on quit
On desktop, the system SHALL disconnect its Bluetooth devices when the app quits, waiting at most 1.5 seconds, so the next start opens a new connection.

#### Scenario: Restart with a Click v2
- **WHEN** the rider quits the app with a Click v2 connected and starts it again
- **THEN** the Click connects afresh rather than in its old session

## MODIFIED Requirements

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

### Requirement: Controller handshake
After connecting, the system SHALL subscribe to the controller's notifications and write the "RideOn" handshake to it, without any Zwift account or online service. When a Click v2 (a "Zwift Click" with the Zwift Ride's service) answers with "RideOn", whatever follows it, the system SHALL also send the Click v2 start command.

#### Scenario: Handshake on connect
- **WHEN** a controller connects
- **THEN** the bytes "RideOn" are written to its command characteristic

#### Scenario: Click v2 with a bare answer
- **WHEN** a Click v2 answers "RideOn" with nothing after it
- **THEN** the start command is sent and − makes it easier

### Requirement: Minus on a Click v2
On a Click v2, the − button, which arrives as the Ride's left shift-up, SHALL make it easier. On a Zwift Ride, the left shift-up button SHALL make it harder.

#### Scenario: Click v2
- **WHEN** gears are in use and the rider presses − on a Click v2
- **THEN** the gear goes down by one

#### Scenario: Zwift Ride
- **WHEN** gears are in use and the rider presses the left shift-up button on a Zwift Ride
- **THEN** the gear goes up by one
