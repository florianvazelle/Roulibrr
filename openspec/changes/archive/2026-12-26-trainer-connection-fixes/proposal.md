# Proposal

## Why

Several faults make a ride hang on to stale data or lose the trainer. Three were reproduced with a script: cadence sticks after stopping on a power meter, so the ride never auto-pauses; an unanswered calibration blocks trainer control for the rest of the session; and a heart rate of 0 from a trainer is recorded as a reading. Reading the Bluetooth code showed more: one device that stops answering can hold up every other device, and on Linux the app connects while scanning, which BlueZ may abort.

## What Changes

- Cadence from a power meter drops to 0 after 2.5 seconds without a new crank turn.
- A calibration the trainer stops answering ends by itself: after 10 seconds with no reply at all, or 2 minutes without news once it has replied. The rider is told and trainer control resumes.
- A heart rate of 0, from a trainer or a strap, counts as no reading.
- Every connection attempt ends, in success or failure, within 35 seconds on every platform. A second attempt for the same device is not started while one is running.
- On desktop, connecting to one device no longer delays commands to the others.
- On desktop and web, a device that leaves a command unanswered for 5 seconds is disconnected and goes through the existing calm reconnection.
- On Linux, the search pauses while a connection is made and resumes after it. While a search runs, automatic attempts only go to devices it can see, so a sleeping device doesn't keep the search paused.
- The leftover `[click-debug]` prints are removed.

Not changed: the reconnection delays, the 30-second search, and how devices fill their slots.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `trainer-connection`: stopped cadence, heart rate of 0, bounded connection attempts, unresponsive devices, and searching while connecting.
- `trainer-control`: a calibration the trainer doesn't answer.

## Impact

- Code: `scripts/ble_protocol.gd`, `scripts/ble_device.gd`, `scripts/web_ble_backend.gd`, `scripts/zwift_controller.gd`, `native/ble/src/lib.rs`, and the Android plugin's `RoulibrrBlePlugin.kt`. `scripts/trainer_service.gd` needs no change.
- Tests: `tests/test_trainer.gd`, plus the first unit tests in `native/ble`, run by `.github/workflows/native.yml`.
- Two tracked binaries are rebuilt: `bin/libroulibrr_ble.so` and `addons/roulibrr_ble_android/bin/roulibrr-ble-release.aar`.
- One new text in 7 languages.
- No new dependency: the existing `tokio` one gains its `time` feature.
