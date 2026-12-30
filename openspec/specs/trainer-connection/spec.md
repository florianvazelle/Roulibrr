# trainer-connection Specification

## Purpose

Discovers, pairs and keeps connections to smart trainers, power meters and heart rate straps (or a simulated trainer), and turns what they send into live ride data.

## Requirements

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

### Requirement: Live data decoding
The system SHALL decode FTMS Indoor Bike Data (speed, cadence, power, heart rate when present), Cycling Power Measurement (power, cadence from crank revolutions) and Heart Rate Measurement (8- and 16-bit formats), and SHALL push the latest values to the ride recorder.

#### Scenario: FTMS notification
- **WHEN** an Indoor Bike Data notification reports 32.40 km/h, 90 rpm and 250 W
- **THEN** the live values are 9.0 m/s, 90 rpm and 250 W

#### Scenario: Cadence from crank revolutions
- **WHEN** two Cycling Power notifications report 2 more crank revolutions over 1.333 s
- **THEN** cadence is 90 rpm

#### Scenario: Speed for a power-only source
- **WHEN** the source reports power but no speed
- **THEN** speed is computed from power and the rider plus bike weight on a flat road

### Requirement: Simulated trainer
The system SHALL offer a simulated trainer that can do what a controllable trainer can. Its effort SHALL be the pretend rider's cadence (0–150 rpm, 0 = not pedalling), changed in 5 rpm steps by the HUD's effort − and + and, when neither gears nor a free ride's ERG are in use, by the harder and easier keys. While pedalling it SHALL report the power the scaled road needs at the speed that cadence gives in the gear in use (the starting gear while gears are not in use), or the ERG target in ERG.

#### Scenario: Riding without hardware
- **WHEN** the user selects the simulated trainer, starts a free ride and presses effort + 18 times
- **THEN** live cadence is 90 rpm, live power is what the road needs in that gear at 90 rpm, and a ride can be recorded

#### Scenario: Harder gear on the simulated trainer
- **WHEN** the simulated rider pedals at 90 rpm on the flat and shifts from gear 12 to gear 13
- **THEN** live power rises and cadence stays 90 rpm

#### Scenario: Page-turner on the simulated trainer
- **WHEN** a workout runs on the simulated trainer with ERG on and the user presses Page Up 5 times
- **THEN** the simulated cadence rises by 25 rpm

#### Scenario: ERG on a free ride with the simulated trainer
- **WHEN** ERG is on at 180 W in a recording free ride and the simulated rider pedals at 90 rpm
- **THEN** live power is 180 W once the target has eased in, and effort + raises the cadence without changing the power

#### Scenario: ERG on the simulated trainer
- **WHEN** a workout runs with ERG on at 200 W and the simulated rider pedals at 70 rpm
- **THEN** live power is 200 W and cadence 70 rpm

### Requirement: Bluetooth availability
The system SHALL detect when the platform has no Bluetooth access (for example Firefox or Safari on the web) and SHALL say so and offer the simulated trainer instead of failing silently.

#### Scenario: Browser without Web Bluetooth
- **WHEN** the devices screen opens in a browser without Web Bluetooth
- **THEN** it explains that Chrome or Edge is needed and offers the simulated trainer

### Requirement: Connection state and last device
The system SHALL show each device's state (disconnected, connecting, connected) and kind (controllable or power only), SHALL report an unexpected disconnection during a ride without finishing the ride (the ride auto-pauses until data returns), and SHALL remember the last paired device names on the device.

#### Scenario: Trainer drops during a ride
- **WHEN** the trainer disconnects while a ride is recording
- **THEN** the ride is not finished, power becomes absent, the user is told the trainer disconnected, and the ride auto-pauses after 3 s

#### Scenario: Last device remembered
- **WHEN** the devices screen opens after a trainer was paired in a previous session
- **THEN** that trainer's name is shown with a Reconnect action

### Requirement: Desktop Bluetooth
On Windows, macOS and Linux builds, the system SHALL scan for nearby devices advertising Fitness Machine, Cycling Power, Cycling Speed and Cadence or Heart Rate services, list them by name as they are found, and connect to the device the user picks. A remembered device found during a scan SHALL be connected without the user picking it again.

#### Scenario: Scan lists trainers
- **WHEN** the user presses Connect for the trainer on a desktop build and a trainer is advertising nearby
- **THEN** the trainer appears in the found list by name, and choosing it connects it as the trainer

#### Scenario: Remembered trainer
- **WHEN** the user presses Reconnect for a trainer paired in a previous session and it is advertising
- **THEN** it connects without being picked from the list

### Requirement: No adapter on desktop
When a desktop computer has no Bluetooth adapter, or the adapter cannot be used, the system SHALL say so on the devices screen and offer the simulated trainer.

#### Scenario: Adapter missing
- **WHEN** the devices screen opens on a computer without a usable Bluetooth adapter
- **THEN** it says Bluetooth isn't available and the simulated trainer can still be used

### Requirement: Android Bluetooth
On Android, the system SHALL scan for nearby devices advertising Fitness Machine, Cycling Power, Cycling Speed and Cadence or Heart Rate services, list them by name, connect to the device the user picks, and exchange data with it like on the other platforms.

#### Scenario: Pairing on a tablet
- **WHEN** the user presses Connect for the trainer on Android and a trainer is advertising nearby
- **THEN** it appears in the found list, and choosing it connects it as the trainer

### Requirement: Android Bluetooth permissions
On Android, the system SHALL ask for the Bluetooth permissions it needs (nearby devices on Android 12 and later, location on older versions) before scanning. If the user refuses, it SHALL explain that Bluetooth can't be used without them and offer the simulated trainer.

#### Scenario: Permission refused
- **WHEN** the user refuses the nearby devices permission
- **THEN** the devices screen explains why Bluetooth is unavailable and the simulated trainer can still be used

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

### Requirement: Trainer held by another app
When another app holds control of the connected trainer, the trainer card SHALL say "Another app holds the trainer. You ride on its power; ERG comes back when it lets go." The trainer SHALL keep counting as connected and its live data SHALL keep being recorded.

#### Scenario: Card while held
- **WHEN** a connected trainer refuses control
- **THEN** its card shows the held message instead of the ready banner, and power keeps reaching the ride

### Requirement: Power spike filter
The system SHALL ignore any power reading above 3000 W and keep the previous power value instead.

#### Scenario: Glitchy power meter
- **GIVEN** the power meter reports 240 W
- **WHEN** its next reading is 65 000 W
- **THEN** live power stays 240 W and no sample above 3000 W is recorded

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

### Requirement: Calm reconnection
After an unexpected disconnection, the system SHALL try to reconnect the same device by itself, one attempt at a time, waiting 2, 4, 8 and 16 seconds between attempts and then 30 seconds, without a message per failed attempt. Except on the web, each attempt SHALL also listen for the device for 15 seconds, without showing a search, and SHALL connect as soon as it is heard. An OpenBikeControl controller that comes back under a new address SHALL be recognised by its name. It SHALL stop when the device is back, or when the user disconnects it or picks another device.

#### Scenario: Trainer sleeps and wakes
- **GIVEN** the trainer dropped and stays asleep for 2 minutes
- **WHEN** it wakes up
- **THEN** it is reconnected within 30 s, its mode and target are sent again, and the user is told it reconnected

#### Scenario: No hammering
- **WHEN** the trainer stays off for 10 minutes
- **THEN** no more than 25 connection attempts were made and no error message was shown for them

#### Scenario: User disconnects
- **WHEN** the user disconnects a device that is waiting to reconnect
- **THEN** no further attempt is made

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

### Requirement: Paired devices found by a scan
On desktop builds, a scan SHALL also list matching devices that the system already holds connected, even though they no longer advertise. A scan SHALL NOT disturb a device the app has already connected: its commands, such as ERG targets, SHALL keep reaching it.

#### Scenario: Reconnect a paired trainer
- **WHEN** the rider presses Reconnect for a remembered trainer that the system holds connected
- **THEN** it is found and connects without being removed from the system first

#### Scenario: Search while the trainer is connected
- **WHEN** the trainer is connected in ERG and the rider opens the devices screen or presses Reconnect, which starts a search
- **THEN** the next ERG target still reaches the trainer and is acknowledged, with no "Characteristic not found" error

### Requirement: Connection messages on every screen
Messages about devices SHALL be shown as notifications on whatever screen is open, not only on the devices and ride screens. A device that reconnected or a trainer that gave ERG control back SHALL be an ok notification. A device that disconnected SHALL be a warn notification. A refused device, a failed connection and a command the trainer rejected SHALL be error notifications. Quiet reconnection attempts SHALL still show nothing.

#### Scenario: Reconnected
- **WHEN** the trainer reconnects by itself while the rider is on the workouts screen
- **THEN** "<trainer> reconnected." is shown as an ok notification on the workouts screen

#### Scenario: Disconnected
- **WHEN** the heart rate strap drops during a ride
- **THEN** "<strap> disconnected." is shown as a warn notification

#### Scenario: Not a trainer
- **WHEN** the rider picks a device that exposes none of the app's services
- **THEN** the message saying what it is not is shown as an error notification

### Requirement: Stopped cadence
When a power meter that reports crank revolutions keeps sending data without a new crank revolution for 2.5 seconds, the system SHALL report a cadence of 0 until the next one. A power meter that reports no crank revolutions SHALL have no cadence rather than 0.

#### Scenario: Rider stops on a power meter
- **WHEN** a rider at 90 rpm stops, and the power meter keeps sending 0 W with the same crank revolution count
- **THEN** cadence reads 0 after 2.5 seconds and the ride auto-pauses

#### Scenario: Slow pedalling
- **WHEN** crank revolutions arrive every 2 seconds
- **THEN** cadence reads 30 rpm throughout

#### Scenario: Power meter without cadence
- **WHEN** a power meter sends 200 W with no crank data for 10 seconds
- **THEN** cadence stays absent

### Requirement: Heart rate of zero
The system SHALL treat a heart rate of 0 from a trainer or a strap as no reading, replacing any earlier value.

#### Scenario: Trainer without a heart rate source
- **WHEN** a trainer reports 200 W and a heart rate of 0
- **THEN** live power is 200 W and heart rate is absent from the display and the recording

#### Scenario: Reading lost
- **WHEN** a source that reported 140 bpm reports 0
- **THEN** heart rate becomes absent instead of staying at 140

### Requirement: Bounded connection attempts
Every attempt to connect to a device SHALL succeed or fail within 35 seconds on every platform. A failed attempt SHALL leave the device disconnected and ready to be tried again. The system SHALL NOT start a second attempt for a device while one is running.

#### Scenario: Picked device stops answering
- **WHEN** the rider picks a device that accepts the connection but never answers
- **THEN** within 35 seconds an error notification is shown and the device can be picked again

#### Scenario: Remembered device that is off
- **WHEN** a dropped device stays off and its next retry comes due while an attempt is still running
- **THEN** no second attempt is started, and retries continue after the running one fails

### Requirement: Unresponsive device
On desktop and web, when a connected device leaves a command unanswered for 5 seconds, the system SHALL disconnect it, tell the rider once that it disconnected, and reconnect it as after any unexpected disconnection.

#### Scenario: Trainer stops taking commands
- **WHEN** a trainer leaves an ERG target unanswered for 5 seconds during a ride
- **THEN** the rider is told once that it disconnected, and a reconnection is tried 2 seconds later

### Requirement: Devices don't hold each other up
On desktop, connecting to one device SHALL NOT delay the commands or data of the devices already connected.

#### Scenario: Strap that is off during a workout
- **WHEN** the trainer is in ERG and the app is trying to reconnect a heart rate strap that is off
- **THEN** a new ERG target reaches the trainer without waiting for that attempt to end

### Requirement: Search while connecting on Linux
On Linux, the system SHALL pause a running search while it connects to a device, and resume it afterwards if the rider still wants it. While a search runs, an automatic attempt SHALL only be made for a device the search can see or the system already holds connected.

#### Scenario: Reconnecting during a search
- **WHEN** a search is running and a remembered trainer that is awake is reconnected
- **THEN** the search pauses for the connection, then goes on listing devices without repeating those already listed

#### Scenario: Search stopped meanwhile
- **WHEN** the rider stops the search while a connection is being made
- **THEN** the search does not resume

#### Scenario: Sleeping device during a search
- **WHEN** a remembered strap is off and the rider searches for a trainer
- **THEN** the search is not paused for the strap, and the strap is tried again later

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

### Requirement: Tacx FE-C trainers
A device that exposes Tacx's FE-C service and no FTMS SHALL be used as a controllable trainer, everywhere an FTMS trainer would be, including virtual shifting. A device that exposes both SHALL be used through FTMS only.

#### Scenario: Older Tacx trainer
- **WHEN** the rider picks a trainer that exposes Tacx's FE-C service and Cycling Power, and no FTMS
- **THEN** it takes the trainer slot with "ERG and simulation supported", and the Virtual shifting switch is shown

#### Scenario: Trainer with both
- **WHEN** a trainer exposes FTMS and Tacx's FE-C service
- **THEN** only FTMS is used to read and control it

### Requirement: Tacx FE-C live data
From a Tacx FE-C trainer the system SHALL read speed and heart rate from general data messages, and cadence and power from trainer data messages. It SHALL ignore values the trainer marks as invalid and messages it can't read. A reading these messages don't supply SHALL come from the trainer's Cycling Power service when it has one.

#### Scenario: Trainer data
- **WHEN** the trainer reports 90 rpm and 250 W
- **THEN** live cadence is 90 rpm and live power 250 W

#### Scenario: Invalid cadence
- **WHEN** the trainer reports 250 W and marks cadence as invalid
- **THEN** live power is 250 W and that message gives no cadence

#### Scenario: No power in the trainer's messages
- **WHEN** the trainer marks power as invalid and its Cycling Power service reports 180 W
- **THEN** live power is 180 W

#### Scenario: Both report power
- **WHEN** the trainer's messages report 200 W and its Cycling Power service 204 W
- **THEN** live power is 200 W

#### Scenario: Unreadable message
- **WHEN** a message is cut short or doesn't start as an ANT message
- **THEN** it is ignored and the live values don't change

#### Scenario: Drop during a ride
- **WHEN** a Tacx FE-C trainer drops during an ERG block and reconnects
- **THEN** it receives the weight and the current target again
