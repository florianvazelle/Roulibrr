# Spec Delta

## ADDED Requirements

### Requirement: Controller buttons on the HUD
While a Zwift controller with letter or arrow buttons is connected, each HUD control it can operate SHALL show that button's letter or arrow, on touch screens too. Controls that need a hold SHALL say so. Only buttons the connected model has SHALL be shown. Shifters, side buttons and a Click's + and − SHALL get no label.

#### Scenario: Zwift Ride in a workout
- **WHEN** a workout is in progress with a Zwift Ride connected
- **THEN** Pause shows A, Lap Z, Camera a left arrow, ERG Y, +1 min B, Skip "Hold" and a right arrow, Finish "Hold" and A, and + and − show up and down arrows

#### Scenario: Plain Click
- **WHEN** a Zwift Click is connected
- **THEN** no HUD control shows a controller button

#### Scenario: Play half not known yet
- **WHEN** a Zwift Play has connected but has not said which half it is
- **THEN** no labels are shown, and the right ones appear after its first button message

#### Scenario: OpenBikeControl
- **WHEN** an OpenBikeControl controller is connected
- **THEN** no labels are shown

#### Scenario: Controller drops
- **WHEN** the controller disconnects during the ride and later reconnects
- **THEN** the labels go away, then come back

### Requirement: Controller legend in small windows
In small windows, where the controls float over the ride, a one-line legend SHALL show the controller's buttons with what each does while the controls are hidden. It SHALL list only actions the ride has now, and SHALL NOT cover the metrics, banner, lap card or chart.

#### Scenario: Riding on a small screen
- **WHEN** the controls have faded in an 800×480 window with a Zwift Ride connected
- **THEN** one line shows A, Z and the other buttons beside their actions, inside the window and clear of the other cards

#### Scenario: Controls shown
- **WHEN** the controls come back in the small window
- **THEN** the legend is hidden and the visible controls show their labels

## MODIFIED Requirements

### Requirement: Controls hide while riding
While the ride is recording, the action card (ride controls, adjustments, Camera, Settings and "?") SHALL fade out after about 4 s without input, leaving the numbers, banner, lap card and chart. Pointer movement, a tap or click on the HUD, a ride key or a controller button SHALL bring it back and restart the timer. It SHALL stay shown before the ride starts, while it is paused, while the key list or another HUD card asking for a choice is open, and, in large windows, while it shows controller buttons.

#### Scenario: Riding without input
- **WHEN** the ride is recording and the rider touches nothing for 5 s
- **THEN** the action card is hidden and the metrics card, banner, lap card and chart stay

#### Scenario: Reaching for the controls
- **WHEN** the controls are hidden and the rider moves the mouse or taps the screen
- **THEN** the controls appear, and the tap does not also press a control underneath

#### Scenario: Controller press
- **WHEN** the controls are hidden and the rider presses + on a handlebar controller
- **THEN** the controls appear and the press also takes effect, so the pair's label shows the new value

#### Scenario: Paused
- **WHEN** the ride is paused, manually or automatically
- **THEN** the controls stay shown until the ride is recording again

#### Scenario: Controller labels shown
- **WHEN** the ride is recording in a 1280×720 window with a Zwift Ride connected and the rider touches nothing for 10 s
- **THEN** the controls and their labels are still shown

#### Scenario: Labelled controller drops
- **WHEN** that Zwift Ride disconnects and the rider touches nothing for 5 s
- **THEN** the controls fade out

### Requirement: Finish needs a hold
Finishing a ride from the HUD SHALL need Finish to be held for about 1 s, with a visible fill showing the progress. Releasing early SHALL cancel it and show "Hold to finish". Holding a Zwift controller's pause button SHALL show the same fill over 2 s; releasing it early SHALL cancel without a message, since the press was a pause. Endings that do not come from the button (a completed workout or a demo) SHALL still finish at once.

#### Scenario: Quick tap
- **WHEN** the rider taps Finish and releases at once
- **THEN** the ride keeps recording and the HUD shows "Hold to finish"

#### Scenario: Held
- **WHEN** the rider holds Finish for 1 s
- **THEN** the ride ends and its report opens

#### Scenario: Workout complete
- **WHEN** the last block of a workout ends
- **THEN** the ride finishes and the report opens without any hold

#### Scenario: Pausing from the controller
- **WHEN** the rider presses A on a Zwift Ride and releases at once
- **THEN** the ride pauses, the fill goes away, and no "Hold to finish" message shows
