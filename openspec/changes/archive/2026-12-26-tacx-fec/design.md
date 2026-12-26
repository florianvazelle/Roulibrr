# Design

## Context

`BleDevice` decodes notifications and sends FTMS commands. `TrainerService` only calls `set_erg`, `set_simulation`, `tick` and reads `controllable`, so a second trainer protocol fits inside `BleDevice`.

This change is the sixth of seven. It relies on:

- `sensor-merging`: `_store(key, value)` with a stamp per reading, and a rule that Cycling Power fills only the keys the trainer's own data has not supplied. Slots are chosen from the services read after connecting, so a Tacx that advertises only Cycling Power still becomes the trainer.
- `bluetooth-log`: `BleLog` cuts unknown characteristics after 10 bytes, and platform backends override `_write` instead of `write`.

Names below must be read against the code as it is by then.

### The protocol

| What | UUID | Properties |
|---|---|---|
| Service | `6e40fec1-b5a3-f393-e0a9-e50e24dcca9e` | |
| From the trainer | `6e40fec2-…` | notify |
| To the trainer | `6e40fec3-…` | write, write without response |

Each notification or write is one whole ANT message of 13 bytes: `A4`, length `09`, type (`4E` broadcast, `4F` acknowledged), channel `05`, an 8-byte page, checksum. The trainer sends about 4 a second and Tacx recommends sending at most 4 a second.

| Page | Direction | Bytes used (0 is the page number) |
|---|---|---|
| 16 `0x10` general | in | 4–5 speed, 0.001 m/s, `FFFF` invalid; 6 heart rate, `FF` or 0 invalid |
| 25 `0x19` trainer | in | 2 cadence, `FF` invalid; 5 and low half of 6 power in W, `FFF` invalid; bit 6 of 6 "weight wanted" |
| 49 `0x31` target power | out | 6–7 in 0.25 W |
| 50 `0x32` wind | out | 5 coefficient, 0.01 kg/m; 6 wind in km/h + 127; 7 drafting, 100 = none |
| 51 `0x33` track | out | 5–6 (grade % + 200) × 100; 7 rolling resistance, 0.00005 |
| 55 `0x37` user | out | 1–2 rider, 0.01 kg; 3 `FF`; high half of 4 and 5 bike, 0.05 kg; low half of 4 `F` (unused); 6 wheel, 0.01 m; 7 gear ratio, 0 = unused |

All values are little-endian.

### Sources

- Tacx, *FE-C over BLE, Simple how-to for engineers*, v1.0.0 (copy in `github.com/abellono/tacx-ios-bluetooth-example`): UUIDs, properties, framing, one message per packet, 4 Hz, the example frame used in the tests.
- Garmin, `developer.garmin.com/tacx-trainer/overview`: which models have FE-C over BLE and which have FTMS.
- GoldenCheetah (`BT40Device.cpp`, `ANTMessage.cpp`), pycycling (`tacx_trainer_control.py`) and QDomyos-Zwift (`tacxneo2.cpp`): page layouts and how each writes them.
- VeloPopuli (GPLv3, read as a reference, `profiles.rs`, `ant.rs`, `ble.rs`, `HANDOFF.md`). Its page 55 layout and test vectors agree with pycycling's.

The ANT+ FE-C specification itself needs a membership and was not read. The page layouts agree across the open implementations above.

### What went wrong for VeloPopuli

A Vortex Smart (T2180) connected, dropped out repeatedly and showed no power. Its authors have not found the cause. Their suspects: another app holding the connection, the FE-C path itself (never tried before), and write with response. This design can only lower the odds:

| Suspect | Here |
|---|---|
| Write with response stalls the link | Written without response (decision 4) |
| Too many writes | Paced at 4 a second, latest value only (decision 4) |
| Power missing from page 25 | Cycling Power fills in (decision 3) |
| Frames refused for their checksum | Checksum not enforced on the way in (decision 2) |
| Another app holds it | The existing "close other apps" tip; reconnection already retries |
| Still unknown | The Bluetooth log shows every frame (decision 7) |

## Goals / Non-Goals

**Goals:**

- `TrainerService`'s modes, ramps, gears and scaling don't know which protocol is used.
- FTMS trainers send and receive exactly what they do today.

**Non-Goals:**

- Page 71 (command status), page 54 (capabilities) and page 48 (basic resistance). Page 71 must be asked for after each command, which would double the traffic on a link suspected of being fragile, and nothing would act on the answer.
- Calibration pages 1 and 2, and "calibration needed" flags.
- Any class hierarchy for trainers.

## Decisions

### 1. Short ids `fec1`, `fec2`, `fec3`

The backends shorten a UUID to the low 16 bits of its first group, so `6e40fec1-…` becomes `fec1` by itself. The other way needs one branch per backend, as for Zwift: `fec1`–`fec3` give `6e40XXXX-b5a3-f393-e0a9-e50e24dcca9e`. `fec1` joins the known services (on the web these feed `optionalServices`) and the `trainer` and `any` scans.

*Alternative:* full UUIDs through the pipe. It changes every constant and backend for no gain here.

### 2. Framing

`BleProtocol.fec_message(page)` wraps an 8-byte page as type `4F`, channel 5, with an XOR of all previous bytes as checksum. `parse_fec(bytes)` needs at least 13 bytes, `A4` first and a length of at least 9, then returns the fields it knows from page 16 or 25, or nothing.

The incoming checksum is not enforced. Tacx's document contradicts itself: the ANT table says XOR including the sync byte, the text says a sum without it. Its example frame is XOR (`30`; the sum would be `AC`). Bluetooth already guarantees the bytes, so refusing a frame could only lose power data. The projects above write with either formula.

No reassembly: a message is 13 bytes and Tacx sends one per packet.

### 3. Reading

Only with the FE-C service and no FTMS. `fec2` is subscribed first, then Cycling Power when present, as `sensor-merging` does for FTMS trainers: keys that page 16 or 25 supplied are skipped by the Cycling Power decoder. QDomyos-Zwift reads a Tacx's power from Cycling Power alone, so it is a real fallback.

Invalid values are left out, so the reading goes absent after 3 s like any other. A heart rate of 0 is invalid.

Of the status flags, only "weight wanted" is used.

### 4. Commands

There is no control grant: `_control` starts as `granted`, nothing is written first, and the trainer has no message for "held by another app", so that state is never entered.

`BleDevice` keeps a dictionary from page number to page, holding only what is waiting. `tick`, already called every frame, sends the first one if 0.25 s have passed since the last write. A newer page replaces a waiting one of the same number, so shifts never queue up.

- `set_erg` puts page 49 and removes waiting pages 50 and 51.
- `set_simulation` puts page 51 and removes a waiting page 49. It puts page 50 before it when the wind changed or on the first call after connecting or after ERG. A page 51 already waiting keeps its place, so a steadily changing wind can't hold it back.

A write without response can be lost, and some commands are sent only once: an unchanged ERG target, and the flat road that lets go when a free ride's ERG is paused or left. So when nothing is waiting, `tick` sends the current mode's last page (49 or 51) again 2 s after the last write. Pages 50 and 55 are not repeated this way. A dropped trainer gets nothing. FTMS trainers, whose writes are acknowledged, are not repeated to.

Page 50 can't be skipped: without it the trainer assumes 0.51 kg/m, and `gear_grade` is only right when the trainer uses `BleProtocol.CW`. A new `BleDevice` is made on each connection, so everything is sent again after a drop.

`fec3` offers both kinds of write. The backends today prefer the one with response; for `fec3` they use the one without, as GoldenCheetah does. Commands don't wait for an acknowledgement then, and a stuck one can't block the queue. FTMS and Zwift writes don't change.

*Alternative:* send in `set_erg` and `set_simulation` directly. Connecting would then send three frames at once.

### 5. Weight

The trainer works out the climbing force itself, so it needs the mass. `TrainerService._process` gives the device the mass its own maths assumes: the Trainer mass setting when set, else rider plus bike. With that, `mass_ratio` and `gear_grade` stay right unchanged.

Page 55 is sent on the first tick, when that mass changes, and when page 25 asks, at most every 10 s. The trainer adds rider and bike, so the page always says a 10 kg bike and the rest as rider. Wheel diameter is 0.70 m, gear ratio unused.

### 6. Calibration hidden

FE-C has a spin-down (page 1, progress on page 2), but the steps differ per model, nobody here can try them, and a bad calibration would make power wrong without any sign. `BleDevice.can_calibrate` is true only with FTMS. The trainer details show the existing text "This trainer can't be calibrated from the app. Use its maker's app." in place of the button.

### 7. Bluetooth log

`BleLog` gets a rule for `fec2` and `fec3`: full frames, except these bytes and the checksum, which would give them away:

- page 16: heart rate (frame byte 10)
- page 55: rider and bike weight (frame bytes 5, 6, 8 and 9)
- page 81 `0x51`, product information: serial number (frame bytes 8 to 11)

### 8. Trainer list

Garmin's table lists FE-C over BLE and no FTMS for Vortex, Flow, Neo, Neo 2, Bushido, Genius and NEO 2T; both for Flux S and Flux 2. So:

- Vortex Smart and NEO 2T Smart get the new note.
- Neo Smart, Neo 2 Smart, Flow Smart, Bushido Smart and Genius Smart are added with it.
- Flux S and Flux 2 don't change. Satori Smart stays `power_only`: it is not in Garmin's table, and QDomyos-Zwift treats it as a sensor, not a trainer.

Status `should_work`, and the note says it is unconfirmed: "Uses Tacx's own Bluetooth protocol: ERG and simulation should work, but nobody has confirmed it yet. Calibrate it in the Tacx app."

## Assumptions

- Old firmware may lack the service; updating in the Tacx app adds it. Without it the trainer is a power meter, as today.
- `trainer-connection-fixes` drops the link when a write stalls for 5 s, one more reason to write without response here.
- What a trainer puts in its advertisement is not documented. Cycling Power or `fec1` is enough to list it; otherwise "Show all devices" does.

## Risks / Trade-offs

- [No Tacx trainer to test on, and the only known attempt failed] → nothing is marked Tested, and task 5.2 needs hardware.
- [Rejected commands go unnoticed, for example simulation on a trainer that lacks it] → the rider feels no change and the log shows what was sent.
- [A write without response can be lost inside the system's stack] → the current target or grade is sent again within about 2 s (decision 4). A lost wind page stays lost until the wind changes or ERG ends, and a lost weight until it changes or the trainer asks.
- [Weak brakes: a Vortex is specified to about 7 %, from memory, not checked] → steeper grades feel the same. Grade difficulty and max grade already cover it.
- [On motor-driven models a negative grade turns the flywheel] → that is the maker's downhill drive, and descents are already halved.
- [`FEC1` is also an assigned 16-bit id of another company] → with "Show all devices" such a device would look like a trainer, and connecting would fail with a message.
- [`sensor-merging` and `open-bike-control` restate "Slot chosen from services" and "Supported device profiles"] → this change adds its own requirements instead of restating them.

## Migration Plan

None. A Tacx remembered as a power meter connects as a trainer at the next start, by `sensor-merging`'s slot rule. Rolling back makes it a power meter again.
