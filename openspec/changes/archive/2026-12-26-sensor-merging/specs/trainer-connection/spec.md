# Spec Delta

## ADDED Requirements

### Requirement: Merged live readings
Each live reading SHALL come from the first connected source, in this order, that sent that reading within the last 3 seconds: power from the power meter, then the trainer; cadence from the speed and cadence sensor, then the power meter, then the trainer; heart rate from the strap, then the trainer. With the simulated trainer, power and cadence SHALL be the simulated ones. The same merged values SHALL be shown, recorded and used for the ride's speed.

#### Scenario: Power meter beside a trainer
- **WHEN** the trainer reports 200 W and the power meter reports 210 W
- **THEN** live and recorded power are 210 W

#### Scenario: Cadence order
- **WHEN** the cadence sensor reports 90 rpm, the power meter 88 rpm and the trainer 85 rpm
- **THEN** live cadence is 90 rpm

#### Scenario: Falling back and returning
- **GIVEN** the power meter reports 210 W and the trainer 200 W
- **WHEN** the power meter sends nothing for 3 seconds, then reports 220 W
- **THEN** live power becomes 200 W, then 220 W

#### Scenario: Strap goes quiet
- **WHEN** the strap sends nothing for 3 seconds and the trainer reports 140 bpm
- **THEN** live heart rate is 140 bpm

#### Scenario: Stopped rider with a cadence sensor
- **WHEN** the rider stops and the cadence sensor keeps sending the same crank count
- **THEN** live cadence is 0, not the trainer's or the last value

#### Scenario: Simulated trainer with a cadence sensor
- **WHEN** the simulated rider pedals at 80 rpm while a cadence sensor reports 60 rpm
- **THEN** live cadence is 80 rpm

### Requirement: Speed and cadence sensors
The system SHALL read cadence from the crank data of Bluetooth Cycling Speed and Cadence sensors, whether or not they also send wheel data. A sensor that sends only wheel data SHALL connect, SHALL NOT change any live reading, and SHALL be shown as speed only, with the reason that ride speed comes from power.

#### Scenario: Cadence sensor
- **WHEN** two measurements report 2 more crank revolutions over 1.333 s
- **THEN** live cadence is 90 rpm

#### Scenario: Combined sensor
- **WHEN** the same crank data arrives in measurements that also hold wheel data
- **THEN** live cadence is 90 rpm

#### Scenario: Speed-only sensor
- **WHEN** a connected sensor sends only wheel data
- **THEN** its tile says it measures speed only and ride speed comes from power, and live cadence still comes from the power meter or trainer

### Requirement: Trainer power from its Cycling Power service
When an FTMS trainer also exposes Cycling Power, the system SHALL use that service for power and cadence that the trainer's bike data does not contain.

#### Scenario: Power only over Cycling Power
- **WHEN** a trainer's bike data holds speed alone and its Cycling Power service reports 180 W
- **THEN** live power is 180 W and the trainer is still controllable

#### Scenario: Both services send power
- **WHEN** the bike data reports 200 W and the Cycling Power service 204 W
- **THEN** live power stays 200 W

### Requirement: Riding on a power meter alone
With a power meter connected and no trainer, a ride SHALL run on the power meter, without starting the simulated trainer or showing "Not connected". Choosing the simulated trainer SHALL disconnect the power meter, and connecting a power meter SHALL end the simulated trainer.

#### Scenario: Free ride with a power meter
- **WHEN** the rider starts a free ride with only a power meter connected
- **THEN** its power moves the bike and is recorded, and the simulated trainer is not started

#### Scenario: Power meter replaces the simulated trainer
- **GIVEN** the simulated trainer is in use
- **WHEN** a power meter connects
- **THEN** the simulated trainer is gone and live power comes from the power meter

### Requirement: Devices remembered by older versions
A power meter that an older version remembered as the trainer SHALL still connect by itself, and SHALL be remembered as the power meter from then on.

#### Scenario: First start after the update
- **GIVEN** the saved devices hold an Assioma power meter as the trainer
- **WHEN** the app starts and the Assioma is awake
- **THEN** it connects as the power meter with no message, and the trainer slot is empty and has nothing remembered

## MODIFIED Requirements

### Requirement: Supported device profiles
The system SHALL connect to devices exposing Fitness Machine (FTMS), Cycling Power, Cycling Speed and Cadence or Heart Rate Bluetooth services. A device with FTMS SHALL be used as a controllable trainer, a device with Cycling Power and no FTMS as a power meter, a Heart Rate device as the heart rate source, and a Cycling Speed and Cadence device as the cadence source. One device of each kind SHALL be usable at the same time.

#### Scenario: FTMS trainer
- **WHEN** the user pairs a device that exposes FTMS
- **THEN** it is shown as a controllable trainer and its power, cadence and speed become live values

#### Scenario: Power meter only
- **WHEN** the user pairs a device that exposes only Cycling Power, with no trainer connected
- **THEN** it is shown as power only, and ERG, simulation and gears are unavailable

#### Scenario: Power meter with a trainer
- **WHEN** the user pairs a power meter while an FTMS trainer is connected
- **THEN** both stay connected, and ERG, simulation and gears still work

### Requirement: Desktop Bluetooth
On Windows, macOS and Linux builds, the system SHALL scan for nearby devices advertising Fitness Machine, Cycling Power, Cycling Speed and Cadence or Heart Rate services, list them by name as they are found, and connect to the device the user picks. A remembered device found during a scan SHALL be connected without the user picking it again.

#### Scenario: Scan lists trainers
- **WHEN** the user presses Connect for the trainer on a desktop build and a trainer is advertising nearby
- **THEN** the trainer appears in the found list by name, and choosing it connects it as the trainer

#### Scenario: Remembered trainer
- **WHEN** the user presses Reconnect for a trainer paired in a previous session and it is advertising
- **THEN** it connects without being picked from the list

### Requirement: Android Bluetooth
On Android, the system SHALL scan for nearby devices advertising Fitness Machine, Cycling Power, Cycling Speed and Cadence or Heart Rate services, list them by name, connect to the device the user picks, and exchange data with it like on the other platforms.

#### Scenario: Pairing on a tablet
- **WHEN** the user presses Connect for the trainer on Android and a trainer is advertising nearby
- **THEN** it appears in the found list, and choosing it connects it as the trainer

### Requirement: Device cards
The devices screen SHALL show one card per slot under "My devices": trainer, power meter, speed and cadence sensor, heart rate strap, ride controller. Each card SHALL show the device's name, its state, what it supports where that matters, and Disconnect when connected or Reconnect when remembered. An empty slot SHALL read "Not connected" and SHALL NOT have its own Connect button. While a search has found nothing, the screen SHALL say how to wake a device.

#### Scenario: Ready banner
- **WHEN** a controllable trainer connects
- **THEN** its card reads "Connected" with "ERG and simulation supported"

#### Scenario: Power meter card
- **WHEN** a trainer and a power meter are both connected
- **THEN** each has its own card, and the power meter's says it is used instead of the trainer's power

#### Scenario: Wake hint while scanning
- **WHEN** a slot's device picker is open on a desktop or Android build and no device has been found yet
- **THEN** it reads "Wake it by turning the pedals, then pick it from the list."

#### Scenario: Empty slot
- **WHEN** no heart rate strap is connected or remembered
- **THEN** the heart rate card reads "Not connected" with no Connect button

### Requirement: Show all devices
The devices screen SHALL offer a "Show all devices" switch, saved on the device. When it is on, a search SHALL list every named nearby device, not only those advertising a service the app uses. A picked device that turns out to expose none of the app's services SHALL still be refused with a message saying what it is not.

#### Scenario: Trainer that hides its services
- **WHEN** "Show all devices" is on and a trainer advertises only its name
- **THEN** it appears in the nearby devices list as unknown, and choosing it connects it as the trainer once its services are read

#### Scenario: Not a trainer
- **WHEN** "Show all devices" is on and the user picks a device with none of the app's services
- **THEN** it is disconnected and the user is told it is not a trainer, sensor or controller

#### Scenario: Switch remembered
- **WHEN** the user turns "Show all devices" on and reopens the app
- **THEN** the switch is still on

### Requirement: Quiet source detection
When a connected device sends no value for a reading for 3 seconds, the system SHALL stop using that device for that reading until it sends it again, instead of reusing its last value. Replies to control commands SHALL NOT count as readings. When no other source has the reading, it SHALL be absent.

#### Scenario: Power meter stops sending
- **GIVEN** a power meter reporting 200 W and no trainer
- **WHEN** it sends no notification for 3 s while still connected
- **THEN** live power and cadence are absent and the ride auto-pauses

#### Scenario: Trainer only acknowledges commands
- **GIVEN** a trainer reporting 200 W and no power meter
- **WHEN** it stops sending data for 3 s but still answers control commands
- **THEN** live power is absent

### Requirement: Auto-connect at app start
On desktop and Android, where the rider need not pick each device, the system SHALL try to connect every remembered device of any kind when the app starts, without user action and whether or not it is paired in the system's Bluetooth settings. Failed attempts SHALL be retried quietly with the calm reconnection delays. They SHALL stop for a slot once the rider disconnects it, and for the trainer and power meter once the rider picks the simulated trainer.

#### Scenario: Paired trainer at start
- **WHEN** the app starts with a remembered trainer that is paired, and held connected, in the system's Bluetooth settings
- **THEN** the trainer connects without the rider opening the devices screen or removing it from the system

#### Scenario: Trainer switched on later
- **WHEN** the app starts while the remembered trainer is off, and it is switched on a minute later
- **THEN** it connects at a later quiet attempt and no message is shown for the failed attempts

#### Scenario: Simulated trainer chosen
- **WHEN** the rider picks the simulated trainer while the remembered trainer and power meter are still being tried
- **THEN** no further attempt is made for either
