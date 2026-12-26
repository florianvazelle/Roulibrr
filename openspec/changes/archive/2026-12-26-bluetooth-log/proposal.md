# Proposal

## Why

When a trainer misbehaves, a rider can only describe it in words, and the developers own few of the trainers riders use. A record of what the app and the device said to each other shows whether the problem is the connection, the trainer's answers or the app.

## What Changes

- The app keeps a Bluetooth log in memory while it is open: searches, devices found, connections, discovered services, bytes received and sent (so also the trainer's answers to commands), errors, drops and reconnection attempts.
- It works the same on desktop, Android and the web, and its size is capped at about 2.3 MB however long the ride.
- A "Save Bluetooth log" button on the Devices screen explains what is inside, then saves a text file with the existing file delivery: a save dialog on desktop, Downloads on Android, a browser download on the web.
- The file starts with the app version and the platform.
- Heart rates, Bluetooth addresses and personal words in device names are left out before anything is recorded.

Not in this change: any upload, a log kept after the app closes, an automatic summary, and a report form. Rides on the simulated trainer have no Bluetooth to log.

## Capabilities

### New Capabilities

- `bluetooth-log`: what is recorded about Bluetooth devices, what is masked, how it is bounded, and how the rider gets the file.

### Modified Capabilities

None. File delivery follows `activity-export` unchanged.

## Impact

- Code: new `scripts/ble_log.gd`; `scripts/ble_backend.gd` and its three platform versions (`native_`, `android_`, `web_ble_backend.gd`); `scripts/ble_protocol.gd`; `scripts/activity_export.gd` (file name prefix); `scenes/devices_screen.gd`.
- Tests: the fake backends in `tests/test_trainer.gd` and `tests/world_load_check.gd`, new cases in `tests/test_trainer.gd` and `tests/ui_check.gd`.
- Texts in 7 languages, the README and the website's user guide.
- No change to the native libraries and no new dependency.
