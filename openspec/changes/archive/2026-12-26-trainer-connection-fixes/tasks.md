# Tasks

Run the suite as `timeout 500 godot --headless -s tests/run_tests.gd > log 2>&1`, then check `grep -E "FAIL|failure" log` is empty. New GDScript tests go in `tests/test_trainer.gd`, with `FakeBackend`, `_service` and `_clocked`.

`cargo` is not on PATH, and the flake's dev shell has no `pkg-config` or `dbus`. Run Rust commands from the repo root as `nix-shell -p just cargo rustc pkg-config dbus --run '…'`.

## 1. Live data

- [x] 1.1 In `scripts/ble_device.gd`, set cadence to 0 after 2.5 s without a new crank event (design decision 1). Verify with a faked clock and a recorder: after 90 rpm, repeating the last crank data at 0 W keeps 90 at 2.4 s, gives 0 at 2.5 s and auto-pauses the ride; turning again gives a cadence; one turn every 2 s stays at 30 rpm; a meter without crank data has no cadence after 10 s.
- [x] 1.2 In `scripts/ble_protocol.gd`, return null for a heart rate of 0 in `parse_indoor_bike_data` and `parse_heart_rate` (decision 3). Verify with tests: FTMS 140 then 0 leaves `live_values().hr` null with power unchanged; a strap sending 140 then 0 does the same; the existing parser tests pass.
- [x] 1.3 Remove both `[click-debug]` prints from `scripts/zwift_controller.gd`. Verify `grep -rn "click-debug" scripts` finds nothing and the Zwift tests pass.

## 2. Calibration

- [x] 2.1 In `scripts/ble_device.gd`, end a calibration after 10 s without a reply or 120 s without news, emit `failed`, and clear `calibrating` in `on_disconnected` (decision 2). Add "Calibration stopped: the trainer didn't answer. Try again." to `assets/i18n/strings.csv` in all 7 languages beside the other calibration texts, then run `godot --headless --import`. Verify with a faked clock: no reply sends nothing at 9.9 s, and at 10 s gives one error message and a simulation command; accept, stop pedalling at 100 s and success at 200 s ends with "Calibration done" and no error; accept then silence ends 120 s later; a disconnection while calibrating gives only the disconnected message; a calibration asked while control is held is not sent once control is granted after the timeout; `test_calibration` and `test_language.gd` pass.

## 3. Desktop library (`native/ble`)

- [x] 3.1 In `src/lib.rs`, gather the worker's state in one struct and run connections in their own task, with the `connecting` set and a done channel (decision 4). Verify `cargo build --release` in `native/ble` gives no warning.
- [x] 3.2 Add the `time` feature to `tokio` in `Cargo.toml`, the timeout helper, and the limits and disconnects of decision 5. Verify with a `#[tokio::test]` that a future that never ends returns the stalled error, and one that ends returns its value.
- [x] 3.3 Add the Linux scan pause and `may_connect` (decision 6). Verify with a unit test: no search allows any device; a search, running or paused, allows a connected or seen device and refuses an unseen one; systems other than Linux always allow.
- [x] 3.4 Run `cargo test --release` on Ubuntu in the Bluetooth job of `.github/workflows/native.yml`, as the router job does. Verify the same command passes locally in `native/ble`.
- [x] 3.5 Rebuild the tracked library with `nix-shell -p just cargo rustc pkg-config dbus --run 'just ble'`. Verify `bin/libroulibrr_ble.so` changed and a headless start of the app reports no extension error.
- [x] 3.6 Cover what the service does with these events in `tests/test_trainer.gd`: `disconnected` followed by `failed` for the same trainer gives only "KICKR disconnected.", then one connection request 2 s later.

## 4. Web and Android

- [x] 4.1 In the shim in `scripts/web_ble_backend.gd`, add the limits, the `opening` flag and the `chars` reset (decision 8). Verify with a throwaway Node script in the scratchpad that runs the shim against a fake `navigator.bluetooth`: a connection that never settles gives one `failed` after 20 s, a second `open` meanwhile does nothing, a write that never settles disconnects after 5 s and a second device's write then goes through, and a reopened device fetches its characteristics again.
- [x] 4.2 In `RoulibrrBlePlugin.kt`, add the `opening` set, the 30 s limit and the `failed` events (decision 7), then rebuild with `just android-plugin`. Verify the build passes, the `.aar` in `addons/roulibrr_ble_android/bin/` changed, and the existing Android tests pass.

## 5. Integration

- [x] 5.1 Run `just test` and `openspec validate trainer-connection-fixes --strict`. Verify both pass.

## 6. On real hardware (needs the rider)

- [ ] 6.1 **Hardware, Linux:** start the app with the trainer awake and a remembered strap off. Verify the trainer connects, a search lists other devices meanwhile, and ERG targets in a workout arrive with no pause of several seconds while the strap is retried.
- [ ] 6.2 **Hardware, Linux:** switch the trainer off mid-ride, then on again after a minute. Verify it reconnects by itself, also with the devices screen searching.
- [ ] 6.3 **Hardware, FTMS trainer with spin-down:** calibrate once normally and note how long each phase takes against the 10 s and 120 s limits. Calibrate again without pedalling and verify the message and that resistance returns.
- [ ] 6.4 **Hardware, power meter with cadence:** stop pedalling. Verify cadence drops to 0 and the ride pauses.
- [ ] 6.5 **Hardware, Android and Chrome:** pick a trainer, then switch it off while it connects. Verify "Connecting" ends with an error within 35 s and a second try works.
