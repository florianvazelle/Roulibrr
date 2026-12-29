# Design

## Context

`ObcButtons.read()` returns one action per message, `BleDevice` emits it as `pressed`, `TrainerService` forwards it as `control_pressed`, and `ride_screen._on_control` runs it. Nothing listens outside a ride. Zwift controllers share that path and must not change.

Protocol source: [openbikecontrol-protocol](https://github.com/OpenBikeControl/openbikecontrol-protocol) at `807ffe2` (2026-12-21), checked on 2026-12-28; its `main` had nothing newer. BikeControl was read at `e6bdfec` (2026-12-28).

- Values: 0 released, 1 pressed, 2–255 analog. Gear Set is position + 1. Look Around is (value − 0x80) / 126, with 1 and 0xFF to be ignored.
- BikeControl can send press and release back to back, so nothing may depend on a hold. It sends only ids listed in the App Information.
- Vibration: `[0x03, pattern, duration, intensity]` to `f682`; 0 means the default. Patterns used: 0x02 double, 0x05 success, 0x06 warning.
- With the default Bluetooth packet a write over 20 bytes is split by the system. BikeControl reassembles the App Information; it is already 26 bytes and grows to 44 with version 0.3.0.

## Goals / Non-Goals

**Goals:** one decoder, testable from bytes; Zwift controllers unchanged.

**Non-Goals:** remapping inside the app, combinations of buttons, a read command in the backends (so no battery level).

## Decisions

### 1. Three outputs from the decoder

One physical press can carry a ride id and a menu id, and only the app knows which applies. So `read()` keeps returning the ride action, and stores two more results of the same message on itself: `menu`, the first newly held menu id, and `look`, −1 to 1. `BleDevice` emits `pressed(action)`, `menu_pressed(name)` and `look_changed(amount)`.

The table grows in priority order: the 8 present ids, then `0x32` skip_now, `0x36` previous, `0x38` erg, `0x39` break, `0x3C` cruise, `0x44` hud, `0x45` map, `0x24` screenshot, `0x16` menu, `0x10` harder, `0x11` easier. `skip_now` is separate from Zwift's `skip`, which waits for a hold.

*Alternative:* one list of all pressed ids for the listeners to sort out. Rejected: every listener would repeat the priority rule.

### 2. Values travel inside the action

`gear:12`, `camera:1` and `cruise:250` are strings, so the signal and the Zwift path keep their type. A plain `camera` or `cruise` is value 1. Gear Set is read apart from the held set, because each new value acts without a release. Gear Set beats Shift Up or Down in the same message.

*Alternative:* a second signal argument. Rejected: it changes every listener and test for three ids.

### 3. Who gets a press

`TrainerService.riding` is true while a ride screen is in the tree with no dialog over it. When true, `control_pressed` and `look_changed` go out. When false, a menu press becomes an `InputEventAction` through `Input.parse_input_event`, pressed then released, so focus, dialogs and `EscCatcher` work unchanged: `ui_up`, `ui_down`, `ui_left`, `ui_right`, `ui_accept`, `ui_cancel`. Home changes to the main menu through the same call the Back buttons use, except in the two editors and the ride report, where it is `ui_cancel` so that unsaved work is asked about. `Notify` does this: it is the autoload that already knows about open dialogs.

Settings is the only dialog over a ride, so the ride screen clears `riding` when it opens and when the screen leaves the tree, and sets it again when Settings closes.

Without a focused control (touch screens), the first press focuses the first one instead of moving or pressing.

### 4. Skip on a single press

The hold guards Zwift riders because the button is fixed. Here the rider assigned Skip Interval on purpose, and BikeControl's back-to-back press and release makes a hold impossible to see.

### 5. Previous block

`WorkoutPlayer.previous()` sets `index` and `elapsed` to the previous block's start, calls `recorder.lap()`, emits `block_changed` and applies the target. `extend()` changes durations in place, so an extended block keeps its extra minutes. It returns early when `done` or `ends_on_failure`.

### 6. Looking

`free_ride_world` keeps `_look` and eases towards the target, then turns the camera about the world's up axis, which keeps the horizon level, after `look_at` in `_place`. Sideways views keep working since the turn is relative. `next_view` and a disconnection set the target to 0. `BleDevice.on_disconnected` emits `look_changed(0)`.

### 7. HUD and map

HUD Toggle sets the ride screen's `visible`. The node keeps processing while hidden, so recording, pedal-to-start and pausing go on; `_input` keeps running too. `state_changed` to paused, a dialog and `finish_ride` show it again. Any mouse move or tap also does, so nobody is stuck without the HUD.

Map Toggle flips `_route_map.visible` for this ride only.

### 8. Screenshot

`get_viewport().get_texture().get_image()` after `RenderingServer.frame_post_draw`, then a PNG. Web and Android use `ActivityExport.deliver_bytes`, which opens nothing there. Desktop writes straight to `OS.SYSTEM_DIR_PICTURES`, (`~/Pictures`, `~/Images` or home when Linux names none, as without `xdg-user-dir`), because a save dialog in the middle of a ride would take the keys. The name is `ActivityExport.file_name` with the prefix `roulibrr`, plus seconds.

### 9. Vibration

`BleDevice.vibrate(pattern)` writes to `f682` when it is the controller slot's device, has `_buttons` and `_vibrates` is true. A write that fails or goes unanswered needs care:

- `failed` carries no characteristic, so a failure within 6 s of a vibration (one more than the desktop's command limit) counts as its answer: `_vibrates` becomes false and the message is dropped.
- An unanswered write makes the backends drop the device. A drop within `BUTTON_TRIAL_SECONDS` of a vibration sets `no_vibration` in its `_reconnect` entry and in a set kept by the service until the app restarts, as `skip_buttons` does for trainers.
- Trainers never get one: a dropped trainer costs the rider ERG.

Triggers: `TrainerService.shift` when the clamped gear is unchanged, `block_changed` and `completed` of the workout player.

## Risks / Trade-offs

- [No connection to BikeControl has worked yet; the phone is paired with the computer] → Task 1.1 settles that first, before anything is built on it.
- [An accidental Skip loses a block] → Previous Interval goes back.
- [A failure unrelated to the vibration within 6 s is hidden and stops vibrations] → Only for a controller, until it reconnects; the Bluetooth log keeps the message.
- [The App Information is longer, and a controller may take only short writes] → It is optional and sent after the subscription, so the buttons still work.
- [A synthetic `ui_accept` could reach a ride] → Only sent while `riding` is false; a test covers it.
- [Same files as `controller-hud-badges`] → Archive that one first: both change the requirement "Controller buttons follow the ride keys". Its remaining task is a hardware check.
