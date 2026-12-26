# Spec Delta

## ADDED Requirements

### Requirement: Target beside power
During a workout block with a watt target, and while ERG is on in a free ride or a real road ride, the target SHALL appear beside the power number, in every window size.

#### Scenario: ERG target on a free ride
- **WHEN** ERG is on at 180 W in a free ride and the rider makes 176 W
- **THEN** the power value reads "176" with "/ 180 W" beside it, also in a small window

### Requirement: ERG switch
A workout on a controllable trainer SHALL have an ERG switch beside the trainer-side pair, on at the start. Free rides and real road rides SHALL have the same switch, off at the start and shown only while a controllable trainer is connected.

#### Scenario: ERG on a free ride
- **WHEN** the rider turns ERG on during a free ride at 180 W
- **THEN** the pair reads like "Target 180 W" in place of the gear, and + raises it by 10 W

#### Scenario: Paused with ERG on
- **WHEN** a free ride with ERG on is paused
- **THEN** the pair still shows the target

#### Scenario: Trainer drops with ERG on
- **WHEN** the trainer disconnects during a free ride with ERG on
- **THEN** the switch and the target are hidden, and both come back when the trainer reconnects

#### Scenario: Power-only source
- **WHEN** a free ride runs on a power-only source
- **THEN** no ERG switch is shown

### Requirement: Simulated effort pair
With the simulated trainer, a separate pair labelled "Your effort" SHALL change the simulated rider's cadence in rpm, with the Up and Down key hint on the same row (no key hint on touch screens).

#### Scenario: Effort while ERG holds a target
- **WHEN** ERG is on in a free ride with the simulated trainer and the rider presses effort +
- **THEN** the simulated cadence rises by 5 rpm and the target stays

### Requirement: Trainer status line
The control and mode card SHALL start with a muted line naming the trainer and its state ("Not connected" when there is none); no separate trainer card SHALL be shown.

#### Scenario: No trainer
- **WHEN** a ride starts with no trainer connected
- **THEN** the line reads "Not connected"

## MODIFIED Requirements

### Requirement: Metrics card
During a ride, a metrics card at the top SHALL show power as the largest number, then speed, cadence and heart rate (when present), with power as % FTP and W/kg as a smaller line and elapsed moving time and distance as a readable line in the text colour. Power SHALL keep its large size unless the window is narrow (under 900 px wide), whatever its height. The heart rate tile SHALL stay hidden until a heart rate value arrives during the ride. Other absent values SHALL show as "–".

#### Scenario: Focal number
- **WHEN** a ride is in progress at 250 W
- **THEN** the power value is the largest text on the HUD and its line shows the % of FTP and W/kg

#### Scenario: Short but wide window
- **WHEN** a ride is shown in a 1900×513 window
- **THEN** power keeps its large focal size and is visibly larger than speed, cadence and heart rate

#### Scenario: Narrow window
- **WHEN** a ride is shown in a window under 900 px wide
- **THEN** power uses the smaller metric size and stays the first number in the card

#### Scenario: Time and distance
- **WHEN** a ride has run 42 minutes over 18.4 km
- **THEN** the metrics card shows "0:42:00 · 18.4 km" in the text colour, at a size readable from the saddle rather than the small muted size

#### Scenario: Target beside power
- **WHEN** a workout block targets 180 W and the rider makes 176 W
- **THEN** the power value reads "176" with "/ 180 W" beside it

#### Scenario: No watt target
- **WHEN** a free ride is in progress with ERG off, or the workout block is ridden on feel
- **THEN** no target is shown beside the power value

#### Scenario: No heart rate strap
- **WHEN** no heart rate value has arrived during the ride
- **THEN** the metrics card shows no heart rate tile, and the tile appears once a value arrives

### Requirement: Control and mode card
The HUD SHALL show the ride controls (pause or resume, lap, finish) with Finish at the end of the row, set apart from Lap. Trainer-side adjustments SHALL be one − and + pair whose label always states what it changes now: the gear while gears are in use, the target power while ERG is on in a free ride, else the workout intensity during a workout.

#### Scenario: Gear on a free ride
- **WHEN** a free ride runs on a controllable trainer
- **THEN** the pair's label reads like "Gear 12/24", + shifts up one gear, and the ERG switch is off

#### Scenario: Virtual shifting wins
- **WHEN** the rider turns the workout's ERG switch off, so gears are in use
- **THEN** the pair's label reads like "Gear 12/24" and + shifts up one gear

#### Scenario: Changing ERG target
- **WHEN** the rider turns the workout's ERG switch back on
- **THEN** the trainer receives the block's target and the pair's label reads like "Intensity +0 %"

#### Scenario: Workout intensity
- **WHEN** a workout is in progress on a controllable trainer with ERG on
- **THEN** the pair's label reads like "Intensity +5 %" and + raises the intensity by 5 %

#### Scenario: Simulated trainer
- **WHEN** a ride uses the simulated trainer
- **THEN** a pair labelled "Your effort" changes the simulated cadence by 5 rpm, separate from the trainer-side pair, and the Up and Down keycaps sit on that row

#### Scenario: Power meter only
- **WHEN** a free ride runs on a power-only source
- **THEN** neither the trainer-side pair nor the ERG switch is shown

#### Scenario: Trainer status in the card
- **WHEN** a ride starts with no trainer connected
- **THEN** the action card's first line reads "Not connected" beside the Reconnect button, and no other card shows the trainer
