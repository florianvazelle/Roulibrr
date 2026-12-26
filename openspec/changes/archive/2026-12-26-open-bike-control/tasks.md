# Tasks

Apply after `controller-actions` and the other five changes. Run the suite as `timeout 500 godot --headless -s tests/run_tests.gd > log 2>&1`, then check `grep -E "FAIL|failure" log` is empty.

## 1. Preparation

- [x] 1.1 Rebase the two MODIFIED requirements ("Pairing a controller", "Slot chosen from services") on their text after the earlier changes, taken from `openspec/specs/` or, if not archived yet, from those changes' deltas; only the OpenBikeControl parts may differ. Verify with a diff against that text and `openspec validate open-bike-control --strict`.

## 2. Decoder and service

- [x] 2.1 Add `scripts/obc_buttons.gd` (`ObcButtons`, design decisions 2, 3, 5 and 6): service, button and app info ids, the ordered id-to-action table, static `app_info(version)`, the held set and `SETTLE_SECONDS`. Run `godot --headless --import`. Verify with byte tests in `tests/test_trainer.gd`: `app_info("0.3.0")` equals the 26 bytes of decision 6; a 40-character version is cut to 32 bytes with the right length byte; `[01 01 01]` is one harder; `[01 01 01 30 01 14 01]` is one harder; `[01 01 01]` then `[01 30 01]` is one harder; `01 01 01` three times then `01 01 00` is one harder; `[01 40 80]` then `[01 40 90]` is one camera; `01 35 01` while `01` is held is one lap; each of the 8 ids gives its action; `[]`, `[00 00]`, `[04 01 01]`, `[01]`, `[01 01]`, `[01 32 01]` and `[01 1B 94]` give nothing.
- [x] 2.2 In `scripts/trainer_service.gd`, add the service to `WANTED["controller"]`, build a plain `BleDevice` when it is offered, which holds the decoder, connect `pressed`, and set `connected_at` from `clock`. Verify with service tests on the fake backend and a faked clock: a device with `f680` lands in the controller slot, from a "controller" scan and from an "any" scan; the subscription is `["f681"]` and the only write is the app info; it is remembered; a Zwift device still gets a `ZwiftController`; a device with `1826` and `f680` becomes the trainer.
- [x] 2.3 Verify held presses at the service level with the faked clock: Pause pressed 0.2 s after connecting, released, then pressed at 2 s emits one `pause`; the same after a drop and a reconnection; a first press at 2 s with no earlier message fires; a `failed` event after the app info write leaves the buttons working.
- [x] 2.4 Add the `resume` action beside `pause` in `ride_screen._do_action`, acting only while the ride is paused. Verify in `tests/ui_check.gd` with a ride (`Demo.active = false`, recorder path under `user://tests/`): `resume` while recording changes nothing, while paused it resumes, and before the ride starts or with Settings open it does nothing.
- [x] 2.5 In the log rules of `bluetooth-log`, log `f681` and `f683` in full and keep the name words "OpenBikeControl" and "BikeControl" (design decision 9). Verify with that change's log tests extended by one app info message and one controller name.
- [x] 2.6 Buttons of a trainer (design decision 7). Verify at service level, from a "trainer", an "any" and a "controller" scan: `1826,1818,f680` is the trainer; FTMS is set up before `f681` and `f683`; `failed` events after them leave control granted and ERG working, with one message each; its buttons give one action per press, after the settle time, with a separate controller connected; pressing them writes nothing to the trainer by itself; dropped within 40 s it comes back controlled and without buttons, and with them at the next connection.

## 3. Discovery in the backends

- [x] 3.1 In `native/ble/src/lib.rs`, map `f680`–`f683` in `short_uuid`, add the service to `KNOWN` and to the "controller" and "any" scans, and update the comments that list the vendor ids. Add a `#[cfg(test)]` test: the short ids give the exact official UUIDs and `short_hex` gives them back, and `2ad2` and `0001` are unchanged. `cargo` is not on PATH and the build needs the D-Bus headers: run `nix-shell -p cargo rustc gcc pkg-config dbus just --run "cargo test --manifest-path native/ble/Cargo.toml && just ble"`. Verify the test passes and `bin/libroulibrr_ble.so` is rebuilt and loads in `godot --headless --import` without errors.
- [x] 3.2 In `RoulibrrBlePlugin.kt`, do the same in `uuid`, `ALL_SERVICES` and the "controller" scan. Verify `nix develop -c just android-plugin` builds and updates the `.aar`.
- [x] 3.3 In `scripts/web_ble_backend.gd`, do the same in `uuid`, `known` and the controller filters. Verify by running the shim in Node with a stub `navigator.bluetooth` from the scratchpad: the "controller" and "any" filters and `optionalServices` contain `d273f680-d548-419d-b9d1-fa0472345229`, and the FTMS and Zwift entries are unchanged.

## 4. Texts and docs

- [x] 4.1 In `scenes/devices_screen.gd`, add the "OpenBikeControl controller" text of design decision 8 to `capability()`, so the connected controller's tile shows it instead of Zwift's. Add all 7 languages to `assets/i18n/strings.csv` with its existing terms, and run `godot --headless --import`. Verify `test_language.gd` passes, extend the 593×356 check of Devices in `tests/ui_check.gd` to an OpenBikeControl controller, and look at `menu-screenshots` of Devices with one at 800×480 in English and French; the `?` list shows no Zwift letters for it.
- [x] 4.2 Name OpenBikeControl next to Zwift Click in the README's device list. Verify it reads right beside the other devices.

## 5. Whole check

- [x] 5.1 Run `just test` and `openspec validate open-bike-control --strict`. Verify both pass.
- [ ] 5.2 **Needs real Bluetooth hardware (a second device running the BikeControl app, or the official `mock_device_ble.py` on another computer).** On Linux: Search finds it, it connects into the controller slot, the app information arrives complete, Shift Up and Down shift once per press, holding does not repeat, a button held while connecting does nothing, and it reconnects after a drop. Leave open until someone has done it.
- [ ] 5.3 **Needs real Bluetooth hardware, an Android device and Chrome or Edge.** Repeat finding, connecting and shifting on Android and on the web build. Leave open until someone has done it.

## Workflow follow-up

- Website repo: name OpenBikeControl next to Zwift Click in `data/features/*.yaml` (7 languages) and in the Devices part of `content/docs.md`. Verify with `hugo --gc --minify --panicOnWarning -d <scratchpad>/site`.
- Hardware: a ride with a Stages SB200, buttons and ERG.
