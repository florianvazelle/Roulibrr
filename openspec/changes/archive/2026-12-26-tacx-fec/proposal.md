# Proposal

## Why

Older Tacx trainers (Vortex, Neo, Neo 2, NEO 2T, Bushido, Genius, Flow) have no FTMS. The app sees them as power meters at best and can't control them, while the supported trainers list wrongly promises FTMS for two of them. They do take commands over Bluetooth, through Tacx's own service carrying ANT+ FE-C messages.

## What Changes

- A trainer with Tacx's FE-C service and no FTMS becomes a controllable trainer: power, cadence, speed and heart rate are read from it, and ERG, road grade, virtual gears, freewheeling and grade difficulty work as on an FTMS trainer.
- The trainer is told the rider and bike weight when it connects, when the weight changes, and when it asks.
- When Tacx's messages carry no power, the trainer's standard Cycling Power service is used instead.
- Searches also look for Tacx's service, on desktop, Android and the web.
- No Calibrate button for these trainers. The trainer details say to use the maker's app.
- The Bluetooth log records these messages in full, with heart rate, weight and serial number masked.
- Supported trainers list: corrected notes for the Vortex Smart and NEO 2T Smart, five models added, none marked Tested.

Not changed: trainers with FTMS, even if they also have Tacx's service (Flux S, Flux 2). The Satori Smart stays "Power only", since its resistance is set by hand.

Out of scope: ANT+ USB sticks, spin-down over FE-C, road feel and other Neo extras.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `trainer-connection`: Tacx FE-C trainers as controllable trainers, and what is read from them.
- `trainer-control`: how they are controlled, the weight they are told, and no calibration.
- `device-discovery`: searches and slots include Tacx's service.
- `supported-trainers`: notes for Tacx trainers without FTMS.
- `bluetooth-log`: masking for the new messages.

## Impact

- Code: `scripts/ble_protocol.gd`, `scripts/ble_device.gd`, `scripts/trainer_service.gd` (the accepted services and the weight only), `scripts/ble_log.gd`, `scripts/web_ble_backend.gd`, `native/ble/src/lib.rs`, `RoulibrrBlePlugin.kt`, `scenes/devices_screen.gd`.
- Rebuilt binaries: `bin/libroulibrr_ble.so` and the Android plugin's `.aar`.
- Data and texts: `data/trainers.json`, one new note in 7 languages, README, website user guide.
- Applies after `trainer-connection-fixes`, `sensor-merging`, `bluetooth-log` and `free-ride-erg`.
- No new dependency. No settings or file format change.
