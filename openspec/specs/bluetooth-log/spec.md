# bluetooth-log Specification

## Purpose

Lets a rider hand the developers a readable record of what the app and their Bluetooth devices said to each other, without exposing personal data and without the app sending anything.

## Requirements

### Requirement: Bluetooth activity recorded
While the app is open, the system SHALL record searches, devices found, connection attempts (including automatic ones), discovered services, bytes received, bytes the app asked to send, errors, disconnections and changes in Bluetooth availability. Each entry SHALL carry the seconds since the app started, in the order things happened. This SHALL work on every platform with Bluetooth, without the rider turning anything on.

#### Scenario: Trainer rejects a command
- **WHEN** the app sends a trainer a command and the trainer answers that it failed
- **THEN** the log has the bytes sent, followed by the bytes of the answer, both with the device's label, the characteristic and the time

#### Scenario: Drop and reconnection
- **WHEN** a connected trainer drops, two reconnection attempts fail and the third succeeds
- **THEN** the log has the disconnection, the three attempts, the errors reported and the new connection with its services

### Requirement: Bounded log
The log SHALL never exceed 2.5 MB. When it is full, it SHALL keep its beginning, where devices are first set up, and at least the latest 1 MB, and the file SHALL show where entries were left out. Recording SHALL NOT cause a visible drop in frame rate.

#### Scenario: Very long ride
- **WHEN** more messages arrive than the log can hold
- **THEN** the saved file is under 2.5 MB, has the first connection and the latest message, and marks the gap between them

### Requirement: Device identity masked
Before recording, the system SHALL replace device addresses and system identifiers with labels such as `d1` that stay the same until the app closes, also inside error texts. It SHALL mask every word of a device name that is not a known brand, model or device word, for nearby devices as well as connected ones.

#### Scenario: Personalised name
- **WHEN** a device named "Florian's KICKR CORE 5A3F" is found
- **THEN** the log has "KICKR CORE", and neither "Florian" nor "5A3F"

#### Scenario: Address in an error
- **WHEN** an error text from the system contains a Bluetooth address
- **THEN** the log has the device's label or a mask in its place

### Requirement: Heart rate masked
Before recording, the system SHALL mask heart rate values and beat intervals, whether they come from a strap or inside a trainer's data.

#### Scenario: Heart rate strap
- **WHEN** a strap sends 142 bpm with beat intervals
- **THEN** the log shows that a message of that length arrived, with its flags, and the other bytes masked

#### Scenario: Heart rate inside trainer data
- **WHEN** a trainer sends power, cadence and heart rate in one message
- **THEN** only the heart rate byte is masked

### Requirement: Unknown messages shortened
For messages the app has no masking rule for, the log SHALL hold only the first 10 bytes and the length.

#### Scenario: Long vendor message
- **WHEN** a ride controller sends a 40-byte message
- **THEN** the log shows its first 10 bytes and that it had 40

### Requirement: No rider data
The log SHALL NOT contain the rider's profile name, weight or FTP, route names, positions, or the content of any saved ride.

#### Scenario: Log saved after a ride
- **WHEN** a rider with a named profile rides a route and saves the log
- **THEN** neither the profile name nor the route's name or positions are in the file

### Requirement: Rider saves the log
The Devices screen SHALL offer "Save Bluetooth log" wherever the build supports Bluetooth, also when the adapter is unavailable. Pressing it SHALL first explain what the file contains, what is left out, and that the app sends nothing. Only when the rider confirms SHALL it hand over a text file, the same way as an exported ride on that platform. The app SHALL NOT send the log anywhere by itself.

#### Scenario: Save on desktop
- **WHEN** the rider presses "Save Bluetooth log" and then "Save" on a desktop build
- **THEN** a save dialog opens with a name such as `bluetooth-log-2026-12-26-1805.txt`

#### Scenario: Save on Android and on the web
- **WHEN** the rider confirms on Android or in the web build
- **THEN** the file is saved to Downloads and the rider is told so, or the browser downloads it

#### Scenario: Cancelled
- **WHEN** the rider cancels the explanation or the save dialog
- **THEN** no file is written and no error is shown

#### Scenario: Small window
- **WHEN** the explanation is open in an 800×480 window, in any language
- **THEN** its whole text and both buttons can be reached

### Requirement: File header
The file SHALL start with the app version, the platform and its version, the device model on Android or the browser on the web, and a short key to the entries.

#### Scenario: Reading a report
- **WHEN** a developer opens a log saved on Android
- **THEN** the first lines give the app version, the Android version and the phone or tablet model

### Requirement: Tacx FE-C messages in the log
The log SHALL hold messages to and from a Tacx FE-C trainer in full, with heart rate, the rider's weight and the trainer's serial number masked before recording, along with anything in the message that would reveal them.

#### Scenario: Power problem
- **WHEN** a Tacx FE-C trainer sends cadence and power
- **THEN** the whole message is in the log

#### Scenario: Personal values
- **WHEN** the app sends the rider's weight, or the trainer sends a heart rate or its serial number
- **THEN** the log shows the message with those bytes and its checksum masked
