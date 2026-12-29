# Proposal

## Why

A rider with a Zwift controller should be able to run the whole ride from the handlebar. Today ERG, Skip, +1 min and Finish still need the screen, and the only place that says which button does what is the "?" card, which means reaching for a keyboard or the screen. That card also names buttons some controllers don't have (A on a plain Click), and touch screens hide it.

## What Changes

- New controller actions: turn ERG on or off, skip a workout block, add a minute to it, and finish the ride.
- Skip and Finish need a hold, because neither can be undone. Finish is a 2 s hold of the pause button, so it works on every controller that can pause.
- Some buttons that only repeated another one get the new actions:
  - **BREAKING** Zwift Ride and Click v2: Y (was harder) switches ERG, B (was easier) adds a minute, right arrow (was pause) skips when held.
  - **BREAKING** Zwift Play: Y on the right half (was harder) and Down on the left half (was easier) switch ERG.
- While a Zwift controller with letter or arrow buttons is connected, the HUD shows each button on the control it operates. These labels stay visible while riding: in large windows the controls stop fading; in small windows a one-line legend shows when they fade.
- Labels match the connected model and, for a Play, its half. The "?" card follows the same rule, which fixes the wrong buttons it shows for a Click or a Play.
- Labels also show on touch screens.

Not included: button remapping, using both Play halves at once, operating Settings, the time of day or Back from the controller, and new OpenBikeControl actions. OpenBikeControl devices don't tell the app what is printed on their buttons, so they get no labels.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `ride-controllers`: new button mapping per model, ERG, Skip, +1 min and hold-to-finish, and the Devices help text.
- `ride-hud`: controller labels on the controls, controls that stay visible while labelled, a legend in small windows, and Finish by controller hold.
- `ride-keys`: the key list shows only the buttons the connected controller has.

## Impact

- Code: `scripts/zwift_controller.gd`, `scripts/ble_device.gd`, `scripts/trainer_service.gd`, `scenes/ride_screen.gd`, `scenes/ui.gd`, `scenes/devices_screen.gd`.
- Text: `assets/i18n/strings.csv` in all languages, `README.md`, and the user guide in the separate website repo.
- Tests: `tests/test_trainer.gd`, `tests/ui_check.gd`, `tests/hud_fit_check.gd`.
- No new dependency and no saved data changes.
