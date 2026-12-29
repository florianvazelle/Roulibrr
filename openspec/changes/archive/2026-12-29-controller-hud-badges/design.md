# Design

## Context

See proposal.md for the motivation. What shapes the approach:

- `ZwiftController.ACTIONS` is one table for every model. `BleDevice.pressed` → `Trainer.control_pressed` → `ride_screen._do_action` carries presses only; nothing reports a release.
- A Click and a Play both use service `0001`. The first byte of a button message tells them apart (`0x37`, `0x07`), and a Play message's field 1 gives the half. A Ride and a Click v2 use `fc82` and have the same letters and arrows.
- There is one controller slot, so a Play rider has one half connected: five usable buttons.
- `_hideable` controls fade after 4 s. In large windows they sit at the top left and top right, and the trainer card (ERG, pair, Skip, +1 min) never fades. In small windows the controls float over the ride and the trainer card is inside "More".
- `UI.keycap` hides itself on touch screens.
- The main `ride-hud` spec still describes the large layout as a bottom-left card, which the code no longer does. This change follows the code and leaves that text alone.

## Goals / Non-Goals

**Goals:** one source for what a button does and what the HUD says it does.

**Non-Goals:** remapping, a second controller slot, focus navigation of menus or Settings, new OpenBikeControl ids, and showing hold progress for Skip.

## Decisions

### 1. The mapping

| Action | Ride, Click v2 | Play left | Play right | Click |
|---|---|---|---|---|
| Harder | shifters or +, Up | Up | side button | + |
| Easier | shifters or −, Down | side button | B | − |
| Pause; hold 2 s to finish | A | Right | A | |
| Lap | Z | | Z | |
| Camera | Left | Left | | |
| ERG on or off | Y | Down | Y | |
| Skip block (hold 1 s) | Right | | | |
| +1 min | B | | | |

Each half of a Play keeps both directions and pause, and gives its one duplicate to ERG. Lap or camera, Skip and +1 min stay on screen there; a second slot would be the real fix.

`ACTIONS` stays the Play table with the two ERG changes, plus the shifters and Click buttons. A small `RIDE_ACTIONS` holds the entries that differ on `fc82`: `right` skip, `b` extend, `down` easier. Lookup is the Ride table first when the service is `fc82`, then `ACTIONS`. The Click v2 − rule stays.

*Alternative:* a full table per model. Rejected: most entries repeat.

**Click v2 halves (added after a hardware log, 2026-12-28).** The left half passes on both halves' buttons, but went silent 50 s after connecting: it asks for an unlock only Zwift can answer. BikeControl's fix is the right half alone, + up and B down, so B is `easier` there and +1 min, Camera and Skip stay on screen. Only the desktop library names the half, so an unnamed one counts as the right.

*Alternative:* reconnect the left half every minute, as BikeControl also offers. Rejected: presses are lost during the gap, and a workout is when they matter.

### 2. Finish is a long pause

It needs no extra button, works on both Play halves, and the ride is already paused while the rider holds, so changing your mind costs nothing. The hold is 2 s, longer than the on-screen 1 s, because a slow press of A is common when tired.

*Alternative:* hold B on the Ride. Rejected: a Play could not finish, and the rule would differ per model.

### 3. Releases

`BleDevice` gets a `released(action)` signal beside `pressed`, forwarded as `Trainer.control_released`. `ZwiftController` emits it for buttons that leave `_held`, and for all held buttons in `on_disconnected()`, so a lost link can't finish a ride. OpenBikeControl devices never emit it, so the HUD must not start a hold for them: it starts one only when `Trainer.controller` is a connected `ZwiftController` whose `_held` contains the action's button. `on_notified` must therefore update `_held` before it emits; today it does so after. This also covers a smart bike's Pause button arriving on the same signal.

The hold itself lives in `ride_screen`, which owns `finish_ride` and the Finish fill. `_finish_down` takes the duration. The controller release cancels without the "Hold to finish" note. Skip uses the same start and cancel with a 1 s tween and no fill. Opening Settings cancels any hold.

### 4. Skip needs a hold

`archive/2026-12-26-open-bike-control/design.md` decision 4 left Skip out because it can't be undone and a stray press loses a workout step. A 1 s hold answers that. +1 min is a plain press: a stray one is mild, and Skip ends the extra time.

### 5. ERG

The action flips `_erg.button_pressed`, so the switch's own `toggled` handler runs. It is ignored when `_erg` is null, not `visible` (its own flag, since the small layout keeps it in a closed card), `disabled`, or a workout has no player yet. It then flashes "ERG on" or "ERG off", because small windows hide the switch.

### 6. Labels

`ZwiftController.labels()` returns action → button name for this device, from the same tables the decoder uses: letters and arrows only, first match wins, limited to the buttons of the known model. It is empty for a Click, for a Play before its first message, and when disconnected. A Play's half is read from any `0x07` message, pressed or not.

`UI.controller_cap(parent, button)` draws a letter keycap or a chevron (`chevron`, `chevron-up`, `chevron-down`), visible on touch screens. `ride_screen` adds one label holder per control, over the button's bottom corner and ignoring the mouse, so no button changes size: the top row has no room for wider buttons at 1152 px. Hold labels put the word "Hold" before the cap.

`_process` compares `labels()` with the last value and refreshes on a change, which covers connecting, dropping and the Play's first message without a new signal. + and − have a pair in the trainer card and one for the simulated effort; the label goes on whichever `RideKeys.apply` would change now.

The key list rows are refilled from `labels()` when the card opens.

### 7. Always visible

Large windows: `_auto_hide` doesn't count idle time while labels are shown. For a Click or OpenBikeControl nothing changes.

Small windows: controls that never fade would cover the road, so a legend row appears instead when they fade. It sits in `_overlay` above the bottom row, not under the top row, where the banner is. Each entry is a cap and the action's existing icon (pause, flag, camera, stop) or short word (ERG, Skip, +1 min, +, −).

## Risks / Trade-offs

- [Riders used to Y, B or the right arrow lose them for shifting and pausing] → shifters, Up, Down and A still do it, and the labels show the change. Mention it in the release notes.
- [The Zwift letters and arrows come from other projects' source and are unconfirmed on hardware here] → a wrong bit would now also show a wrong label. Skip and Finish need a hold, so a wrong bit can't do either by a tap. The hardware task checks each button.
- [A missed release message would finish the ride] → the finished ride is saved and has its report; a dropped link cancels the hold.
- [The screen is busier in large windows] → only with a labelled controller connected.
- [Longer words in some languages could overflow the legend] → the fit check runs it in all seven languages. On a route the elevation profile is 12 px thinner while the legend can show, or it would cover the banner.
