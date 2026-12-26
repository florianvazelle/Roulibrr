# Design

## Context

`TrainerService._apply_mode` decides every command. In `SIMULATION` it sends `gear_watts(...)` as an ERG target when gears are on and cadence is known, else the scaled grade. It runs every frame from `_process` and again from `set_road_grade`, which only `free_ride_world.gd` calls. `_send` skips unchanged values and waits 0.5 s between sends unless forced. The service does not know the ride's speed.

Constraints: `RidePhysics` speed, recorded data and climb and sprint bests must not change. `Mode.ERG` must send exactly what it sends today.

## Goals / Non-Goals

**Goals:**

- One path from road to trainer: road grade → rider's settings → gear → freewheel → send.
- Pure static functions for the maths, so they are tested without a trainer.

**Non-Goals:**

- Air density by altitude: `RidePhysics` uses sea-level air, and the trainer should feel the same air.
- Road surface resistance: routes have no surface data.
- Settings for downhill strength or freewheeling, and a fixed grade step per gear as an alternative feel.
- Counting flywheel spin-down watts as 0 in the speed model or the recording.
- ERG changes, including a periodic resend.

## Decisions

### 1. Gear as a grade

A trainer in simulation pushes back with `m·g·(grade + crr) + cw·v_t²` at its own speed `v_t`. In virtual ratio `r` with the bike in real ratio `r0`, let `k = r / r0`. The flywheel turns at `v_t = v / k`, and the gear feels right when the trainer's force is `k` times the road's. Solving for the grade (as fractions):

```
g_eff = k·(g + crr) + (k·cw·v² − cw·(v/k)²) / (m·g0) − crr
```

It is a static `TrainerService.gear_grade(g, real_ratio, speed, mass_kg, grade_pct)`, clamped to −25…40 %. `v` is the ride's physics speed and `m` is `rider_mass_kg`. With `k = 1` it returns the grade unchanged.

*Alternative:* keep the ERG target and smooth it. Rejected: the lag comes from the trainer's ERG loop, and it still needs cadence.

### 2. Constants shared with the speed model

`crr` is `RidePhysics.CRR` and `cw` is `0.5 × AIR_DENSITY × CDA` = 0.196. `BleProtocol.simulation` takes them as its defaults (bytes 40 and 20), and `gear_grade` uses the same values. The formula is only right when the trainer uses the coefficients it assumes.

### 3. Speed comes in with the grade

`set_road_grade(grade_pct, speed := 0.0, wind_mps := 0.0)`. The world passes its `speed`, and a grade of 0 while paused or finished. `_exit_tree` calls `set_road_grade(0.0)`.

### 4. Scaling

`BleProtocol.trainer_grade` keeps its signature: `road × difficulty`, × 0.5 when negative, × mass ratio, clamped to ±`max_grade`. The max grade caps the road, not the gear, so a hard gear on a steep road can exceed it, up to 40 %.

`MAX_TRAINER_GRADE` (20) stays the setting's upper limit, a new `DEFAULT_MAX_GRADE` is 15, and `MIN_TRAINER_GRADE` goes away. Difficulty defaults to 0.75, in both the variable and `load_settings`.

### 5. Freewheel

The service keeps `_pedalling_since` from the service clock: −1 while coasting, else the time pedalling began. It reads `live_values()`, so a silent trainer counts as coasting. `share = clamp((now − since) / 2, 0, 1)` multiplies the grade after the gear, only when positive. This is separate from `_pedal_since`, the ERG ramp's timer with its own 20 rpm threshold.

### 6. Send timing

In `SIMULATION`, `_send` gets a minimum interval: 0.25 s while a shift is pending or the share is between 0 and 1 or just changed, else 1 s. `shift()` sets a pending flag instead of forcing, and the next frame past the interval sends it. The first shift after a quiet 250 ms still goes out at once. Forced sends (mode change, settings, reconnection) stay immediate.

Speed is now part of the grade, so the value changes nearly every frame. The interval, not the unchanged check, is what limits traffic.

Only the `set_road_grade` call resends an unchanged value after 1 s. `_process` keeps skipping unchanged values, so nothing repeats in the menus.

### 7. Real gear and starting gear

`real_chainring := 50` and `real_cog := 17`, saved under the same names, clamped on load. 50×17 (2.94) sits midway between 34×14 (2.43) and 50×14 (3.57), the two likely setups with a 14-tooth Zwift Cog, so an unset value is never far off.

`start_gear()` is the gear with the smallest `|ln(ratio / real_ratio)|`: 17 for 50×17, 15 for 34×14, 19 for 50×14. It replaces the `START_GEAR` constant. `load_settings` and `set_real_gear` set `gear` to it.

The Devices screen shows two `_slider` rows under the switch while it is on.

### 8. Simulated trainer

It has no flywheel, and feeding it `g_eff` would make its power creep up for a minute while the ride's speed builds. The service instead gives it the current gear (or the starting gear when gears are off) and the rider's mass, and sends the scaled road grade before gear and freewheel. Its power is `gear_watts(gear, cadence, mass, grade)`, the steady state of the same model, so demos behave as today. `gear_watts` stays for this and for `Demo.start_rider`.

### 9. Repeated rejections

`BleDevice` emits `failed` for every rejected command. With a resend each second that would be a toast a second, so it remembers the ops already reported and forgets an op when it succeeds.

## Risks / Trade-offs

- [The real gear is wrong, for example a Cog rider who never sets it] → every gear feels uniformly harder or easier, and shifting still works. The hint text says why it matters.
- [A rider with a normal cassette shifts it with virtual shifting on] → both shifts add up, as on a real bike. The starting gear is neutral only in the configured real gear.
- [Some trainers limit or ignore grades above about 20 %] → the hardest gears on steep roads stop getting harder. The −25…40 % clamp bounds what is sent.
- [Rider weight no longer raises resistance in a gear by itself, since a trainer applies a grade for the mass it assumes] → the Trainer mass setting covers it, as it already does with gears off. The ride's speed still uses the real weight.
- [A trainer supports ERG but not simulation] → gears no longer work on it. It is told once, and the ride continues.
- [Lower wind coefficient] → the flat feels lighter at high flywheel speed than before, with gears off too.
- [Feel can't be proven by tests] → one task is a ride on a real trainer.

## Migration Plan

Settings files need no migration. `_save_settings` writes every value at once, so anyone who has changed any trainer setting already has 50 % and 20 % stored and keeps them. The new defaults reach only profiles without a settings file. Rolling back ignores the two new keys.
