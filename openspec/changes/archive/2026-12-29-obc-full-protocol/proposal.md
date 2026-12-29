# Proposal

## Why

Roulibrr reads 8 of OpenBikeControl's buttons. The rest of version 1 (workout skipping, ERG, menus, direct gear and view choice, looking around, vibration) is ignored, so a rider using BikeControl or an OpenBikeControl controller must still reach for the screen, for example to skip a workout block.

## What Changes

- **Workout:** Skip Interval ends the block and Previous Interval goes back one, each on a single press.
- **ERG:** Change Mode turns ERG on or off. Cruise Control holds a power in a free ride, the rider's own or the one the controller asks for.
- **Break:** Take a Break pauses a running ride.
- **Gears and views:** Gear Set picks a virtual gear directly, and Camera View can name a view.
- **Looking:** Look Around, Left and Right turn the view while held.
- **Screen:** HUD Toggle, Map Toggle, Screenshot and, during a ride, Menu (opens Settings).
- **Menus:** outside a ride, the direction, Select, Back and Home buttons move through the app.
- **Vibration:** a controller vibrates at the last gear, at a new workout block and at the end of a workout.
- The app tells the controller about every id it now uses. The Devices text, the README and the user guide say so.

Not included, because Roulibrr has nothing for them to act on: steering and brakes (0x18–0x1B; the rider follows the route), chainring and cassette (0x04, 0x05; the 24 gears are one line), emotes and push to talk (0x20, 0x21), U-turn (0x37), joining or watching another rider (0x3A, 0x46), changing route during a ride (0x3B) and power-ups (0x50–0x52). They are not announced, so the controller knows.

Also not included: the network (mDNS/TCP) transport and its status message, because the app promises to use no network; more than one controller at a time; the battery level; the version 2 draft.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `ride-controllers`: more OpenBikeControl buttons, their values, menu navigation and vibration.
- `workout-player`: going back one block.

## Impact

- Code: `scripts/obc_buttons.gd`, `ble_device.gd`, `trainer_service.gd`, `workout_player.gd`; `scenes/ride_screen.gd`, `free_ride_world.gd`, `devices_screen.gd`. The backends already map the vibration id (`f682`).
- Texts in 7 languages, README, and the website repo's user guide.
- Same files as `controller-hud-badges`, still open: this change goes on top of it.
