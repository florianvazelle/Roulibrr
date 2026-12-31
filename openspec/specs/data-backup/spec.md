# data-backup Specification

## Purpose

A copy of the riders' data in one file, made by hand or after each ride, that can be brought back on this device or another one.

## Requirements

### Requirement: Back up
The app SHALL make one `.zip` holding every rider with their settings, rides, best times, workouts and favourites, and the imported and drawn routes, and hand it to the rider as it does an exported ride. It SHALL NOT hold map packs, Bluetooth devices, graphics settings, the auto backup setting or an unfinished ride. The screen SHALL say that map packs are not included. Files that can't be read SHALL be left out and counted in a message.

#### Scenario: Two riders
- **GIVEN** Anna and Ben each have rides, and one route was imported
- **WHEN** the rider makes a backup
- **THEN** the file holds both riders' data and the route, and no map pack

#### Scenario: Unreadable ride
- **GIVEN** one ride file is damaged
- **WHEN** the rider makes a backup
- **THEN** the backup is made without it, can be imported, and a message says 1 file was left out

### Requirement: Backup checked before import
The app SHALL check the whole file before changing anything: that it is a Roulibrr backup of a known format, that it holds only files a backup can hold, that they can be read, and that its riders are valid and no more than the app allows. A file that fails SHALL be refused with a message, and one made by a newer format SHALL say that a newer version of Roulibrr is needed.

#### Scenario: Not a backup
- **WHEN** the rider picks another `.zip`
- **THEN** a message says it is not a usable backup and nothing changes

#### Scenario: Path outside the data folder
- **WHEN** the file holds an entry named `../evil.json`
- **THEN** it is refused and nothing is written

#### Scenario: Newer format
- **WHEN** the backup has a higher format number
- **THEN** the message says it needs a newer version of Roulibrr

### Requirement: Import replaces the data
After the check, the app SHALL ask for confirmation, saying how many riders, rides and routes the backup holds and that it replaces all riders, rides, workouts and routes on this device. On confirmation it SHALL replace them, activate the backup's active rider and open Home. Map packs, devices and graphics settings on the device SHALL stay.

#### Scenario: Import on a new device
- **GIVEN** a backup of Anna and Ben
- **WHEN** the rider imports it and confirms
- **THEN** Home opens with the backup's active rider, and both riders have their rides

#### Scenario: Cancel
- **WHEN** the rider cancels the confirmation
- **THEN** nothing changes

### Requirement: Failed import keeps the old data
If an import fails or the app closes partway, the data from before the import SHALL be back, at once or at the next start.

#### Scenario: Write failure
- **WHEN** a file can't be put in place during the import
- **THEN** the old data is back and a message says the import failed

#### Scenario: Closed during the import
- **GIVEN** the app was closed while it was replacing the data
- **WHEN** it starts again
- **THEN** the data from before the import is there

### Requirement: Auto backup
Auto backup SHALL be off until the rider picks a folder, and picking one SHALL write a first backup there. While on, the app SHALL write a backup to that folder after each saved ride, one file per day of the week, replacing that day's earlier one. The setting SHALL belong to the device, not to a rider. It SHALL be offered on desktop and Android, and not on the web. A demo SHALL NOT start one.

#### Scenario: After a ride
- **GIVEN** auto backup is on
- **WHEN** the rider saves a ride
- **THEN** the folder holds a backup with that ride

#### Scenario: Two rides in a day
- **WHEN** the rider saves two rides on the same day
- **THEN** the folder holds one backup for that day, with both rides

#### Scenario: Turn off
- **WHEN** the rider turns auto backup off and saves a ride
- **THEN** no backup is written, and the earlier files stay in the folder

### Requirement: Auto backup result
The screen SHALL show the folder and when the last backup was written. When one fails, the ride SHALL still be saved, a notification SHALL say so, and the screen SHALL say so until one succeeds.

#### Scenario: Folder gone
- **GIVEN** the chosen folder was removed
- **WHEN** the rider saves a ride
- **THEN** the ride is in History and a notification says the auto backup failed
