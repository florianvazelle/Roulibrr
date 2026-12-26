# Design

## Context

`BleBackend` is the one interface every platform implements. Incoming events are its signals (`device_found`, `connected`, `notified`, `disconnected`, `failed`, `availability_changed`). Outgoing calls (`scan`, `connect_device`, `subscribe`, `write`, `disconnect_device`) are overridden by each platform, and are called from `TrainerService`, `BleDevice` and `ZwiftController`. `ActivityExport.deliver_bytes` already delivers a file on each platform.

A trainer, a strap and the app's commands make about 8 messages a second.

## Goals / Non-Goals

**Goals:**

- One hook that a new platform or device type can't bypass.
- Masking happens on the way in, so nothing personal is held at all.

**Non-Goals:**

- Decoding the bytes: developers have the protocol documents.
- Reading more from devices (firmware version, serial number) for the log's sake.
- A settings switch, a log viewer, an Android share sheet, a summary.

## Decisions

### 1. The hook is in `BleBackend`

The base class owns `ble_log := BleLog.new()`. Its public outgoing methods become final in practice: each logs, then calls an underscore version (`_scan`, `_stop_scan`, `_connect_device`, `_subscribe`, `_write`, `_disconnect_device`) that the platforms override instead. Callers don't change. `_init` connects the base signals to the log, so the log hears each event before `TrainerService` does and a received message always comes before the command it triggers.

Reconnection attempts go through `connect_device`, so they are logged even though the rider isn't told about them. The simulated trainer never touches a backend.

A `>` line means the app asked for a write. If the platform then fails, a `failed` line follows.

*Alternatives:* a line in each override of each platform (easy to forget in the next one); a wrapper backend around the real one (breaks `Trainer.backend is NativeBleBackend` in the Devices screen); hooks in `TrainerService` (misses writes made by `BleDevice` and `ZwiftController`).

### 2. Text in memory, bounded by bytes

`BleLog` formats each entry once and appends it as UTF-8 to a `PackedByteArray`. The first 256 KB go to `_head`. After that, entries go to `_new`; when it reaches 1 MB it becomes `_old`, and the previous `_old` is dropped. The file is header + head + a "left out" line if anything was dropped + old + new. The most it can hold is about 2.3 MB. The recent part covers at least 1 MB, about 45 minutes at 8 messages a second, and usually more.

Formatting one short line a few times a second costs microseconds, and swapping chunks copies nothing.

*Alternatives:* an array of entries formatted on export (several times the memory for the same content, and personal data stays in it until export); a file on disk (survives a crash, but leaves a record on the device that needs clean-up, a retention rule and a write path on each platform). In memory, closing the app erases it. The explanation says the log covers the time since the app was opened.

### 3. Entry format

```
12.345 found d1 "KICKR CORE …" -61 dBm 1826,1818
14.101 > d1 2ad9 05c800
14.163 < d1 2ad9 800501
```

Times are seconds since the app started. The only date is in the file name, from the local clock like exports. `ActivityExport.file_name` gets an optional prefix (default `ride`).

The header has `application/config/version`, `OS.get_name()`, `OS.get_version()`, `OS.get_model_name()` on Android, and `navigator.userAgent` on the web (the Web Bluetooth behaviour depends on the browser version). File content is in English, for developers. Error texts are logged as the backend emits them, before translation.

### 4. What is masked, and why

- **Heart rate: masked.** It is health data, and no trainer problem needs it. For the strap (`2a37`) the flags byte stays (it says whether the sensor has skin contact) and the rest becomes `xx`. In Indoor Bike Data (`2ad2`) only the heart rate byte is masked, found from the flags. The field table in `BleProtocol.parse_indoor_bike_data` moves to a constant, read by `indoor_bike_offsets()` which both use, so the parser and the mask can't disagree. Length and timing stay, which is enough to diagnose a strap.
- **Addresses: replaced by labels.** On Android and Linux the id is or contains the MAC address, which identifies the owner's device for life. Labels are given in order of first sight. Error texts have known ids replaced (only ids longer than 8 characters, since the web's are plain counters like `1` and would damage the text), then anything shaped like a MAC address or a UUID, in either case and with any separator or none, becomes its device's label when known, else `…`. The words masked in device names are masked in error texts too.
- **Device names: known words only.** A name may hold the owner's name or a serial number, and a search also sees neighbours' devices, but the model is the first thing a developer needs. Names are split into words, and only words found in `data/trainers.json` brands and models, or in a short constant of strap, controller and generic words (Polar, TICKR, HRM, Click, Play…), are kept; each other run becomes `…`. A name glued to a model ("MarieKICKR") is one unknown word. A single character, which could be an initial, is kept only right after the word it follows in the list ("Flux 2"). An allowlist fails safe: an unknown model shows as `…` and is still described by its services. *Alternative:* removing digits and possessives, which lets "Marie" through.
- **Other characteristics: first 10 bytes and the length.** FTMS `2ad2`, `2ad9`, `2ada` and Cycling Power `2a63` are logged in full, and so is `2a5b` (speed and cadence), which `sensor-merging` added. Vendor messages, such as Zwift's, can carry serial numbers or keys the app doesn't parse, and 10 bytes cover the button bits. A change that adds a protocol adds its own rule in the same function.

Power, cadence, speed and the grades sent stay: they are what a trainer report is about. The grades follow the hills of a route, but without its name, position or distance. The explanation mentions them.

The profile, routes and recorder are never read by `BleLog`; it only sees what goes through the backend.

### 5. The button

It goes at the bottom of the My devices tab, shown when `Trainer.backend != null and ActivityExport.is_supported()`. An unavailable adapter doesn't hide it, as that is worth reporting too. It shares a wrapping row with "Use the simulated trainer", so it stays in view at 1280×720. It opens `UI.modal` with this text in a scroll (small windows can't show it all; the up and down arrows scroll it), then Cancel and Save:

> This file helps us find out why a device misbehaves. It holds what the app and your Bluetooth devices said to each other since you opened the app: connections, power, cadence, speed, commands and errors, plus the app version and your system.
>
> Heart rate, device addresses, personal device names, your profile and your routes are left out. The app sends nothing: you choose who gets the file.

Save first logs whether Bluetooth is available and why not, since Android only signals changes, then calls `deliver_bytes(..., "text/plain", "*.txt ; Text file", ...)`. Its callback carries both failures and Android's "Saved to Downloads", so it is shown with the neutral `info` kind for 8 seconds.

## Assumptions

- The brief says "send to the developers", but the repo and website give riders no address. The text therefore doesn't name one.
- The changes applied before this one may add calls or overrides to `BleBackend`. Task 1.2 searches for them rather than relying on the list above.

## Risks / Trade-offs

- [The app crashes or is closed before saving] → that log is lost, and the rider has to reproduce the problem.
- [Android may stop the app in the background] → same.
- [On a long ride, a set-up in the middle of it can fall in the dropped part] → the first set-up and at least the latest 45 minutes are kept.
- [A device name made only of known words, such as a rider called "Victory"] → accepted.
- [An error text has a personal name the log hasn't seen in a search since the app opened] → accepted: the app's own error texts hold no names.
- [Masked name words hide an unlisted model] → the rider can say it in the message, and new models enter with `data/trainers.json`.
- [FE-C, added later, carries heart rate in page 0x10 and a serial number in page 0x51] → the 10-byte rule cuts heart rate (byte 10 of the frame) but also part of the power page, so `tacx-fec` needs its own rule: frames in full, with those two masked.
- [OpenBikeControl, added later] → covered by the 10-byte rule until it adds its own.
