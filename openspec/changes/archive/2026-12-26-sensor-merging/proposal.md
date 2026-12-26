# Proposal

## Why

A trainer and a power meter share one slot, so a rider with both must choose between resistance control and their own meter's watts. Cadence sensors can't be used at all, and an FTMS trainer that sends power only over its Cycling Power service shows no power.

## What Changes

- A power meter gets its own slot and works alongside a trainer, or alone as today.
- A new slot takes Bluetooth speed and cadence sensors (Cycling Speed and Cadence): cadence only, combined, or speed only.
- Readings are merged, each from the best source that still sends it:
  - power: power meter, then trainer
  - cadence: cadence sensor, then power meter, then trainer
  - heart rate: strap, then trainer
- A source that sends nothing for 3 seconds is skipped, and used again as soon as it sends. This now covers the heart rate strap too.
- Control commands always go to the trainer. The ERG target is not adjusted to the power meter.
- An FTMS trainer's Cycling Power service is read for what its bike data leaves out.
- Search, the Devices screen, remembered devices, start-up connection and reconnection cover the two new slots. A power meter remembered by an older version moves to its own slot when it connects.

**A speed sensor has no effect on rides.** Ride speed is worked out from power, weight and gradient, and already replaces the trainer's own speed. A speed-only sensor connects and its tile says so; its speed is not decoded.

Out of scope: virtual power from wheel speed, matching ERG to the power meter, two sensors of one kind at once, ANT+, Tacx FE-C.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `trainer-connection`: supported profiles, merged readings, quiet sources, device tiles, remembered devices and start-up connection.
- `device-discovery`: five device kinds, and the slot each one goes to.
- `trainer-control`: who gets commands, and the cadence ERG uses, when sensors are separate.
- `ride-hud`: when the "went quiet" prompt shows.
- `first-run-tour`: a connected power meter still skips the Devices step.

## Impact

- Code: `scripts/trainer_service.gd`, `scripts/ble_device.gd`, `scripts/ble_protocol.gd`, `scripts/ble_backend.gd` (comment), `scripts/web_ble_backend.gd`, `scripts/first_run_tour.gd`, `scenes/devices_screen.gd`, `scenes/ride_screen.gd`, `scenes/main_menu.gd`.
- Native: `native/ble/src/lib.rs` and `RoulibrrBlePlugin.kt`, plus the committed `bin/libroulibrr_ble.so` and Android `.aar`, which must be rebuilt.
- `user://devices.json`: two new keys, `power` and `cadence`. Existing files keep working.
- Texts in 7 languages, the README and the website's user guide.
- `data/trainers.json` is unchanged: power-only models still work, in the power meter slot.
- No new dependency.
