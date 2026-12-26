# Design

## Context

`TrainerService` drives one `BleBackend` per platform. A failed connection reaches it as `failed(id, text)` and a lost link as `disconnected(id)`; `_retry_dropped` then asks again after 2, 4, 8, 16 and 30 s. The delays count from the request, not from its failure.

What each backend does today when a device stops answering:

| Backend | Connecting | Subscribe or write |
|---|---|---|
| Rust (`native/ble`) | Awaited in the single worker loop. BlueZ calls end after 30 s (`bluez-async`); nothing in our code bounds the other systems | Same loop, so every device waits |
| Android | Per device. A connection that fails before it is up is reported as `disconnected`, which the service ignores, so the row stays on "Connecting". A repeated request overwrites the first `BluetoothGatt` | One queue per device, so others are unaffected |
| Web | `gatt.connect()` awaited without a limit. A repeated request starts a second one | One queue for all devices, so every device waits |

Constraints: `BleDevice` has no clock of its own. The service stamps `last_data_at` before each notification and calls `tick(now)` every frame for the trainer.

VeloPopuli (GPLv3, like this project) solves the last two points in `src-tauri/src/devices/ble.rs`. Its limits and its scan pause are the starting point here.

## Goals / Non-Goals

**Goals:**

- Every request to a backend ends in an event `TrainerService` already handles.
- A device that is off or stuck costs the other devices as little as possible.

**Non-Goals:**

- A Bluetooth log, and any change to device slots: they have their own changes.
- Changing the reconnection delays.
- A second try inside one connection attempt, as VeloPopuli does. Calm reconnection already retries.
- The crank clock's 64 s wrap: the first cadence after a stop of about that length can be wrong for one reading, as today.
- Letting the rider cancel a connection attempt that is already running.

## Decisions

### 1. Stopped cadence

`BleDevice` keeps `_crank_at`, the `last_data_at` of the last notification whose `crank_time` changed (or the first one with crank data). When a notification has crank data but no new event and `last_data_at - _crank_at >= 2.5`, `values.cadence` becomes 0. A meter without crank data never gets a cadence.

`crank_cadence` keeps returning null for "no new event". It is a pure function of two packets and can't know how long it has been.

No timer is needed: a meter that stops sending altogether is caught by the 3-second quiet check. 2.5 s means a steady cadence under 24 rpm can read 0 between turns.

### 2. Calibration limits

`BleDevice.tick` ends a calibration that has waited too long, with the same "-1 until the next tick" stamp as `_held_at`:

- **10 s** from pressing Calibrate until the first reply. FTMS control point replies normally take well under a second.
- **120 s** from each later sign of life: a spin-down reply or any spin-down status. Each one restarts the wait, so speeding up and coasting down get two minutes each on trainers that report "stop pedalling". A trainer that never reports it has two minutes for both.

On timeout it calls `_end_calibration`, whose signal already makes the service resend the mode, and emits `failed`. The toast matters because resistance comes back and the rider may have left the devices screen. Both limits share one text: "Calibration stopped: the trainer didn't answer. Try again."

Resending the mode also replaces a spin-down still waiting in `_pending` when control was never granted, so it can't start later by surprise. `on_disconnected` clears `calibrating`, so a dropped trainer doesn't also report a calibration timeout.

*Alternative:* one overall limit. Rejected: long enough for a slow spin-down, it leaves a rider without resistance for minutes when the trainer never replied.

### 3. Heart rate of 0

Both parsers return null for 0. In `parse_indoor_bike_data` the key stays, with a null value, so merging it clears an older reading instead of keeping it. Straps are included because it is the same fault: a strap that loses skin contact can send 0.

### 4. Rust: connecting leaves the worker loop

A limit alone is not enough. A remembered strap left in a drawer would still hold every ERG command for the length of each attempt. So `Command::Connect` looks the device up in the loop, then spawns a Tokio task that connects, discovers and reports `connected` or `failed`. The task tells the loop it is done over an internal channel, a third branch of the `select!`. It does so before sending the event, and the `select!` polls that branch first, so a new request prompted by a `failed` is never taken for a repeat.

The loop keeps a `connecting: HashSet<String>`. A request for an id already in it is dropped, because the running attempt will answer. This is what keeps the service's retry schedule from piling up attempts, and why `trainer_service.gd` needs no change.

`handle` would grow past nine arguments, so the loop's state (`peripherals`, `reported`, `wanted`, `scan_all`, `connecting`) moves into one struct.

### 5. Rust: limits

One helper wraps `tokio::time::timeout`.

| Step | Limit | When it runs out |
|---|---|---|
| Connect | 20 s | disconnect, then `failed` |
| Discover services | 10 s | disconnect, then `failed` |
| Subscribe, write | 5 s | `disconnected`, forget the device, disconnect |
| Disconnect | 5 s | carry on |

So an attempt lasts at most 35 s, its disconnect included. An error from connect or discover also disconnects before `failed`, so no half-open link is left behind.

Subscribe and write stay in the loop, which keeps their order. After a stall the device leaves `peripherals`, so its queued commands fail at once instead of waiting 5 s each. `disconnected` is sent first: the service then has the device in `_reconnect`, where those failures are quiet, and the rider sees a single "disconnected" message. The disconnect is awaited in the loop, so a reconnection can't overtake it. The worst case is one 10-second hold per stuck device.

*Alternative:* log a stalled write and carry on, as VeloPopuli does. Rejected: ATT allows one request at a time, so the next writes would stall too.

### 6. Linux: quiet radio

This lives in the Rust worker, the only place that knows when a connection really starts and ends. `const QUIET_TO_CONNECT: bool = cfg!(target_os = "linux")`, as in VeloPopuli.

- Before spawning a connection, stop the scan. `wanted` stays set: it means a search still wants the radio.
- When a connection ends and `connecting` is empty, start the scan again if `wanted` is not empty. `reported` is kept, so nothing is listed twice.
- `Command::Scan` while a connection runs only records what is wanted and lists devices already connected. The scan starts when the connection ends.

The device screen's `scanning` flag and its 30-second limit stay as they are, since the search is still on from the rider's point of view.

Pausing alone would let a cached but sleeping device take up to 20 s of a 30 s search. So while a search is on, a connection only goes ahead if the device is already connected or seen: while the scan runs, it has an `rssi`, which BlueZ gives only to devices seen in the current discovery; while the scan is paused, when BlueZ has cleared it, the search has listed the device. Without the second rule, a strap retried during the trainer's connection would extend the pause by 20 s. Otherwise it fails at once with the existing "no longer in range" text and the calm retries carry on. A device tapped in the list is unaffected: `connect_found` stops the scan first.

This is a pure function, `may_connect(searching, connected, seen)`, so it can be tested without a radio.

### 7. Android

An `opening` set holds the ids being connected.

- `connectDevice` returns early when the id is already in it.
- A disconnection while opening emits `failed` instead of `disconnected`.
- A failed service discovery closes the link and emits `failed`.
- A `Handler` on the main looper gives up after 30 s if the same `BluetoothGatt` is still opening: disconnect, close, emit `failed`.

Writes need nothing: queues are per device, and Android's own stack drops a link whose request goes unanswered for 30 s. There is no scan pause, which is a BlueZ problem.

### 8. Web

A `limit(ms, promise)` helper races a promise against a timer. `open` uses 20 s to connect and 10 s for its services; on failure it disconnects and emits `failed`. A `d.opening` flag drops repeated requests. `subscribe` and `write` use 5 s, and on a stall call `gatt.disconnect()`, whose `gattserverdisconnected` event is already reported as `disconnected`.

`open` also clears `d.chars`. Characteristics from a previous connection are no longer valid, so without this the reconnection that a stall now leads to would fail to subscribe.

## Risks / Trade-offs

- [A remembered device BlueZ has cached is no longer tried blindly at app start, because the start-up search has not seen it yet] → it connects at the retry 4 s later. A device the system already holds connected still connects at once.
- [A trainer that hides its services may get no `rssi` under a filtered search] → it is retried once the search ends, 30 s at most. "Show all devices" removes the filter.
- [A 5 s write limit drops a link that would have recovered] → it is back in a few seconds through calm reconnection. The limit is VeloPopuli's.
- [A rider who starts pedalling more than 2 minutes after pressing Calibrate loses the attempt] → the message says to try again.
- [An attempt still running when the rider picks the simulated trainer can connect afterwards and take the slot] → this happens today and is not fixed here. The new limit shortens the window.
- [None of the radio behaviour can be proven without hardware] → separate tasks, marked as such.

## Assumptions

- The 10 s and 120 s calibration limits are estimates: no measured spin-down times were available.
- Android's 30 s request limit and the web's `gattserverdisconnected` after `disconnect()` come from platform behaviour, not from a test here.
- BlueZ clearing `rssi` when a scan stops is its known behaviour, not tested here.
