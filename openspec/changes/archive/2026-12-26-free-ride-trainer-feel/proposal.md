# Proposal

## Why

On free rides, virtual gears drive the trainer with power targets worked out from cadence. The trainer then reacts to its ERG loop rather than to the flywheel, so resistance lags behind the legs, and nothing works without a cadence reading. The road also stays heavy when the rider stops pedalling, and descents are as strong as climbs.

## What Changes

- **BREAKING (feel)**: with gears in use, the trainer receives a simulation grade that makes it push back like the chosen gear, never a power target. Gears no longer need cadence.
- New settings for the bike's real gear on the trainer (chainring and cog, default 50×17), which the gear feel is computed from.
- The starting gear becomes the one closest to the real gear (gear 17 by default) instead of always gear 12, so a ride starts feeling like the plain road.
- Descents are sent at half strength, and the lower limit becomes minus the max grade instead of a fixed -10 %.
- When the rider stops pedalling, uphill grade is dropped to 0 % and comes back over 2 seconds once they pedal. A paused or finished ride sends a flat road.
- New defaults: grade difficulty 75 % (was 50 %) and max grade 15 % (was 20 %). Saved settings are kept.
- The wind coefficient sent matches the app's own speed model (0.20 kg/m, was 0.51).
- Simulation commands are sent once a second during a ride even when unchanged, and up to four times a second after a shift or around a stop in pedalling.
- A trainer that keeps rejecting the same command is reported once, not on every resend.

Not changed: ERG in workouts, including its ramp from standstill; the rider's speed model; what is recorded. Road surface feel is out of scope, since routes carry no surface data.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `trainer-control`: grade scaling, defaults and limits in simulation mode; new freewheel, send rate and repeated rejection behaviour.
- `virtual-shifting`: gears become a grade instead of a power target; real gear setting; starting gear.
- `free-ride`: what the trainer feels from the road, including while paused and finished.
- `trainer-connection`: how the simulated trainer reports power in a gear.
- `debug-view`: shows the gear and the command sent, no gear power target.

## Impact

- Code: `scripts/trainer_service.gd`, `scripts/ble_protocol.gd`, `scripts/ble_device.gd`, `scripts/simulated_trainer.gd`, `scripts/demo.gd`, `scenes/free_ride_world.gd`, `scenes/devices_screen.gd`, and the canvas probe's `fake_trainer.gd`.
- Workout blocks ridden on feel, free ride blocks and workouts with ERG off use the same path, so they get the new feel too.
- Settings file: two new keys. Older files load with the default real gear.
- Texts in 7 languages, the README and the website's user guide.
- No new dependency.
