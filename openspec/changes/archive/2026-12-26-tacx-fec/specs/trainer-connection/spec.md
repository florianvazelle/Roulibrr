# Spec Delta

## ADDED Requirements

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
