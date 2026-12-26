# Tasks

Run the suite as `timeout 500 godot --headless -s tests/run_tests.gd > log 2>&1`, then check `grep -E "FAIL|failure" log` shows no failure. `trainer-connection-fixes` and `sensor-merging` come first: work from their version of the files.

## 1. Decoding

- [x] 1.1 In `scripts/zwift_controller.gd`, replace `actions()` with `buttons()` returning button names, add the `ACTIONS` map (design decisions 1 and 2), add Ride bits 0x1, 0x4, 0x10, 0x80 and Play fields 3 and 4 per side, keep pressed buttons in `_held`, and emit the action names `harder`, `easier`, `pause`, `lap`, `camera`. Update the class comment and the one on `TrainerService.control_pressed`. Update the decoding and handshake tests in `tests/test_trainer.gd`. Verify with tests: each Ride bit and each Play field on both sides gives the action in the design table; on/off, power-up and paddle messages give nothing; Ride bit 0x100 is harder; every value in `ACTIONS` is an action in `RideKeys.KEYS`.
- [x] 1.2 Add press tests through the fake backend in `tests/test_trainer.gd`. Verify: A held over three notifications emits one `pause`, a release and a new press emit a second; Up held, then right shift up, emits `harder` twice; battery and idle messages between two held notifications add nothing.

- [x] 1.3 In `ZwiftController`, make `shift_up_left` mean `easier` once the handshake answer was a Click v2's (design decision 5). Verify with a test through the fake backend for both controllers: after `RideOn 02 03`, bit 0x100 emits `easier` and 0x1000 `harder`; after a Ride's `RideOn 01 03`, both emit `harder`.

## 2. One action path

- [x] 2.1 In `scenes/ride_screen.gd`, move the action part of `_input` to `_do_action(action)` with the Settings guard first, connect `Trainer.control_pressed` to it and remove `_on_control` (design decision 3). Verify `grep -rn "shift_up\|_on_control" scenes scripts` finds only button names in `zwift_controller.gd`, and the key tests still pass.
- [x] 2.2 Add a ride check to `tests/ui_check.gd` that emits `Trainer.control_pressed` on a real ride screen, with `Demo.active = false` and the recorder writing under `user://tests/`. Verify: before the start, `pause` and `lap` leave the recorder idle; while recording, `pause` pauses and resumes, `lap` adds a lap, `camera` emits `camera_pressed` once and hidden controls come back; with Settings open, `pause`, `lap`, `camera` and `harder` change nothing; `harder` gives the same result as pressing Up.

## 3. Showing the mapping

- [x] 3.1 In `ride_screen._build_overlays`, add the controller buttons to the pause, lap and camera rows (design decision 4), and set their visibility in `_toggle_keys`. In `tests/hud_fit_check.gd`, open the list at both sizes with no controller, then with a `ZwiftController` on a plain `BleBackend` in the controller slot, in all 7 languages, and put the slot and language back. Verify: no layout problem and the card is inside the window; the buttons show only with the controller; the pause row shows A and the chevron.
- [x] 3.2 In `scenes/devices_screen.gd`, replace the "ride controller" text in `capability()` (design decision 4) and show it in the connected controller's tile. Replace the "Shift and − + buttons" row of `assets/i18n/strings.csv` in all 7 languages, using its existing words for lap, camera and pause, and run `godot --headless --import`. In `tests/ui_check.gd`, add a 593×356 check of Devices with a controller connected. Verify that check and `tests/test_language.gd` pass, and look at `menu-screenshots` of Devices with a controller at 1280×720 and 800×480 in English and French.
- [x] 3.3 In the README's Devices list, say that Zwift Click v2, Play and Ride buttons also pause, start laps and change the camera. Verify the README renders.

## 4. Integration

- [x] 4.1 Run `just test` and `openspec validate controller-actions --strict`. Verify both pass.
- [ ] 4.2 **Needs real hardware (the rider):** on a Click v2, Play or Ride, press every button once during a ride, then hold A for three seconds. Verify against the design table, and note any controller that could not be tried. On a Click v2, check that − makes it easier; on a Ride, that the left shift up still makes it harder.

## Workflow follow-up

- Update the website's user guide (`content/docs.md` in the website repo): the controller buttons beside the "Keyboard keys" table and in the Devices section.
