# Proposal

## Why

Holding a steady power is only possible in a workout. A rider who wants an hour at 180 W on a scenic road has to build a workout for it, or fight the hills.

## What Changes

- Free rides and real road rides get the workout's ERG switch on the ride HUD. It is off at the start of every ride and shown only while the connected trainer takes commands (the simulated trainer included).
- Turning it on makes the trainer hold a target near what the rider has been doing, or 60 % of FTP when there is nothing to go on. The road's grade and the virtual gears then no longer reach the trainer.
- While it is on, the HUD's − + pair, the harder and easier keys and the controller buttons change the target by 10 W, between 50 and 1000 W. The HUD shows the target in place of the gear and beside the power.
- The target eases in as it does in workouts, when ERG is turned on and after every stop.
- The trainer is let go to a flat road whenever the ride is not recording: before the start, paused, auto-paused, finished and left. Resuming brings the same target back.
- Turning it off brings the hill back over 2 seconds.

Not changed: workouts, including their ERG switch, ramp and pause; the speed model, so the avatar still slows on climbs while the watts stay put; what is recorded. A saved target, a target per profile and target power in the exported files are out of scope.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `free-ride`: holding a chosen power on a free ride, its limits, and what the trainer is told when the ride is not recording.
- `ride-hud`: the ERG switch, the target in the − + pair and beside the power on free rides.
- `ride-keys`: harder and easier change the target in a free ride's ERG.
- `ride-controllers`: controller buttons do the same.
- `virtual-shifting`: gears are not in use while a free ride's ERG is on.
- `trainer-connection`: on the simulated trainer, harder and easier change the target rather than the cadence in a free ride's ERG.

## Impact

- Code: `scripts/trainer_service.gd`, `scripts/ride_keys.gd`, `scripts/hud_format.gd`, `scenes/ride_screen.gd`.
- Tests: `tests/test_trainer.gd`, `tests/test_layout.gd`, `tests/hud_fit_check.gd`, `tests/ui_check.gd`.
- Texts: one new word ("Target") in all languages of `assets/i18n/strings.csv`; the README. The website's user guide follows.
- No new dependency, setting or file format.
- Builds on `free-ride-trainer-feel` (implemented, not archived), which must be archived first: some deltas here start from its text.
