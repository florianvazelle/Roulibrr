# Spec Delta

## MODIFIED Requirements

### Requirement: Tour runs once
Once a rider has been picked or added on step 1, the tour SHALL be recorded as done and SHALL NOT start on later launches, even if steps 2 or 3 were skipped. Deleting all data SHALL erase that record and start the tour again.

#### Scenario: Quit after step 1
- **GIVEN** the rider picked a profile on step 1 and closed the app on Devices
- **WHEN** the app starts again
- **THEN** it opens as a toured install

#### Scenario: After deleting all data
- **WHEN** the rider deletes all data
- **THEN** the tour starts at step 1
