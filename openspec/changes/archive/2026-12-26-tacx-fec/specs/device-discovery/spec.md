# Spec Delta

## ADDED Requirements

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
