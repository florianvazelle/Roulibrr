# Proposal

## Why

A rider with a Zwift Click v2, Play or Ride has free buttons under their thumbs, but only the shifters, Up/Down and Y/B do anything. Pausing, marking a lap or changing the view still means reaching for the keyboard or screen.

## What Changes

- A and the right arrow pause or resume, Z starts a lap, and the left arrow changes the camera view. The mapping is fixed.
- On a Click v2, − makes it easier. Today it shifts up, because the controller sends it as the Ride's left "shift up".
- One action per press, however long the button is held.
- Controller buttons run through the same code as the ride keys, so the same rules apply. Harder and easier are therefore also ignored while Settings is open over the ride, as the Up and Down keys already are.
- The `?` list shows these buttons beside the matching keys while a Zwift controller is connected, and the Devices controller tile explains them.

Not changed: what the shifters, + and −, Up/Down and Y/B do, apart from − on a Click v2. A first-generation Click has only + and −, so it gains nothing. Out of scope: remapping, a second controller at once, the paddles, the on/off and power-up buttons, and OpenBikeControl.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `ride-controllers`: pause, lap and camera buttons, − on a Click v2, the rules they follow, and where the mapping is shown.
- `ride-keys`: the key list also shows the controller buttons.

## Impact

- Code: `scripts/zwift_controller.gd`, `scripts/trainer_service.gd` (doc comment of `control_pressed`), `scenes/ride_screen.gd`, `scenes/devices_screen.gd`.
- Tests: `tests/test_trainer.gd`, `tests/ui_check.gd`, `tests/hud_fit_check.gd`.
- One text replaced in 7 languages, and the README. The website's user guide follows separately.
- No new dependency and no settings.
