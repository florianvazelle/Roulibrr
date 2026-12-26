# Tasks

Apply after `trainer-connection-fixes`. Run the suite as `timeout 500 godot --headless -s tests/run_tests.gd > log 2>&1`, then check `grep -E "FAIL|failure" log` is empty. New tests go in `tests/test_trainer.gd`, on its fake backend and faked clock.

## 1. Decoding and freshness

- [x] 1.1 In `scripts/ble_protocol.gd`, add `SPEED_CADENCE := "1816"`, `SPEED_CADENCE_MEASUREMENT := "2a5b"` and `parse_speed_cadence` (design decision 8). Verify with tests: crank only, wheel and crank, wheel only, a truncated packet, and 90 rpm across the 65536 wrap of both crank counters.
- [x] 1.2 In `scripts/ble_device.gd`, route every reading through `_store` with a stamp per reading, move the 0–3000 W filter there, and add `reading(key, now)` (decision 4). Verify with tests: a value is null 3 s after its last packet and after a disconnection, control point replies don't refresh it, repeated crank counters give 0 rpm rather than null, and the spike test still passes.
- [x] 1.3 Read Cycling Power on FTMS trainers for keys the bike data lacks (decision 7). Verify with tests: speed-only bike data plus 180 W over `2a63` gives 180 W, bike data at 200 W wins over 204 W, and the trainer stays controllable.
- [x] 1.4 Subscribe to and decode speed and cadence sensors, sharing the crank function with Cycling Power, with the speed-only mark and its label in `kind_label()` (decision 8). Verify with tests: 90 rpm for cadence-only and combined packets; 0 rpm after 2.5 s without a crank event; wheel-only packets give no cadence and the speed-only label; a device with both Cycling Power and Speed and Cadence subscribes to `2a63` only.

## 2. Slots and merging in `scripts/trainer_service.gd`

- [x] 2.1 Add the two slots, the kind-to-variable map, `device(kind)`, `main_device()`, the new `WANTED` and `KIND_NAMES`, and the slot choice (decisions 1 and 2). Change the refusal text to "%s is not a trainer, sensor or controller." Update `test_power_only`, `test_unknown_device_refused` and the kinds in `test_search_lists_every_kind`, and turn `test_power_meter_replaces_trainer` into one where both stay connected. Verify with tests: a second power meter replaces the first and leaves the trainer; a device with FTMS picked through a power scan becomes the trainer; a strap picked through a trainer scan is still refused.
- [x] 2.2 Handle remembered devices (decision 3). Verify with tests: all five kinds are tried at start; an old file with a power meter under `trainer` ends with it under `power` only, both at start and through a trainer scan; a different device with the same id but another name leaves the `trainer` entry alone; each new kind reconnects into its own slot after a drop.
- [x] 2.3 Merge in `live_values()`, redefine `is_quiet()`, and feed the recorder from `main_device()` (decision 5). Verify with tests: every order in the spec, fallback at 3 s and return on the next packet for power, cadence and heart rate, `is_quiet()` false while the trainer covers for the power meter and true when neither sends, and recorded samples that follow the fallback.
- [x] 2.4 Keep the simulated trainer exclusive with a power meter and ignore the cadence sensor with it (decision 6). Verify with tests: each replaces the other, power meter retries stop, and a cadence sensor changes neither simulated cadence nor power.
- [x] 2.5 Use the merged cadence in the ERG ramp, ignore an absent one, and reset the ramp when a trainer connects (decision 9). Verify with tests: the three `trainer-control` scenarios, no write to the power meter's id (record ids in the fake backend), and the existing ERG, freewheel and reconnection tests unchanged.

## 3. Bluetooth backends

- [ ] 3.1 In `scripts/web_ble_backend.gd`, add `1816` to `known` and filters for `power`, `cadence` and `any`; list the new kinds in the `scan` comment of `scripts/ble_backend.gd`. Verify that `just export Web` succeeds and that Search in Chrome opens the chooser without a console error.
- [x] 3.2 In `native/ble/src/lib.rs`, add the service constant, `KNOWN`, and the `power`, `cadence` and `any` filters. `cargo` is not on PATH and the flake shell has no D-Bus headers: run `nix-shell -p cargo rustc pkg-config dbus just --run "just ble"`. Verify that it builds, that `bin/libroulibrr_ble.so` is updated, and that `test_native_backend_events` passes.
- [x] 3.3 Do the same in `RoulibrrBlePlugin.kt` (`ALL_SERVICES` and the `scan` filters), then run `just android-plugin`. Verify that the `.aar` in `addons/roulibrr_ble_android/bin/` is updated and the Android event tests pass.

## 4. Screens

- [x] 4.1 In `scenes/devices_screen.gd`, show the five tiles, titles, row texts, icons, picker titles and capability texts, listen to `state_changed` on the sensor too, and close the picker when the picked device is in any slot (decision 10). Add every new text in all 7 languages to `assets/i18n/strings.csv`, remove "Trainer / power", add the new `kind_label` texts to the list in `tests/test_language.gd`, and run `godot --headless --import`. Verify that `test_language.gd` passes and that `menu-screenshots` of Devices show no overflow at 1280×720 and 800×480, in English and French.
- [x] 4.2 Use `main_device()` in `scenes/ride_screen.gd`, check the trainer and the power meter in `scripts/first_run_tour.gd`, restore and reconnect the right kind, and add the power meter to the Home pill in `scenes/main_menu.gd` (decisions 1 and 3). Verify in `tests/ui_check.gd`, with a fake backend and the recorder under `user://tests/`: a ride with only a power meter doesn't start the simulated trainer and shows no "Not connected", the pill names the power meter, and the tour skips Devices.
- [x] 4.3 Check the Home pill with a trainer, a power meter and a strap connected at 800×480 in French. Verify with a `menu-screenshots` capture that nothing overflows.
- [x] 4.4 In the README's Devices list, say a power meter works alongside a trainer and add cadence sensors, and retake `docs/screenshots/devices.jpg`. Verify that the README renders.

## 5. Integration

- [x] 5.1 Run `just test` and `openspec validate sensor-merging --strict`. Verify that both pass.

## 6. Real hardware (needs the rider)

- [ ] 6.1 HARDWARE: connect an FTMS trainer and a power meter and ride an ERG block and a climb. Verify that power comes from the meter, resistance still follows the target and the road, and switching the meter off falls back to the trainer within about 3 s.
- [ ] 6.2 HARDWARE: connect trainer, power meter, cadence sensor, strap and controller at once on Linux, and on Android if available. Verify that all five stay connected for 10 minutes and reconnect at the next start.
- [ ] 6.3 HARDWARE: try a cadence sensor, and a speed-only or combined sensor if available. Verify that cadence matches the trainer's within a few rpm, drops to 0 when stopping, and that a speed-only sensor says so on its tile.

## Workflow follow-up

- Update the website's user guide (`content/docs.md` in the website repo) and its Devices screenshot: the power meter and speed / cadence tiles, and which source is used.
