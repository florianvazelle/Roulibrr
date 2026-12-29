# Tasks

## 1. Controller mapping

- [x] 1.1 In `scripts/zwift_controller.gd`, apply the design's mapping (`ACTIONS` plus `RIDE_ACTIONS`), keeping the Click v2 − rule; update the decoding tests in `tests/test_trainer.gd` to check every Ride bit and both Play halves against the design table
- [x] 1.2 Add `released(action)` to `BleDevice`, emit it from `ZwiftController` on release and for held buttons on disconnect, and forward it as `Trainer.control_released`; verify with tests for press and release, a repeated message while held, and a disconnect while held
- [x] 1.3 Add `ZwiftController.labels()`, learning a Play's half from its messages; verify with a test for Ride, Click v2, Click, both Play halves, a Play before any message, and a disconnected Ride

## 2. New ride actions

- [x] 2.1 Handle `erg` and `extend` in `ride_screen._do_action`, sharing the +1 min code with its button; verify in `tests/ui_check.gd`: ERG toggles in a free ride, and nothing changes in a free block, before a workout starts, without a controllable trainer, or with Settings open
- [x] 2.2 Add the controller hold for Finish (2 s, with the fill) and Skip (1 s, "Hold to skip" on an early release), cancelled by release, disconnect or Settings; verify in `tests/ui_check.gd`: full hold, early release, disconnect mid-hold, hold before the start, one skip per hold, and an OpenBikeControl pause that never finishes the ride
- [x] 2.3 Add "Hold", "Hold to skip", "ERG on" and "ERG off" to `assets/i18n/strings.csv` in every language and run `godot --headless --import`; verify `tests/test_language.gd` passes in the suite

## 3. Labels on the HUD

- [x] 3.1 Add `UI.controller_cap` and place the labels on Pause, Lap, Finish, Camera, ERG, Skip, +1 min and both + / − pairs, refreshed when `labels()` or the pair in use changes; verify in `tests/hud_fit_check.gd` that a Ride shows the spec's set, a Click and an OpenBikeControl device show none, no button changes size, and the labels stay inside the window at 1152×648 and 1280×720 in all languages
- [x] 3.2 Keep the large-window controls shown while labelled; verify in `tests/hud_fit_check.gd` that they are still shown after `HIDE_AFTER_S` with a Ride, and fade with no controller, a Click, or after the Ride drops
- [x] 3.3 Add the small-window legend; verify in `tests/hud_fit_check.gd` at 593×356 in all languages, for a workout, a free ride and a climb, that it shows only when the controls are hidden, fits the window and covers no other card
- [x] 3.4 Fill the key list's controller buttons from `labels()`; update `_check_keys` for a Ride, a left Play, a Click and OpenBikeControl
- [x] 3.5 Capture the ride HUD with a Ride connected in a large and a small window with the `world-screenshots` skill, and check that the labels are readable over the buttons and the world

## 4. Help texts

- [x] 4.1 Replace the Zwift controller text in `scenes/devices_screen.gd` and `strings.csv` (all languages) with one that covers the new actions and points to the ride screen; verify `_controller_tile` in `tests/ui_check.gd` still fits every language
- [x] 4.2 Update the controller line in `README.md`; verify it matches the design table
- [x] 4.3 Update "Controller buttons" in `~/roulibrr-webstie/content/docs.md` (separate repo) with the new table and the per-model notes; verify with its Hugo build check

## 5. Whole-app checks

- [x] 5.1 Run `just test` and verify there are no failures
- [ ] 5.2 On real hardware, press every button of each Zwift controller available and check that each label matches what the button does; write down which models were checked and which were not
