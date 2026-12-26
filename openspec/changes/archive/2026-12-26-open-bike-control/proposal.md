# Proposal

## Why

The controller slot only accepts Zwift controllers, whose protocol is closed and reverse engineered. OpenBikeControl is an open Bluetooth protocol for handlebar buttons, sent today by the BikeControl app (which bridges many other controllers) and built into the first hardware. Supporting it opens the slot to all of them with one small decoder.

## What Changes

- A Bluetooth controller that offers the OpenBikeControl service is found by Search on desktop, Android and the web, connects into the existing controller slot, and is remembered and reconnected like a Zwift controller.
- Its buttons do the shared controller actions: Shift Up and Increase Difficulty are "harder", Shift Down and Decrease Difficulty are "easier", plus Pause, Resume, Lap and Camera View. Other buttons do nothing.
- One action per press, however many button ids the controller sends for it. Holding a button does not repeat. A button already held when the controller connects does nothing.
- The buttons of a smart bike that offers the service beside its trainer service (the Stages SB200) work too. It stays the trainer, controlled as before, and a separate controller can still be connected.
- After connecting, the app tells the controller its name, its version and the buttons it uses, as the protocol recommends. Nothing about the rider is sent.
- The Devices screen says what the controller's buttons do. The README names OpenBikeControl next to Zwift.

Out of scope: the protocol's network (mDNS/TCP) transport, vibration feedback, analog inputs (steering, brakes, direct gear choice), menu navigation, skipping a workout step, changing what a button does inside the app, and more than one controller at a time beside the trainer.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `ride-controllers`: pairing accepts OpenBikeControl controllers; new requirements for their buttons, those of a trainer, the app information they receive and the help shown for them.
- `device-discovery`: the OpenBikeControl service also puts a device in the controller slot.

## Impact

- Depends on `controller-actions`, applied earlier, for the shared actions `harder`, `easier`, `pause`, `lap`, `camera`; adds `resume` to them.
- Code: new `scripts/obc_buttons.gd`; `scripts/ble_device.gd`, `scripts/zwift_controller.gd`, `scripts/trainer_service.gd`, `scripts/ble_log.gd`, `scripts/web_ble_backend.gd`, `native/ble/src/lib.rs`, `RoulibrrBlePlugin.kt`, `_do_action` in `scenes/ride_screen.gd`, and the controller tile's text in `scenes/devices_screen.gd`.
- Rebuilt binaries: `bin/libroulibrr_ble.so` and `addons/roulibrr_ble_android/bin/roulibrr-ble-release.aar`.
- The Bluetooth log's rules, from `bluetooth-log`.
- Tests in `tests/test_trainer.gd`, `tests/ui_check.gd` and `tests/hud_fit_check.gd`, texts in 7 languages, README. The website is a follow-up.
- No new dependency and no new setting.
