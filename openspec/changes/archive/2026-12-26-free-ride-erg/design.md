# Design

## Context

`TrainerService._apply_mode` already sends ERG targets with the ramp from standstill, and is called every frame. `Mode.ERG` is only ever set by `WorkoutPlayer`. The world sets `Mode.SIMULATION` when a free ride loads, then passes the road grade every frame whatever the mode, 0 while paused or finished.

The − + pair, the keys and the controllers all go through `RideKeys.target` and `ride_screen._trainer_side`. `RideKeys.apply` always asks `target` as if outside a workout, so `target` cannot tell a free ride's ERG from a workout's by the mode alone.

Constraint: a workout must send exactly what it sends today, including its half target while paused.

## Goals / Non-Goals

**Goals:**

- One flag in the service says "free ride ERG"; everything else derives from it.
- No second way to send a target or to step a value.

**Non-Goals:**

- Remembering the target or the switch between rides, or after continuing an interrupted ride.
- A setting for the step, the limits or the start value.
- Changing `RidePhysics`, sprints or climb bests in ERG.

## Decisions

### 1. One flag: `free_erg`

`TrainerService.free_erg` is true while a free ride's ERG is on, with `mode == Mode.ERG` and the target in the existing `erg_watts`. `set_mode` clears it, so the world and the workout player end it without knowing about it.

- `hold_power(recent: Array, ftp: int)` picks the start target, resets the ramp, sets the mode and the flag, and applies at once.
- `release_power()` sets `_pedalling_since` to now, then `set_mode(Mode.SIMULATION)`.
- `step_erg(direction)` moves `erg_watts` by 10 W within 50–1000 and calls `_apply_mode(false)`.

`gears_active`, `gears_off_reason` and the debug view need no change: they already look at the mode.

*Alternatives:* a third `Mode` — every `match` and comparison on the mode would need it. Passing `in_workout` through `RideKeys.apply` — more callers to touch, and the service still needs the flag for pauses.

### 2. Start target

`static free_erg_start(recent, ftp)`: the mean of the last 30 recorded power samples, missing ones left out. With fewer than 10 samples or a mean under 50 W, 60 % of FTP. Snapped to 10 W and limited to 50–1000 W.

It is worked out each time the switch goes on, so the target always starts close to the current effort. Ten samples keep a standing start's surge from becoming the target. 60 % is an easy endurance pace that nobody has to chase.

### 3. Steps do not force a send

`set_erg` forces a send, and a held key repeats about 30 times a second. `step_erg` relies on the existing 0.5 s spacing instead: the first press goes out at once if nothing was sent just before, and `_process` sends the last value of a burst.

### 4. Not recording means a flat road

In the `Mode.ERG` branch, when `free_erg` and the service's `recorder` is not `RECORDING`, reset `_pedal_since` to -1 and `_send("sim", 0.0, force)`, then return. That covers waiting for the first pedal stroke, pause, auto-pause, the open settings and a finished ride with one condition, and resuming starts the ramp again. The mode stays ERG, so the HUD keeps showing the target, which can still be changed. A null recorder (tests, `trainer_check.gd`) counts as recording.

Pausing takes effect within the 0.5 s spacing. During the 3 s before an auto-pause the ramp's standstill half already applies.

Grade 0 is sent without a gear, since gears are not in use. Trainers have no "let go" command that all of them honour, and 0 % is what a paused ride sends today.

*Alternative:* have the HUD switch to `SIMULATION` on pause and back. Rejected: the gear would reappear and the buttons would shift it while paused.

### 5. Leaving

`ride_screen._exit_tree`, when `Trainer.free_erg`: `set_road_grade(0.0)`, then `release_power()`. The grade goes first, because the forced send would otherwise carry the last climb. The HUD leaves the tree before the world, whose own flat road then changes nothing.

### 6. Back to the road

Resetting `_pedalling_since` reuses the freewheel's 2 s ramp: uphill grade starts at 0 and comes back with up to four commands a second. Descents apply at once, at half strength as always. The simulated trainer has no freewheel ramp and jumps, as it does after a coast.

### 7. Ramp when switched on

`hold_power` resets `_pedal_since`, so turning ERG on always starts at half the target and reaches it in 6 s, pedalling or not. Without the reset, the first time would ramp and later ones would not, depending on a stale timer.

### 8. A trainer without cadence

The ramp uses the merged `live_values().cadence`, and a missing cadence leaves its state as it is, so a trainer that never sends one would stay at half the target for ever. With `free_erg` and no cadence, standstill is `_is_coasting()`, which falls back to power: a cadence sensor that dies mid-ride doesn't halve the target while there is power. Workouts keep the present rule.

### 9. HUD

- `_erg` is also built for free rides, whatever is connected, unpressed, and shown from `_update_buttons` by `Trainer.controllable()`, since a trainer can connect or drop mid-ride. A workout keeps its present condition and starts pressed.
- Its handler calls the player in a workout, else `hold_power` with the recorded power samples and the FTP, or `release_power`.
- `RideKeys.target` returns `"erg"` after the gear and before the simulated effort, when `free_erg` and the trainer is controllable. `apply` already hands anything but a gear or effort to the HUD, whose `_trainer_side` gets an `"erg"` case.
- `HudFormat.adjust_parts("erg", w)` gives "Target", the watts and "W".
- The target also shows beside the power ("176 / 180 W"), through the label workouts use. In small windows the pair sits behind "More", so this is the only place it is always seen.

- The ERG row made the small windows' "More" card taller than the window before the start, where it also holds the time of day (it was already 11 px over). Its content now scrolls when it is too tall, and Close stays in view.

### 10. Speed in the world

Nothing to change. Speed already comes from the real power and the full grade in every mode, so holding 180 W up a climb slows the avatar while the trainer stays at 180 W, as workouts do. `road_speed` keeps being updated in ERG, so gears get the right speed when the road comes back.

## Risks / Trade-offs

- [A low target on a steep climb stops the avatar: `RidePhysics.step` floors speed at 1 m/s when turning watts into force, so an 84 kg rider plus bike cannot move at 50 W above about 5.7 %, or at 120 W above about 14 %] → the same happens today in workouts and at low power. The rider raises the target. Fixing the floor would change every ride's speed, so it is left for its own change.
- [On the simulated trainer, Up and Down stop changing the cadence while a free ride's ERG is on] → "Your effort" keeps its own buttons.
- [ERG death spiral: cadence falls, the trainer pushes harder] → same trainer behaviour as in workouts; stopping under 20 rpm halves the target and eases it back in.
- [Sprints on a route cannot be answered in ERG] → the rider turns ERG off or raises the target.
- [The trainer drops with ERG on] → the switch and the target hide, and the reconnection sends the target again from half, since the new device has no cadence yet.
- [Feel can't be proven by tests] → one task is a ride on a real trainer.

## Spec notes

- "Metrics card" and "Control and mode card" were longer than strict validation allows once modified. The target, ERG switch, simulated effort and status line sentences became requirements of their own, with the same meaning.
- `controller-actions` renames the controller actions to the ride keys' names. Nothing here depends on which names are in use, since both end in `RideKeys.apply`.

## Assumptions

- The switch reads "ERG", as in workouts, and needs no hint.
- Changing the target before the first pedal stroke is allowed.
- The keys' help text already covers it ("or +", "or −").
