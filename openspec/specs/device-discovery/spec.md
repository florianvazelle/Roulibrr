# device-discovery Specification

## Purpose

Lets the rider find every nearby Bluetooth device the app can use from one Search button, see what each one is and how close it is, and connect the one they pick into the right slot.

## Requirements

### Requirement: One search for every device kind
The devices screen SHALL show a Scan switch at the top. A search SHALL look for trainers, power meters, speed and cadence sensors, heart rate straps and ride controllers at the same time. On desktop and Android builds, a search SHALL start by itself when the devices screen opens with Bluetooth available, and every search SHALL stop after 30 seconds. The switch SHALL be on while a search runs, and turning it off SHALL stop the search.

#### Scenario: Search starts on opening the screen
- **GIVEN** a desktop build with a Bluetooth adapter
- **WHEN** the rider opens the devices screen
- **THEN** a search starts and the Scan switch is on

#### Scenario: Search ends by itself
- **WHEN** a search has run for 30 seconds
- **THEN** scanning stops, found devices stay listed and the Scan switch is off

#### Scenario: All kinds in one search
- **WHEN** a KICKR, a power meter, a cadence sensor, a heart rate strap and a Zwift Click are awake nearby and the rider searches
- **THEN** all five are found, each shown for the slot it fits

### Requirement: Nearby devices list
Each found device SHALL be shown as one row with an icon for its type (trainer, power meter, speed or cadence sensor, heart rate, controller, or unknown), its name, its type in words, and signal bars from its signal strength. The type SHALL come from the services the device advertises; a device that advertises none of the app's services SHALL show as unknown. Devices already connected SHALL NOT be listed.

#### Scenario: Row content
- **WHEN** a KICKR advertising Fitness Machine is found with a strong signal
- **THEN** its row shows the trainer icon, "KICKR", "Smart trainer" and full signal bars

#### Scenario: Cadence sensor row
- **WHEN** a sensor advertising Cycling Speed and Cadence is found
- **THEN** its row shows the cadence icon and "Speed or cadence sensor"

### Requirement: Stable list order
Rows SHALL be placed when they appear, remembered devices first and then strongest signal first, and SHALL NOT move after that while the search runs.

#### Scenario: Stable order
- **GIVEN** two devices are listed
- **WHEN** a third device with a stronger signal is found
- **THEN** it is inserted at its place and the rider's tap target under the finger does not move to another row

### Requirement: Tap a row to connect
Tapping a row SHALL stop the search and connect that device. The row SHALL read "Connecting…" until the device connects or fails.

#### Scenario: Pick a heart rate strap
- **WHEN** the rider taps "HRM-Pro" in the list
- **THEN** the row reads "Connecting…", then the heart rate card under "My devices" shows "HRM-Pro" as Connected and the row leaves the list

### Requirement: Slot chosen from services
Once a picked device's services are read, it SHALL go into the first slot that matches: trainer for Fitness Machine, power meter for Cycling Power, heart rate strap for Heart Rate, speed and cadence sensor for Cycling Speed and Cadence, ride controller for Zwift or OpenBikeControl. If that slot already holds a device, that one SHALL be disconnected; other slots SHALL stay connected. A device with none of these services SHALL be disconnected and the rider told what it is not.

#### Scenario: Add a power meter to a trainer
- **GIVEN** a KICKR is connected as the trainer
- **WHEN** the rider taps an Assioma power meter in the list
- **THEN** the Assioma becomes the power meter and the KICKR stays the trainer

#### Scenario: Replace a trainer
- **GIVEN** a KICKR is connected as the trainer
- **WHEN** the rider taps another FTMS trainer in the list
- **THEN** the KICKR is disconnected and the new one becomes the trainer

#### Scenario: Replace a power meter
- **GIVEN** an Assioma is connected as the power meter
- **WHEN** the rider picks another power meter
- **THEN** the Assioma is disconnected and the new one takes its slot

#### Scenario: Trainer that advertises only power
- **WHEN** the rider picks a device listed as a power meter whose services turn out to include Fitness Machine
- **THEN** it connects as the trainer and the picker closes

#### Scenario: Replace a controller
- **GIVEN** a Zwift Click is connected as the ride controller
- **WHEN** the rider taps an OpenBikeControl controller in the list
- **THEN** the Click is disconnected and the OpenBikeControl controller takes its slot

#### Scenario: Smart bike listed as a controller
- **WHEN** the rider picks a device listed as a controller whose services turn out to include Fitness Machine beside OpenBikeControl
- **THEN** it connects as the trainer and the controller slot is left as it was

#### Scenario: Unknown device refused
- **WHEN** "Show all devices" is on and the rider taps a speaker with none of the app's services
- **THEN** it is disconnected and the rider is told it is not a trainer, sensor or controller

### Requirement: Search states and empty result
While a search runs, the list header SHALL read "Searching…" with an animated search icon. When a search ends and nothing was found, the list SHALL show "No devices found" with three tips: wake the device by turning the pedals or wearing the strap, close other apps that may hold it, and turn on "Show all devices"; and a "Search again" button.

#### Scenario: Nothing found
- **WHEN** a search ends after 30 seconds with no device found
- **THEN** the list reads "No devices found" with the three tips and a "Search again" button

### Requirement: Search on the web
On the web build, Search SHALL open the browser's device chooser filtered on every service the app uses (or all devices when "Show all devices" is on), and the device picked there SHALL be connected into the slot that matches its services, as for a tapped row.

#### Scenario: Pick in the browser chooser
- **WHEN** the rider presses Search in Chrome and picks a heart rate strap in the browser's chooser
- **THEN** it connects as the heart rate strap

### Requirement: Tacx trainers in a search
Searches for trainers and for every kind SHALL also find devices that advertise Tacx's FE-C service, on desktop, Android and the web. That service SHALL count as a trainer's when showing a device's type and when choosing its slot.

#### Scenario: Tacx service advertised
- **WHEN** a trainer advertising Tacx's FE-C service is awake nearby and the rider searches
- **THEN** it is listed as "Smart trainer" and connects into the trainer slot

#### Scenario: Only Cycling Power advertised
- **WHEN** the rider picks a Tacx trainer that advertises only Cycling Power and turns out to have Tacx's FE-C service
- **THEN** it connects into the trainer slot

#### Scenario: Browser
- **WHEN** the rider picks a Tacx trainer in the browser's chooser
- **THEN** the app may use its FE-C service and connects it as the trainer
