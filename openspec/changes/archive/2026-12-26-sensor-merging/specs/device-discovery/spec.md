# Spec Delta

## MODIFIED Requirements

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

### Requirement: Slot chosen from services
Once a picked device's services are read, it SHALL go into the first slot that matches: trainer for Fitness Machine, power meter for Cycling Power, heart rate strap for Heart Rate, speed and cadence sensor for Cycling Speed and Cadence, ride controller for the Zwift services. If that slot already holds another device, the old device SHALL be disconnected; devices in other slots SHALL stay connected. A device with none of these services SHALL be disconnected and the rider told what it is not.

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

#### Scenario: Unknown device refused
- **WHEN** "Show all devices" is on and the rider taps a speaker with none of the app's services
- **THEN** it is disconnected and the rider is told it is not a trainer, sensor or controller
