# Spec Delta

## ADDED Requirements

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
