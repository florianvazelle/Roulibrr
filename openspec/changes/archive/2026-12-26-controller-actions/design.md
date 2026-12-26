# Design

## Context

`ZwiftController.actions()` turns a notification into `shift_up`, `shift_down`, `plus` and `minus`, and drops every other button. `TrainerService` re-emits them as `control_pressed`, and `ride_screen._on_control` treats the first of each pair as harder and the rest as easier. Keys take another path: `RideKeys.action_for` names an action, and the end of `ride_screen._input` runs it. That code holds the rules for pause, lap and Settings.

There is one controller slot, and each half of a Play pair is its own Bluetooth device, so a Play rider has one half connected.

### Protocol sources

Read on 2026-12-26, and matching the facts in `archive/2026-12-01-zwift-cog-compatibility/design.md`:

- Ride and Click v2 bits: `RideButtonMask` in [zwift_ride.dart](https://raw.githubusercontent.com/OpenBikeControl/bikecontrol/main/lib/bluetooth/devices/zwift/zwift_ride.dart). Left 0x1, Up 0x2, Right 0x4, Down 0x8, A 0x10, B 0x20, Y 0x40, Z 0x80, shift up/down left 0x100/0x200, shift up/down right 0x1000/0x2000. Also power-up 0x400/0x4000 and on/off 0x800/0x8000. A press clears the bit.
- Click v2 buttons: [zwift_clickv2.dart](https://raw.githubusercontent.com/OpenBikeControl/bikecontrol/main/lib/bluetooth/devices/zwift/zwift_clickv2.dart) lists the arrows, A, B, Y, Z, − as shift up left (0x100) and + as shift up right (0x1000): its layout comment says "minus (shift-up-left)". Its handshake answer is `RideOn` + `02 03`; a Ride's is `RideOn` + `01 03` ([zwift_device.dart](https://raw.githubusercontent.com/OpenBikeControl/bikecontrol/main/lib/bluetooth/devices/zwift/zwift_device.dart), [constants.dart](https://raw.githubusercontent.com/OpenBikeControl/bikecontrol/main/lib/bluetooth/devices/zwift/constants.dart)).
- Play fields: [ControllerNotification.cs](https://raw.githubusercontent.com/ajchellew/zwiftplay/main/Windows/ConsoleApp/Zap/Proto/ControllerNotification.cs) and [zwift_play.dart](https://raw.githubusercontent.com/OpenBikeControl/bikecontrol/main/lib/bluetooth/devices/zwift/zwift_play.dart). Field 1 is 0 on the right half. Fields 2 to 5 are Y/Up, Z/Left, A/Right and B/Down, 6 is the side button, 7 is on/off. 0 means pressed.

The existing table agrees with these for every bit and field it uses.

**Not confirmed on hardware here:** all the newly used buttons (Ride and Click v2 0x1, 0x4, 0x10, 0x80; Play fields 3 and 4), and the Click v2's − on 0x100. The Ride message's bit map being protobuf field 1 is also still an assumption, since that definition is not in the public files.

## Goals / Non-Goals

**Goals:** one entry point for named actions, which a later controller type can feed.

**Non-Goals:** remapping, a generic controller layer, long presses.

## Decisions

### 1. The mapping

| Action | Click | Click v2 | Play left | Play right | Ride |
|---|---|---|---|---|---|
| Harder | + | +, Up, Y | Up | side button, Y | right and left shift up, Up, Y |
| Easier | − | −, Down, B | side button, Down | B | right and left shift down, Down, B |
| Pause or resume | | A, Right | Right | A | A, Right |
| New lap | | Z | | Z | Z |
| Next camera view | | Left | Left | | Left |

Harder and easier are as today, except the Click v2's − (decision 5). Pause is the action a rider needs most, so it gets a button on every half. Z and Left are split between lap and camera so a pair that reports as one device offers all three.

*Alternatives:* the same action on Z and Left, by position: a Click v2 would then lack a camera or lap button. On/off for the missing action on each Play half: rejected, because holding it is expected to switch the controller off, which would add a stray action. Power-up buttons exist only on the Ride, which already has all three actions. Paddles are analog and need a threshold.

### 2. Decode buttons, then name actions

`actions(bytes)` becomes `buttons(bytes)`, returning the pressed buttons' names (or null, as today). One constant, `ZwiftController.ACTIONS`, maps names to `harder`, `easier`, `pause`, `lap` and `camera`, the names `RideKeys.KEYS` uses. Buttons without an action are not decoded.

`_held` keeps buttons instead of actions. Otherwise merging `shift_up` and `plus` into `harder` would lose a shift made while Up is held. As a result, pressing both of the Ride's shift-up buttons together counts as two presses, not one.

### 3. One entry point

The part of `ride_screen._input` after the key is recognised moves to `_do_action(action)`, starting with the "Settings is open" guard. `Trainer.control_pressed` connects to it directly and `_on_control` goes away. `_input` keeps its own Settings check, so keys still reach the sliders.

So the rules come for free: nothing to pause before the ride starts, laps only while recording, the controls reappear, and a demo behaves as with keys. Only the ride screen listens, so buttons do nothing elsewhere. Another controller only has to emit these names through `control_pressed`.

Key repeat stays in `RideKeys.action_for`; controllers never repeat.

### 4. Showing the mapping

The `?` card is 316 px high in the 356 px small window, so a sentence below the rows does not fit (365 to 388 px measured). Instead, the pause, lap and camera rows get their buttons at the right end: the `controller` icon, then a `UI.keycap` per letter, and the `chevron` icon for Right, flipped for Left. The font has no arrow glyphs. They are read from `ZwiftController.ACTIONS`, so the list cannot disagree with the decoder, and shown only while `Trainer.controller` is a connected `ZwiftController` (one that dropped stays in the slot), checked each time the card opens.

The Devices tile shows `capability()` for a connected controller as it does for a trainer. The unused text "Shift and − + buttons" is replaced by "Shift, + and −. On Click v2, Play and Ride, also: A or right arrow to pause, Z for a lap, left arrow for the camera." This also covers touch screens, where `?` is hidden.

### 5. − on a Click v2

The same bit, 0x100, is the Ride's left shift up and the Click v2's −. `ZwiftController` remembers that the handshake answer was `02 03`, and then reads `shift_up_left` as easier. Every other controller keeps it as harder. The answer comes right after connecting, before a rider presses anything, and each connection starts afresh.

*Alternative:* tell them apart by the advertised device type byte, as BikeControl does. Rejected: the backends don't pass manufacturer data on, and the answer is already recognised for the start command.

## Risks / Trade-offs

- [The Click v2's − and its answer are known only from BikeControl's source] → if the answer differs, − keeps shifting up as today. The hardware task checks it.
- [One Play half has pause and only one of lap and camera] → the keyboard and HUD still offer all of them. Using both halves needs a second controller slot.
- [An accidental A press pauses the ride] → a second press resumes it, and the controls come back to show it.
- [A wrong bit in the sources] → a button does nothing or the wrong one of three harmless actions. The hardware task finds it.
