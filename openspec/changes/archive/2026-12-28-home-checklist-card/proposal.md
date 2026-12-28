# Proposal

## Why

Home doesn't say whether everything is set up before a ride: a rider finds out that the strap is off or the FTP was never set once they are riding. Its top-right corner also spends four controls on two destinations, and it doesn't update when a device connects while Home is open, which is what happens at every launch.

## What Changes

- The four top-right controls become one checklist card with two buttons: the devices, which open Devices, and the rider, which opens Profile.
- The card's title says "Ready to ride", "Connecting...", or how many things to check.
- The devices button lists each device in use or used before, with its name and status.
- The rider button shows the rider's tile, FTP, weight and W/kg, or says the FTP is still the default.
- The card updates by itself while Home is open.
- It warns and never blocks: Ride always starts a ride.
- The rider tile opens Profile instead of "Who's riding?". Switch rider is there, so switching from Home takes one more press; with 2 or more riders the app still asks at launch.
- Between 900 and 1060 px wide, the menu moves left so the card has room.

Out of scope: battery levels (the app doesn't read them), checking the weight (a real 75 kg can't be told from the default), and the bottom-right buttons, which cover "Mon cycliste" at 800×480 in French.

## Capabilities

### New Capabilities

- `ride-readiness`: what Home checks and shows about devices and the rider before a ride.

### Modified Capabilities

- `rider-profile`: "Choosing the active profile": the rider's tile on Home is in the card, and pressing it opens Profile.
- `virtual-shifting`: "Virtual shifting on the home screen": the cassette icon moves from the device pill to the trainer's row in the card.

## Impact

- `scenes/main_menu.gd`: the card replaces the pill, the Profile and Devices buttons and the tile; `_fit()` places it.
- `scripts/trainer_service.gd`, `scripts/rider_profile.gd`: one small read-only query each, for a slot's status and for whether the FTP needs checking.
- `assets/i18n/strings.csv`: 4 new strings in 7 languages.
- `tests/`: `ui_check.gd` (tile, pill and power meter checks) and unit tests for the two queries.
- README and website: the Home screenshot and the user guide.
- `.claude/skills/design-canvas-sync/scripts/gen.py`: the Home mockup.
