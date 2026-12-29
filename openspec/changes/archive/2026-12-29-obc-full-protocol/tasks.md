# Tasks

Work on top of `controller-hud-badges`. Run the suite as `timeout 500 godot --headless -s tests/run_tests.gd > log 2>&1`, then check `grep -E "FAIL|failure" log`.

## 1. Connection first

- [x] 1.1 **Needs the rider's phone.** Unpair the phone and the computer, then connect BikeControl from Roulibrr's search. Verify that Shift Up and Down shift once per press and that BikeControl shows "roulibrr" as the connected app. If it fails, save the Bluetooth log and fix that before group 2.

## 2. Decoder

- [x] 2.1 Extend `ObcButtons` (design decisions 1 and 2): the longer table, `menu`, `look` and the values of Gear Set, Camera View and Cruise Control. Verify with byte tests in `tests/test_trainer.gd`: each new id gives its action; `[01 03 0D]` is `gear:12`, then `[01 03 0E]` is `gear:13`; `[01 03 01]` and `[01 3C 05]` give nothing; `[01 3C 32]` is `cruise:250`; `[01 40 03]` is `camera:1`; `[01 1C BF]` looks 0.5, `[01 1C 80]` and `[01 1C 00]` look 0, `[01 1C FF]` changes nothing; `[01 12 01]` looks −1; `[01 01 01 14 01]` gives `harder` and the menu press `select`; 04, 05, 18–1B, 20, 21, 37, 3A, 3B, 46 and 50–52 give nothing; the app information lists exactly the ids that do something.
- [x] 2.2 Emit `menu_pressed` and `look_changed` from `BleDevice`, with `look_changed(0)` on a disconnection, and forward them in `TrainerService`. Verify with service tests, including presses in the first second, which do nothing, and a smart bike's buttons.

## 3. Ride actions

- [x] 3.1 Add `WorkoutPlayer.previous()` (design decision 5). Verify in the workout player's tests: from the third block, from the first, after `extend()`, in a ramp test and once done.
- [x] 3.2 Handle `skip_now`, `previous`, `break`, `cruise` and `gear:N` in `ride_screen._do_action` (the HUD already shows a block, gear or pause change; ERG gets its usual note). Verify in `tests/ui_check.gd` with `Demo.active = false` and a recorder path under `user://tests/`: one press skips one block, nothing happens in a free ride, `cruise:250` holds 250 W and does nothing in a workout, `break` twice stays paused, `gear:200` is 24.
- [x] 3.3 Add `camera:N` and looking to `free_ride_world.gd` (design decision 6). Verify with a separate `-s` script or `world-screenshots`: straight ahead, half right and fully left in the Far and First person views, and back to straight ahead after a disconnection.
- [x] 3.4 Add `hud`, `map`, `menu` and `screenshot` (design decisions 7 and 8). Verify in `tests/ui_check.gd`: the HUD hides, and comes back on a second press, a pause and a mouse move; Menu opens Settings; the map toggles and a ride without one is unchanged. Verify a real PNG lands in the pictures folder from a windowed run, and that an unwritable folder gives an error message.

## 4. Menus

- [x] 4.1 Add `TrainerService.riding` and the synthetic events (design decision 3). Verify in `tests/ui_check.gd`: Down and Select open a row of the workout list; a press with Shift Up and Select on the home screen presses one button once; Back closes a dialog and not the screen under it; during a ride Select, Back and Home do nothing; with Settings open over a ride, Back closes it.

## 5. Vibration

- [x] 5.1 Add `BleDevice.vibrate` and its three triggers (design decision 9). Verify with service tests: `[03 06 00 00]` at gear 24 and gear 1, none on a normal shift; `[03 02 00 00]` on a new block; `[03 05 00 00]` at the end; none to a trainer, a Zwift controller or a smart bike.
- [x] 5.2 Handle refusals and drops. Verify with a faked clock: a failure 1 s after a vibration shows no message and stops them; a failure 10 s after is shown; a drop 5 s after reconnects with working buttons and no vibration.

## 6. Texts

- [x] 6.1 Update the "OpenBikeControl controller" text in `scenes/devices_screen.gd` and add the new texts in 7 languages to `assets/i18n/strings.csv`, using its existing words. Verify `tests/test_language.gd` and the 593×356 check of Devices in all languages, and look at it at 800×480 in English and French.
- [x] 6.2 Update the OpenBikeControl line in `README.md`. Verify it lists what the buttons now do.

## 7. Whole check

- [x] 7.1 Run `just test` and `openspec validate obc-full-protocol --strict`. Verify both pass.
- [ ] 7.2 **Needs the rider's phone.** With BikeControl on Android and Roulibrr on Linux, assign and press each supported button once, in a workout, a free ride and the menus, and check that the phone vibrates. Write down which ones BikeControl can't send.

## Workflow follow-up

- Website repo: update the OpenBikeControl part of `content/docs.md`, with a note to unpair a phone that Linux already knows. Verify with `hugo --gc --minify --panicOnWarning -d <scratchpad>/site`.
- Archive after `controller-hud-badges`.
