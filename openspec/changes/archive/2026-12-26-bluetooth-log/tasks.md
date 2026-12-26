# Tasks

Run the suite as `timeout 500 godot --headless -s tests/run_tests.gd > log 2>&1`, then check `grep -E "FAIL|failure" log` is empty. After adding `scripts/ble_log.gd` or editing the CSV, run `godot --headless --import` first.

## 1. The log

- [x] 1.1 Add `scripts/ble_log.gd` (`class_name BleLog extends RefCounted`) with the three byte buffers and `to_bytes()` (design decisions 2 and 3), and the header. Verify with tests in `tests/test_trainer.gd`: 100,000 notifications give a file under 2.5 MB that has the first entry, the last entry and one "left out" line; a short log has no such line; the header has the version from `project.godot` and `OS.get_name()`.
- [x] 1.2 In `scripts/ble_backend.gd`, add `ble_log`, connect the signals to it in `_init`, and make the outgoing methods log and then call `_scan`, `_stop_scan`, `_connect_device`, `_subscribe`, `_write` and `_disconnect_device`. Rename the overrides in the three platform backends and in every fake (`grep -rn "extends BleBackend" --include=*.gd .`, today `tests/test_trainer.gd` twice, `tests/ui_check.gd` and `tests/world_load_check.gd`). Log handlers need the same default arguments as `TrainerService._on_found`, since tests emit `device_found` with two. Verify that the existing trainer tests pass, that no class extending `BleBackend` still overrides a public outgoing method, and with a new test through `TrainerService`: pairing, a rejected command, a drop, three attempts and a reconnection appear in that order, and a received message comes before the command it triggers.
- [x] 1.3 Measure the cost: time 10,000 notifications through a backend with the log attached, in a scratch script. Verify the average is under 0.1 ms per message, and note the figure in the final report.

## 2. Masking

- [x] 2.1 In `scripts/ble_protocol.gd`, move the Indoor Bike Data field table to a constant and use it in the log to find the heart rate byte. Mask `2a37` after its flags byte, and cut characteristics without a rule after 10 bytes, giving the length (decision 4). Verify with tests: a strap message with beat intervals keeps only its flags; Indoor Bike Data with power, cadence and heart rate masks one byte; without heart rate, or truncated before it, it is unchanged; a control point answer is complete; a 40-byte Zwift message shows 10 bytes and its length; `test_indoor_bike_data` still passes.
- [x] 2.2 Replace ids by labels and keep only known words of names (decision 4). Verify with tests: "Florian's KICKR CORE 5A3F" keeps "KICKR CORE" only; "Marie" becomes "…"; a MAC address, a Linux path with `dev_AA_BB_CC_DD_EE_FF` and a macOS UUID never appear, nor inside an error text; a web id `1` doesn't alter "0x1826" in an error; the same device keeps its label after a reconnection.
- [x] 2.3 Verify with a test that a whole session with a named profile, a strap and a selected route contains none of the profile name, the route name, the device ids or the heart rate bytes.

## 3. Getting the file

- [x] 3.1 Give `ActivityExport.file_name` an optional prefix, default `ride`. Verify with a test: `bluetooth-log-2026-12-01-1805.txt`, and the existing name tests pass.
- [x] 3.2 In `scenes/devices_screen.gd`, add the "Save Bluetooth log" button and its explanation (decision 5), reusing "Save" and "Cancel". Add the new texts in all 7 languages to `assets/i18n/strings.csv` with its existing terms. `test_language.gd` doesn't scan `UI.modal` texts, so list the explanation's texts there. Verify `test_language.gd` passes.
- [x] 3.3 In `tests/ui_check.gd`, with a fake backend on `Trainer`, check that the button is there with Bluetooth available and unavailable, absent without a backend, and that nothing is delivered before Save. Open the explanation at 593×356 in all 7 languages and verify that the text and both buttons lie inside the window or its scroll. Restore the backend and the locale afterwards.
- [x] 3.4 Capture the Devices screen and the open explanation with the `menu-screenshots` skill at 1280×720 and 800×480, in English and French. Verify that nothing is cut off or overlapping.
- [x] 3.5 Add a line on the Bluetooth log to the README's Devices list. Verify it says the app sends nothing.

## 4. Integration

- [x] 4.1 Run `just test` and `openspec validate bluetooth-log --strict`. Verify both pass.
- [ ] 4.2 Desktop (needs a real trainer and a rider): connect, ride, switch the trainer off and on, save. Verify that the file shows the services, commands, answers, drop and reconnection, and that searching it for the trainer's address and serial number finds nothing.
- [ ] 4.3 Android (needs a phone or tablet and a Bluetooth device): save the log. Verify it is in Downloads, the message says so, and the header has the model.
- [ ] 4.4 Web (needs Chrome and a Bluetooth device): save the log. Verify the browser downloads it and the header has the browser version.

## Workflow follow-up

- Website user guide (`content/docs.md` in the website repo): in troubleshooting, how to save the log, what is inside, and where to send it once that is decided.
