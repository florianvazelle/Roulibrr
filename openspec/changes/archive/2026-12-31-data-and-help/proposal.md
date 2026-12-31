# Proposal

## Why

With no account, a lost or replaced device loses every ride: there is no backup. There is also no way to delete everything, or to reach the project to report a problem. Home spends two corner buttons on Credits and the user guide, and has no place for the rest.

## What Changes

- Home's Credits and User guide buttons become one **Data & Help** button. Try the demo and the version stay.
- It opens a new screen with About (user guide, source code), Support (report an issue, suggest a feature), Credits and Data. The credits screen stays as it is, opened from here, and its Back returns here.
- **Back up**: one `.zip` of every rider's data and the imported and drawn routes.
- **Import a backup**: checked in full, then confirmed, then it replaces what is on the device. If a step fails, the old data comes back.
- **Auto backup**: off by default; writes a backup to a chosen folder after each saved ride and keeps the last 7 days with a ride. Desktop and Android.
- **Delete history**: the active rider's rides and best times.
- **Delete all data**: everything the app keeps; it then starts as on first launch.
- Deleting a rider now also deletes their sprint bests, which were left behind.

Out of scope: map packs in the backup (hundreds of MB, and they can be imported again), merging a backup with the data on the device, a backup of one rider, sync between devices, other schedules, and auto backup on the web, where a page has no folder to write to.

## Capabilities

### New Capabilities

- `data-help`: the Data & Help screen and its links.
- `data-backup`: making, importing and automatically writing a backup.
- `data-deletion`: deleting a rider's history, or everything.

### Modified Capabilities

- `bike-catalog`: "Credits": the credits screen is reached from Data & Help.
- `first-run-tour`: "Tour runs once": the tour starts again after all data is deleted.

## Impact

- `scripts/backup.gd` (new), `scripts/rider_profile.gd` (`sprints.json`, recovery at startup), `scripts/file_picker.gd` (pick a folder).
- `scenes/data_help.gd` and `.tscn` (new), `scenes/credits.gd`, `scenes/main_menu.gd`, `scenes/ride_report.gd`.
- `assets/i18n/strings.csv`: new strings in 7 languages.
- `tests/`: `test_backup.gd` (new), `test_profile.gd`, `ui_check.gd`, `rider_defaults.gd`.
- README and website: the Home screenshot and the user guide. Design canvas generator: the Home corner.
