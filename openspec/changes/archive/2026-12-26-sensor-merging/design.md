# Design

## Context

`TrainerService` holds `trainer`, `heart_rate` and `controller`. The `trainer` slot takes FTMS or Cycling Power, and much of the app reads `trainer == null` as "nothing to ride on": the ride screen then starts the simulated trainer, and the recorder gets no values.

Freshness is one timestamp per device, stamped by every notification. Control point replies count, so a trainer that only acknowledges commands never looks quiet. The strap has no freshness check.

Every ride runs in `free_ride_world.gd`, which writes its own physics speed to the recorder each frame. Device speed never reaches a ride.

This change assumes `trainer-connection-fixes` is applied: cadence drops to 0 after 2.5 s without a crank event, a heart rate of 0 is ignored, and connection attempts time out.

## Goals / Non-Goals

**Goals:**

- One place decides which source wins: `live_values()`.
- Riding with only a power meter, or with the simulated trainer, works as today.

**Non-Goals:**

- A general device registry with priorities per kind, as in velopopuli's `Hub`. Five fixed slots and three ordered lists are enough.
- Power matching, sensor calibration, and choosing the source by hand.

## Decisions

### 1. Two new slots, one accessor

New variables `power_meter` and `cadence_sensor`, with slot kinds `power` and `cadence`. A constant map from kind to variable name, used with `get()` and `set()`, replaces the per-kind branches in `disconnect_kind`, `_on_connected` and `_on_disconnected`. `device(kind)` serves the Devices screen.

`main_device()` returns the trainer, else the power meter. It replaces `trainer` wherever the question is "is there something to ride on":

- the recorder feed in `_process`
- ride screen: starting the simulated trainer, the status row, the Reconnect button, the device name and `Recorder.note`

`first_run_tour.gd` checks both devices, so a dropped trainer beside a connected power meter still skips the Devices step.

The Home pill lists trainer, power meter and strap. A cadence sensor alone is not something to ride on.

*Alternative:* leave a lone power meter in the trainer slot and move it when a trainer connects. Rejected: the same device would change slots with connection order.

### 2. Which slot a device takes

`WANTED` becomes trainer `[FTMS]`, power `[CYCLING_POWER]`, hr, cadence `[SPEED_CADENCE]` (`1816`), controller. `kind_for` tests them in that order, so a trainer that also has Cycling Power is a trainer, a power meter that also has Speed and Cadence is a power meter, and a strap that also measures speed stays a strap.

On connection, a search uses `kind_for`. So does a scan or a retry for `trainer` or `power` when `kind_for` gives either of those two. Any other scan keeps today's check and refusal message.

The backends' `trainer` filter keeps both FTMS and Cycling Power: some trainers advertise only Cycling Power, and an old file may hold a power meter under `trainer`.

### 3. Remembered devices

`devices.json` gains `power` and `cadence`. An old file with a power meter under `trainer` needs no migration step: it is retried as `trainer`, decision 2 puts it in `power`, and the `trainer` entry is erased when it equals the new `power` entry. Id and name are both compared, because the web build restarts its ids at 1 in every session.

The ride screen restores an interrupted ride by scanning for whichever of `trainer` or `power` has the noted id. Its Reconnect button scans for `trainer`, or for `power` when only a power meter is remembered.

### 4. Freshness per reading

`BleDevice` writes values through one `_store(key, value)` (`_set` is a Godot virtual), which drops power outside 0–3000 W (moved from `on_notified`) and stamps `_seen[key]` with `last_data_at`. `reading(key, now)` returns the value when the device is connected and the stamp is under `QUIET_SECONDS` old, else null. Control replies no longer count as data.

A packet with unchanged crank counters re-stamps the cadence it leaves in place. A sensor that keeps sending while the rider is stopped then reads 0, by the 2.5 s rule, rather than absent.

*Alternative:* keep one stamp per device. Rejected: a trainer whose power stops while other data continues would keep its last watts and block the fallback.

### 5. Merging

`live_values()` takes the first non-null reading from an ordered list per key, as in the proposal. Speed stays the trainer's, else the flat-road model.

`is_quiet()` becomes: live power is null, and the trainer or the power meter has sent power before. A power meter that fails while the trainer still sends power shows no prompt.

A switch of source has no smoothing and no message. A dropped connection already has its notification.

### 6. Simulated trainer

It stays exclusive with a power meter, as when they shared a slot: `use_simulated()` drops the power meter and cancels its retries, and connecting a power meter removes the simulated trainer. The cadence sensor stays connected but is ignored, since the pretend rider's cadence sets the simulated power. The strap still counts.

### 7. Trainer with a Cycling Power service

`BleDevice` subscribes to Power Measurement whenever the service is present, not only without FTMS. Keys that Indoor Bike Data has supplied are remembered, and the Cycling Power decoder skips those, so the two never alternate.

### 8. Speed and cadence sensors

`parse_speed_cadence` reads the flags of `2A5B`, skips the 6 wheel bytes when present, and returns `crank_revs` and `crank_time`, the keys `crank_cadence` already takes. The cadence step of the Cycling Power branch moves to one function that both use, so the 2.5 s rule covers both. Both profiles count crank time in 1/1024 s.

The measurement is subscribed only when the device has neither FTMS nor Cycling Power: two crank counters in one device would corrupt each other.

A packet with wheel data and no crank data marks the sensor speed only, until crank data appears. `state_changed` fires when that changes, so the tile updates.

*Alternative:* decode wheel speed into live speed. Rejected: every ride overwrites it, so it would show nowhere.

### 9. ERG

The target goes to the trainer unchanged. With a meter that reads 5 % above the trainer, the HUD and recording show about 5 % over target.

The ramp from standstill uses the merged cadence, so a separate sensor serves a trainer that sends none. Absent cadence leaves the ramp as it is; only a real reading under 20 rpm resets it. A sensor whose battery dies mid-interval must not halve the target. Connecting a trainer resets the ramp, as today.

### 10. Devices screen

Five tiles in the existing grid: Trainer, Power meter, Speed / cadence, Heart rate, Controller. The power meter tile says "Used instead of the trainer's power" when a trainer is connected, else today's "Power only" text. A speed-only sensor says "Speed only: ride speed comes from your power".

The picker closes when the picked device is connected in any slot. A trainer that advertises only Cycling Power is listed as a power meter and connects as a trainer.

Icons exist already: `bolt` for power and `cadence`.

## Risks / Trade-offs

- [Separate speed and cadence pods share a slot, so picking the speed pod disconnects the cadence pod] → the tile then says "Speed only", and the rider picks the other pod. The two can't be told apart before they send data.
- [Trainer and meter disagree, so power jumps when one drops out] → accepted. A smoothed value would hide which source is used.
- [A dual-sided meter that sleeps when the rider stops falls back to the trainer's flywheel watts] → the existing coasting and auto-pause rules handle those, as for a trainer alone.
- [More devices connected at once on weak adapters] → checked on hardware (task 6.2).
- [A new GDScript side with an old native library finds no speed and cadence sensors] → the rebuilt libraries ship in the same change.
- [The specs for the Devices screen describe an older layout with a Search button and a banner] → the restated requirements describe the Scan switch and tiles the code has today; one scenario keeps its old name, "Ready banner", because archiving matches on names.
- [Later changes edit the same requirements] → the deltas restate only requirements that must change. Cadence decoding is a new requirement, to stay clear of `trainer-connection-fixes`.

## Migration Plan

None needed: see decision 3. An older version reading a new file ignores the new keys, and its power meter has to be picked again.
