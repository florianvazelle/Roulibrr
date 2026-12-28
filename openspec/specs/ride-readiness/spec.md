# ride-readiness Specification

## Purpose

Tells the rider on Home whether their devices and profile are set up before they start a ride, and leads them to whatever is missing.

## Requirements

### Requirement: Checklist card on Home
Home SHALL show one card at the top right with a title and two buttons: the devices, which open the Devices screen, and the rider, which opens the profile screen. Home SHALL have no other button to either screen. The card SHALL show the same content in every window size and SHALL NOT overlap any other control.

#### Scenario: Opening Devices
- **WHEN** the rider presses the devices part of the card
- **THEN** the Devices screen opens

#### Scenario: Small window
- **WHEN** Home opens in an 800×480 window with all five kinds of device used before
- **THEN** the card shows all five and the rider, and overlaps no other control

#### Scenario: Small window with the FTP reminder
- **WHEN** Home opens in an 800×480 window, in any language, with the FTP reminder showing
- **THEN** the card and the reminder don't overlap

#### Scenario: Medium window
- **WHEN** Home opens in a 960×600 window
- **THEN** the menu sits on the left and the card overlaps no other control

### Requirement: Ready title
The card's title SHALL count the things to check: one when no trainer or power meter is connected or connecting, and one when the FTP needs checking. With none, it SHALL read "Connecting..." while the only trainer or power meter is still connecting, and "Ready to ride" otherwise. A heart rate strap, speed or cadence sensor or controller SHALL never count.

#### Scenario: All set
- **GIVEN** the FTP is 245 W
- **WHEN** a trainer is connected and the remembered heart rate strap is off
- **THEN** the title reads "Ready to ride"

#### Scenario: New rider
- **WHEN** no trainer was ever connected and the FTP is the default
- **THEN** the title reads "2 things to check"

#### Scenario: Trainer connecting at launch
- **GIVEN** the FTP is 245 W
- **WHEN** the app is searching for the remembered trainer
- **THEN** the title reads "Connecting..."

#### Scenario: Power meter alone
- **GIVEN** the FTP is 245 W
- **WHEN** a power meter is connected and no trainer is
- **THEN** the title reads "Ready to ride"

### Requirement: Device statuses on Home
The card SHALL list every device connected now or used before, by name, as "Connected", "Connecting...", "Disconnected" or "Not connected". "Connecting..." SHALL show only while the app is searching. With no trainer or power meter to list, it SHALL show "Trainer" as "Not connected". A status SHALL be told by its words, not by colour alone, and a screen reader SHALL read them.

#### Scenario: Remembered trainer switched off
- **WHEN** the search at launch ends without finding the remembered trainer
- **THEN** its row changes from "Connecting..." to "Not connected", and the title counts it

#### Scenario: Never used
- **WHEN** no heart rate strap was ever connected
- **THEN** the card has no heart rate row

#### Scenario: Simulated trainer
- **WHEN** the rider picked the simulated trainer
- **THEN** it is listed as "Connected"

### Requirement: Card stays current
The card SHALL update while Home is open when a device connects, disconnects or stops connecting, without moving keyboard focus.

#### Scenario: Trainer connects on Home
- **GIVEN** Home is open with "Connecting..." for the trainer and keyboard focus on the devices button
- **WHEN** the trainer connects
- **THEN** its row reads "Connected", the title updates, and the devices button keeps the focus

### Requirement: Rider values on Home
The card SHALL show the active rider's FTP and weight in their units, with W/kg below. While the FTP needs checking, it SHALL say "Still the default" instead of W/kg. The FTP needs checking while it equals the default and the FTP reminder has been answered fewer than 3 times.

#### Scenario: FTP set
- **GIVEN** the FTP is 245 W and the weight 72 kg
- **WHEN** Home opens
- **THEN** the card shows "FTP 245 W", "72 kg" and "3.4 W/kg"

#### Scenario: FTP really is the default
- **GIVEN** the FTP is 200 W and the rider answered the FTP reminder 3 times
- **WHEN** Home opens
- **THEN** the card shows W/kg and doesn't count the FTP

### Requirement: Ride never blocked
Things to check SHALL NOT stop, delay or confirm the start of a ride.

#### Scenario: Riding with things to check
- **WHEN** the title reads "2 things to check" and the rider presses Ride
- **THEN** the ride screen opens as it does today
