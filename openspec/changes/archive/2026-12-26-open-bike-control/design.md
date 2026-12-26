# Design

## Context

Backends name services and characteristics by a 16-bit short id (`"2ad2"`). `"0001"`–`"0004"` stand for Zwift's vendor UUIDs; each of the three backends has its own small mapper. `TrainerService._on_connected` builds a `ZwiftController` for the controller slot and forwards its `pressed` signal to `control_pressed`.

This change is applied last of seven. `controller-actions` gives controllers the action names `harder`, `easier`, `pause`, `lap` and `camera`, connects `control_pressed` to `ride_screen._do_action` with the keyboard's rules, and shows a text about the buttons in the Devices tile. `sensor-merging` and `tacx-fec` touch the same service lists and mappers, so names and line numbers below must be read against the code as it is then.

## Protocol facts and sources

Checked on 2026-12-26 against the official repository, [OpenBikeControl/openbikecontrol-protocol](https://github.com/OpenBikeControl/openbikecontrol-protocol) at commit `807ffe2` (2026-12-21): [BLE.md](https://github.com/OpenBikeControl/openbikecontrol-protocol/blob/main/BLE.md) and [PROTOCOL.md](https://github.com/OpenBikeControl/openbikecontrol-protocol/blob/main/PROTOCOL.md), also published on [openbikecontrol.org](https://openbikecontrol.org).

| What | UUID | Properties |
|---|---|---|
| Service, advertised | `d273f680-d548-419d-b9d1-fa0472345229` | |
| Button State | `d273f681-…` (same base) | read, notify |
| Haptic Feedback, unused | `d273f682-…` | write |
| App Information | `d273f683-…` | write, write without response |

- Button State: `[0x01, id, state, id, state, …]`. State 0 is released, 1 is pressed, 2–255 is an analog value. It lists only the buttons that changed, and is sent only on a change.
- One physical button may send several ids in one message, for example Shift Up + Increase Difficulty + Select, so every app finds one it knows.
- App Information: `[0x04, 0x01, id length, id, version length, version, count, button ids]`, strings of at most 32 bytes, app id in lowercase. Apps SHOULD send it right after connecting; it is optional. A count of 0 means "all buttons".
- Ids used: `0x01` Shift Up, `0x02` Shift Down, `0x30` Increase Difficulty, `0x31` Decrease Difficulty, `0x33` Pause, `0x34` Resume, `0x35` Lap, `0x40` Camera View.

Compared with VeloPopuli's `obc.rs` (GPLv3, read only as a reference): UUIDs, message formats and ids all match the official documents. Differences and oddities:

- VeloPopuli also uses `0x32` Skip Interval, which is left out here (decision 4).
- VeloPopuli has no rule for a button held at connection, beyond tracking presses outside a ride.
- The official example app writes App Information without response, although the characteristic takes both. The backends already prefer a write with response, which also allows more than 20 bytes.
- The official mock device starts with the value `[0x00, 0x00]`, which is not a button message. Any message not starting with `0x01` is ignored.
- A [version 2 draft](https://openbikecontrol.org/v2) adds a trainer service and a 16-bit advertised id (`0xFC13`), and says the version 1 button messages stay as they are over Bluetooth. Nothing is done for it until it is final.

## Goals / Non-Goals

**Goals:**

- Reuse the controller slot, its reconnection and the shared actions unchanged.
- Decoding testable from bytes, without a backend.

**Non-Goals:** see "Out of scope" in proposal.md.

## Decisions

### 1. Short ids `f680`, `f681`, `f683`

The backends already shorten a UUID to the low 16 bits of its first group, so `d273f680-…` becomes `f680` by itself. Only the other way needs one more branch per backend: `f680`–`f683` give `d273XXXX-d548-419d-b9d1-fa0472345229`. No assigned Bluetooth service uses these ids. The service id also joins each backend's known services, its "controller" scan and its "any" scan; on the web, it joins `known` (which feeds `optionalServices`) and the controller filters.

*Alternative:* full UUIDs through the whole pipe. Cleaner, but it changes every backend and every constant for no gain here.

### 2. One decoder, `ObcButtons`, held by `BleDevice`

`scripts/obc_buttons.gd` holds the ids, the action table, the held set and the app information. A `BleDevice` whose services include `f680` creates one, whatever its slot, and emits `pressed(action)`, a signal moved up from `ZwiftController`. The service connects it to `control_pressed` for every device. A controller is therefore a plain `BleDevice`: a class of its own would have had nothing left to do. The service adds the id to `WANTED["controller"]`; if a controller offers both protocols, OpenBikeControl wins because it is the documented one.

On creation the device subscribes to `f681`, then writes the App Information to `f683`, after all its other setup. Subscribing first means a controller that refuses the optional write still works.

### 3. From ids to one action

A const table maps ids to actions, in id order, which is also the priority. `ObcButtons` keeps the set of held ids, because messages list only changes.

For each message: remember the actions held before, apply every `(id, state)` pair (any state but 0 is held), then emit the first action in table order that is held now and was not before. This gives:

- Shift Up + Increase Difficulty in one press is one "harder", even when they come in two messages.
- A repeated or changing non-zero state does not fire again.
- Pressing Lap while Shift Up is held still laps.

Both shifting and difficulty ids become harder/easier, so the shared handler decides between gear, ERG power and intensity as it does for the keyboard. VeloPopuli needs the ride's context in its decoder for this; here it is not needed.

Unlike the Zwift decoder, two different "harder" buttons count once while the first is held: ids don't say which physical button they came from.

Two physical buttons pressed at the same instant and sent in one message give one action. That can't be told apart from one button with two ids.

A truncated last pair is dropped; unknown ids change nothing.

### 4. Pause, Resume and Skip

`0x33` is the shared `pause`, which toggles, so a controller with a single Pause button can also resume. `0x34` needs a new shared action `resume` that acts only while the ride is paused: mapped to `pause`, it would pause a ride that is running. It is one branch in `_do_action`, whose last branch would otherwise take it for "easier".

Skip Interval is left out. There is no shared skip action or key: the HUD's Skip button does it inline, it can't be undone, and one stray press would lose a workout step. Not listing `0x32` in the App Information tells the controller so.

### 5. A button held at connection

A controller that follows the protocol sends nothing for it until the release, which does nothing. One that announces its current state after the subscription would look like a new press. So messages in the first second after connecting (`SETTLE_SECONDS := 1.0`) only update the held set. The service gives the device its `connected_at` from its own clock, and already stamps `last_data_at` before each message, so tests can fake time. A real press in that second is lost, which is harmless.

*Alternatives:* reading the Button State characteristic at connection, which needs a read command in three backends; treating the first message as the starting state, as fits Zwift's full-state messages, which here would swallow the rider's first press.

### 6. What the app says about itself

App id `roulibrr`, version from `application/config/version`, and the ids of the action table. Both strings are cut to 32 bytes. With version 0.3.0 the message is 26 bytes:

`04 01 08 "roulibrr" 05 "0.3.0" 08 01 02 30 31 33 34 35 40`

Nothing else is sent: no profile name, weight, FTP or device id.

### 7. A trainer with buttons

A device has one slot, and the trainer slot comes first. The Stages SB200 smart bike offers this service next to its trainer service ([announcement](https://bikecontrol.app/blog/stages-sb200-openbikecontrol/)), so it connects as the trainer, and decision 2 makes its buttons work there with the same rules. A separate controller can still take the controller slot; each device keeps its own held buttons.

- It may be listed, or picked in the web chooser, as a controller. A device picked for the controller slot that has both Fitness Machine and `f680` becomes the trainer. A trainer without `f680` is still refused there.
- The FTMS subscriptions and the control request go first, so trainer control never waits for the buttons.
- A refused subscription or write gives one error message and nothing else.
- An unanswered one blocks the link, and the backends drop a device for that (Android after its own 30 s). To avoid a drop at every reconnection, a trainer that drops within 40 s of connecting comes back without its buttons, and gets them again at the connection after that. A drop for another reason in that time costs the buttons until then.

The trainer's Devices tile is unchanged.

### 8. Texts

`controller-actions` explains the buttons in the connected controller's Devices tile, with a text that names Zwift's A, Z and arrows. That is wrong here: which physical button sends what is set on the controller or in its app. So `kind_label()` returns "OpenBikeControl controller", and `DevicesScreen.capability()` maps it to one new text: "Shift, pause, laps and camera, on the buttons you set up on the controller or in its app."

The `?` list shows Zwift's button letters only for a `ZwiftController`, so it shows none for this one.

### 9. Bluetooth log

`bluetooth-log` keeps only 10 bytes of messages it has no rule for. `f681` and `f683` hold button ids and the app's own name, nothing personal, so they are logged in full. The names "OpenBikeControl" and "BikeControl" join its known words.

## Risks / Trade-offs

- [No OpenBikeControl device was available while planning] → Byte tests follow the official examples; a hardware task uses the BikeControl app or the official Python mock device, and stays open until done.
- [The App Information is longer than the 20 bytes of a minimum-size packet] → Writes with response are split by the system. If a controller only takes the other kind, the write may fail and show a Bluetooth message, but the buttons, subscribed first, still work. The hardware task checks it.
- [A controller that repeats its state, with a button held for over a second from connection] → One action fires. The protocol forbids such repeats.
- [No Stages SB200 was available] → Its buttons are tested on the fake backend only.
- [`Slot chosen from services` and `Pairing a controller` are also edited by earlier changes] → The first task rebases these deltas on the specs as they are then.
