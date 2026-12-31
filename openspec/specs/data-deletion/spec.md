# data-deletion Specification

## Purpose

Lets a rider erase their history, or everything the app keeps on the device.

## Requirements

### Requirement: Delete history
The app SHALL delete all rides and the climb and sprint bests of the active rider, after a confirmation that names the rider and gives the number of rides. Other riders, the profile, workouts and routes SHALL stay, and so SHALL an unfinished ride.

#### Scenario: One of two riders
- **GIVEN** Anna is active with 5 rides and Ben has 3
- **WHEN** the rider deletes the history and confirms
- **THEN** Anna's History is empty, her profile and workouts are unchanged, and Ben has 3 rides

#### Scenario: Cancel
- **WHEN** the rider cancels the confirmation
- **THEN** nothing changes

### Requirement: Delete all data
The app SHALL delete every rider, ride, workout, imported or drawn route, map pack, remembered device, graphics setting and the auto backup setting, after a confirmation that says it can't be undone and suggests a backup first. Backup files saved elsewhere SHALL stay. The app SHALL then be as on first launch and start the first-run tour. If something can't be deleted, a message SHALL say so.

#### Scenario: Everything goes
- **GIVEN** two riders, a map pack and auto backup on
- **WHEN** the rider deletes all data and confirms
- **THEN** "Who's riding?" opens as step 1 of the tour with only the default "Rider", no map pack is installed and auto backup is off

#### Scenario: Cancel
- **WHEN** the rider cancels the confirmation
- **THEN** nothing changes
