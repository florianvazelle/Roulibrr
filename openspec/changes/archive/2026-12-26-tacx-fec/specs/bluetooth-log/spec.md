# Spec Delta

## ADDED Requirements

### Requirement: Tacx FE-C messages in the log
The log SHALL hold messages to and from a Tacx FE-C trainer in full, with heart rate, the rider's weight and the trainer's serial number masked before recording, along with anything in the message that would reveal them.

#### Scenario: Power problem
- **WHEN** a Tacx FE-C trainer sends cadence and power
- **THEN** the whole message is in the log

#### Scenario: Personal values
- **WHEN** the app sends the rider's weight, or the trainer sends a heart rate or its serial number
- **THEN** the log shows the message with those bytes and its checksum masked
