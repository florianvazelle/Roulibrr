# data-help Specification

## Purpose

One screen, opened from Home, for help, support, the rider's data, and what the app is made of.

## Requirements

### Requirement: Data & Help on Home
Home SHALL have one "Data & Help" button in place of Credits and User guide. It SHALL open the Data & Help screen, whose Back returns to Home. Try the demo and the version SHALL stay on Home.

#### Scenario: Open the screen
- **WHEN** the rider presses Data & Help on Home
- **THEN** a screen opens with About, Support, Credits and Data

### Requirement: Links
The screen SHALL open these in the browser, only when the rider presses them: the user guide, a new bug report, a new feature request and the source code.

#### Scenario: Report an issue
- **WHEN** the rider presses Report an issue
- **THEN** the project's new issue page opens in the browser, labelled as a bug

### Requirement: Credits from Data & Help
The Data & Help screen SHALL open the credits screen, whose Back SHALL return to Data & Help.

#### Scenario: Credits and back
- **WHEN** the rider opens Credits and presses Back
- **THEN** Data & Help is shown
