# Tasks

Apply after `trainer-connection-fixes`, `sensor-merging`, `controller-actions`, `bluetooth-log` and `free-ride-erg`: re-read `ble_device.gd`, `trainer_service.gd` and `ble_log.gd` first, as those changes move code named here. Run the suite as `timeout 500 godot --headless -s tests/run_tests.gd > log 2>&1`, then check `grep -E "FAIL|failure" log` is empty. New tests go in `tests/test_trainer.gd`, on its fake backend and faked clock.

## 1. Messages

- [x] 1.1 In `scripts/ble_protocol.gd`, add the ids `TACX_FEC := "fec1"`, `TACX_FEC_DATA := "fec2"`, `TACX_FEC_CONTROL := "fec3"`, `fec_message(page)` and `parse_fec(bytes)` (design decision 2). Verify with tests: Tacx's own example `A4 09 4E 05 10 19 04 00 00 00 FF 24 30` gives speed 0 and no heart rate; `A4 09 4E 05 10 19 04 00 28 23 FF 24 3B` gives 9.0 m/s; `A4 09 4E 05 19 01 5A 00 00 FA 00 30 6E` gives 90 rpm, 250 W and no weight wanted; the same page with byte 6 at `40` (checksum `2E`) gives 250 W and weight wanted; cadence `FF`, power `FFF`, speed `FFFF` and heart rate `FF` or 0 are left out; a wrong checksum is still read; a 12-byte packet, a wrong first byte and page 80 give nothing.
- [x] 1.2 Add the page builders for 49, 50, 51 and 55 (table in the design). Verify with tests on whole frames: 225 W is `A4 09 4F 05 31 FF FF FF FF FF 84 03 AE`; 0 % is `A4 09 4F 05 33 FF FF FF FF 20 4E 50 EA`, 4 % is `… B0 4F 50 7B`, -3 % is `… F4 4C 50 3C`; no wind at 0.196 kg/m is `A4 09 4F 05 32 FF FF FF FF 14 7F 64 DA`; 85 kg in total is `A4 09 4F 05 37 4C 1D FF 8F 0C 46 00 BB`.

## 2. The trainer

- [x] 2.1 In `scripts/ble_device.gd`, make a device with `fec1` and no FTMS controllable, granted from the start and labelled "controllable trainer", and read its pages with Cycling Power as fallback (decision 3). Add `fec1` to the trainer services in `scripts/trainer_service.gd`. Verify with tests through `TrainerService`, services `fec1,1818`: it takes the trainer slot, also through a power scan; `fec2` and `2a63` are subscribed and `2ad9` is not; no FTMS bytes are written; the live data scenarios of the `trainer-connection` delta pass; with `1826,fec1` the writes and subscriptions equal those of `1826` alone.
- [x] 2.2 Add the waiting pages, their pacing in `tick`, and `set_erg` and `set_simulation` for FE-C (decision 4). Extend the fake backend to record the characteristic of each write. Verify with tests: page 50 then page 51 after connecting, all on `fec3` and at least 0.25 s apart; a second grade sends page 51 only; page 50 comes again after ERG; five quick shifts end on the last gear's grade; ERG drops a waiting grade; the ERG ramp, freewheel and gear grade match an FTMS trainer's for the same inputs; a held 200 W is sent again after a drop and reconnection.
- [x] 2.3 In `tick`, when nothing is waiting, send the current mode's last page (49 or 51) again 2 s after the last write (decision 4). Verify with tests: a lost flat road from a paused free ride's ERG is sent again; an unchanged ERG target is repeated; after ERG only page 51 is repeated; nothing goes to a dropped trainer; an FTMS trainer gets no repeat.
- [x] 2.4 Send the weight (decision 5), with the mass set by `TrainerService._process`. Verify with tests: 85 kg after connecting; the trainer mass when set; again after a change; 3 times in 25 s when every page asks; none to an FTMS trainer.
- [x] 2.5 Add `can_calibrate` and use it in `_trainer_details` in `scenes/devices_screen.gd` (decision 6), with the existing text. Verify in `tests/ui_check.gd`, with a fake backend on `Trainer`: an FE-C trainer's open details have no Calibrate button and show the text, and an FTMS trainer's have the button. Capture the open details with the `menu-screenshots` skill at 800×480 in English and French, and verify that nothing is cut off.
- [x] 2.6 In `scripts/ble_log.gd`, add the rule for `fec2` and `fec3` (decision 7). Verify with tests: a page 25 frame and a page 51 frame are complete; pages 16, 55 and 81 have the listed bytes and the checksum masked; short frames don't raise an error.

## 3. Bluetooth backends

- [x] 3.1 In `scripts/web_ble_backend.gd`, map `fec1`–`fec3` in `uuid`, add `fec1` to `known` and the trainer filter, and write `fec3` without response (decisions 1 and 4). Verify with a throwaway `node` script in the scratch directory that runs the shim against a stub `navigator.bluetooth`: the trainer and any filters and `optionalServices` hold `6e40fec1-b5a3-f393-e0a9-e50e24dcca9e`, writing `fec3` calls `writeValueWithoutResponse`, and writing `2ad9` still calls `writeValueWithResponse`. Verify that `just export Web` succeeds.
- [x] 3.2 In `native/ble/src/lib.rs`, do the same in `short_uuid`, `KNOWN`, the trainer and any scans and `Command::Write`. Add a unit test that `fec1`, `0001` and `2ad2` map to their full UUIDs and back. `cargo` is not on PATH and the flake shell has no D-Bus headers: run `nix-shell -p cargo rustc pkg-config dbus just --run "cd native/ble && cargo test && cd ../.. && just ble"`. Verify that the test passes and `bin/libroulibrr_ble.so` is updated.
- [x] 3.3 In `RoulibrrBlePlugin.kt`, do the same in `uuid`, `ALL_SERVICES`, the trainer scan and `write`, then run `just android-plugin`. Verify that the `.aar` in `addons/roulibrr_ble_android/bin/` is updated and the Android event tests pass.

## 4. List, texts and docs

- [x] 4.1 Update `data/trainers.json` (decision 8), add the new note in all 7 languages to `assets/i18n/strings.csv` with its existing terms, and run `godot --headless --import`. Verify that `test_trainer_list.gd` and `test_language.gd` pass with 0 models marked Tested, and that a `menu-screenshots` capture of the list with the note open fits at 800×480 in English and German.
- [x] 4.2 In the README's Devices list, add older Tacx trainers over Tacx's own protocol, unconfirmed, and update the number of listed trainers (33 today, plus 5). Verify that the number equals the entries in `data/trainers.json`.

## 5. Integration

- [x] 5.1 Run `just test` and `openspec validate tacx-fec --strict`. Verify that both pass.
- [ ] 5.2 HARDWARE (needs a Tacx trainer without FTMS and a rider): connect, ride an ERG block, a climb with shifts and a stop, for 20 minutes, then save the Bluetooth log. Verify that power and cadence arrive, resistance follows the target and the road, and there is no drop. Note in the log whether power comes from page 25 or Cycling Power, and what the trainer advertises.
- [ ] 5.3 HARDWARE (needs an FTMS trainer and a rider): run `just trainer-check` with the rebuilt desktop library. Verify that nothing changed.
- [ ] 5.4 HARDWARE (needs Android and Chrome with a Tacx trainer): connect and change an ERG target on each. Verify that power arrives and the resistance follows.

## Workflow follow-up

- Website user guide (`content/docs.md` in the website repo): older Tacx trainers in "Supported trainers", that they are calibrated in the Tacx app, and that a trainer needs FTMS or Tacx's own protocol.
- Once a rider confirms a model, mark that model Tested and reword its note.
