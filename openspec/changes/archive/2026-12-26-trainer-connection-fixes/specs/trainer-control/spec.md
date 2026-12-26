# Spec Delta

## ADDED Requirements

### Requirement: Calibration without an answer
When the trainer sends no reply within 10 seconds of a calibration request, or nothing more about the calibration for 120 seconds after its last reply or status, the system SHALL end the calibration, tell the rider that the trainer didn't answer, and resume the control mode at once.

#### Scenario: Trainer never replies
- **WHEN** the rider presses Calibrate during simulation and the trainer sends no reply for 10 seconds
- **THEN** an error notification says the trainer didn't answer, and the trainer receives simulation commands again

#### Scenario: Slow spin-down
- **WHEN** the trainer accepts, reports stop pedalling 100 seconds later, and reports success 100 seconds after that
- **THEN** the rider sees "Calibration done" and no timeout message

#### Scenario: Trainer goes silent part-way
- **WHEN** the trainer accepts the calibration and then reports nothing about it for 120 seconds
- **THEN** the calibration ends with the same message and the control mode resumes

#### Scenario: Trainer drops while calibrating
- **WHEN** the trainer disconnects during a calibration
- **THEN** the rider is told it disconnected, with no calibration message after it
