//! Raw Bluetooth LE access for the desktop builds, exposed to Godot as `NativeBle`.
//!
//! A background thread runs btleplug on a Tokio runtime. GDScript sends commands through the
//! `NativeBle` methods and drains events with `poll()`; nothing calls into Godot from the worker.
//! Events use the same vocabulary as the web shim: found, connected, notified, disconnected,
//! failed, plus available/unavailable once the adapter has been checked.

use std::collections::{HashMap, HashSet};
use std::sync::mpsc as std_mpsc;
use std::sync::{Arc, Mutex};
use std::time::Duration;

use btleplug::api::bleuuid::uuid_from_u16;
use btleplug::api::{Central, CentralEvent, CharPropFlags, Characteristic, Manager as _, Peripheral as _, ScanFilter, WriteType};
use btleplug::platform::{Adapter, Manager, Peripheral};
use futures::StreamExt;
use godot::prelude::*;
use tokio::sync::mpsc;
use tokio::task::JoinHandle;
use uuid::Uuid;

struct RoulibrrBle;

#[gdextension]
unsafe impl ExtensionLibrary for RoulibrrBle {}

const FTMS: u16 = 0x1826;
const CYCLING_POWER: u16 = 0x1818;
const HEART_RATE: u16 = 0x180d;
const SPEED_CADENCE: u16 = 0x1816;
const ZWIFT_RIDE: u16 = 0xfc82;
/// Zwift controllers' vendor base: 0000000N-19CA-4651-86E5-FA29DCDD09D1, N = 1 (service) to 4.
/// Zwift, Inc.; the first byte of its manufacturer data is the device type.
const ZWIFT_MANUFACTURER: u16 = 0x094A;
const ZWIFT_BASE: u128 = 0x00000000_19ca_4651_86e5_fa29dcdd09d1;
/// Tacx's FE-C service (fec1) and its characteristics: 6E40XXXX-B5A3-F393-E0A9-E50E24DCCA9E.
const TACX_FEC: u16 = 0xfec1;
const TACX_FEC_CONTROL: u16 = 0xfec3;
const TACX_BASE: u128 = 0x6e400000_b5a3_f393_e0a9_e50e24dcca9e;
/// OpenBikeControl's service (f680) and its characteristics: D273XXXX-D548-419D-B9D1-FA0472345229.
const OPEN_BIKE_CONTROL: u16 = 0xf680;
const OPEN_BIKE_CONTROL_LAST: u16 = 0xf683;
const OPEN_BIKE_CONTROL_BASE: u128 = 0xd2730000_d548_419d_b9d1_fa0472345229;
/// Short ids of the services the app uses, as reported to GDScript.
const KNOWN: [&str; 8] = ["1826", "fec1", "1818", "180d", "1816", "f680", "fc82", "0001"];

enum Command {
    /// Services to filter on, and whether to list every named device instead ("Show all devices").
    Scan(Vec<Uuid>, bool),
    StopScan,
    Connect(String),
    Subscribe(String, Uuid),
    Write(String, Uuid, Vec<u8>),
    Disconnect(String),
}

struct Event {
    kind: &'static str,
    id: String,
    text: String,
    bytes: Vec<u8>,
}

impl Event {
    fn new(kind: &'static str, id: &str, text: impl Into<String>) -> Self {
        Event { kind, id: id.to_string(), text: text.into(), bytes: Vec::new() }
    }
}

#[derive(GodotClass)]
#[class(base = RefCounted)]
struct NativeBle {
    commands: mpsc::UnboundedSender<Command>,
    events: Mutex<std_mpsc::Receiver<Event>>,
    available: Arc<Mutex<bool>>,
}

#[godot_api]
impl IRefCounted for NativeBle {
    fn init(_base: Base<RefCounted>) -> Self {
        let (command_tx, command_rx) = mpsc::unbounded_channel();
        let (event_tx, event_rx) = std_mpsc::channel();
        let available = Arc::new(Mutex::new(false));
        let worker_available = available.clone();
        std::thread::spawn(move || {
            let runtime = tokio::runtime::Builder::new_multi_thread().enable_all().build();
            match runtime {
                Ok(rt) => rt.block_on(worker(command_rx, event_tx, worker_available)),
                Err(e) => {
                    let _ = event_tx.send(Event::new("unavailable", "", format!("Bluetooth thread failed: {e}")));
                }
            }
        });
        NativeBle { commands: command_tx, events: Mutex::new(event_rx), available }
    }
}

#[godot_api]
impl NativeBle {
    #[func]
    fn is_available(&self) -> bool {
        *self.available.lock().unwrap()
    }

    /// kind is "trainer" (FTMS, Tacx FE-C or Cycling Power), "power", "hr", "cadence",
    /// "controller" (OpenBikeControl, Zwift Click, Ride, Play) or "any" (all of them).
    /// all lists every named device, for trainers that don't advertise their services.
    #[func]
    fn scan(&self, kind: GString, all: bool) {
        let services = match kind.to_string().as_str() {
            "power" => vec![uuid_from_u16(CYCLING_POWER)],
            "hr" => vec![uuid_from_u16(HEART_RATE)],
            "cadence" => vec![uuid_from_u16(SPEED_CADENCE)],
            "controller" => vec![vendor_or_sig(OPEN_BIKE_CONTROL), uuid_from_u16(ZWIFT_RIDE), zwift_uuid(1)],
            "any" => vec![uuid_from_u16(FTMS), vendor_or_sig(TACX_FEC), uuid_from_u16(CYCLING_POWER), uuid_from_u16(HEART_RATE), uuid_from_u16(SPEED_CADENCE), vendor_or_sig(OPEN_BIKE_CONTROL), uuid_from_u16(ZWIFT_RIDE), zwift_uuid(1)],
            _ => vec![uuid_from_u16(FTMS), vendor_or_sig(TACX_FEC), uuid_from_u16(CYCLING_POWER)],
        };
        self.send(Command::Scan(services, all));
    }

    #[func]
    fn stop_scan(&self) {
        self.send(Command::StopScan);
    }

    #[func]
    fn connect_device(&self, id: GString) {
        self.send(Command::Connect(id.to_string()));
    }

    /// Characteristics are looked up by their 16-bit id, like "2ad2" ("0002"-"0004" are the Zwift ones, "fec2" and "fec3" Tacx's, "f681" and "f683" OpenBikeControl's).
    #[func]
    fn subscribe(&self, id: GString, characteristic: GString) {
        if let Some(uuid) = short_uuid(&characteristic.to_string()) {
            self.send(Command::Subscribe(id.to_string(), uuid));
        }
    }

    #[func]
    fn write(&self, id: GString, characteristic: GString, bytes: PackedByteArray) {
        if let Some(uuid) = short_uuid(&characteristic.to_string()) {
            self.send(Command::Write(id.to_string(), uuid, bytes.to_vec()));
        }
    }

    #[func]
    fn disconnect_device(&self, id: GString) {
        self.send(Command::Disconnect(id.to_string()));
    }

    /// Events since the last call, each as [kind, id, text, bytes].
    #[func]
    fn poll(&self) -> VarArray {
        let mut out = VarArray::new();
        for event in self.events.lock().unwrap().try_iter() {
            let bytes = PackedByteArray::from(event.bytes.as_slice());
            out.push(&varray![event.kind, event.id, event.text, &bytes].to_variant());
        }
        out
    }
}

impl NativeBle {
    fn send(&self, command: Command) {
        let _ = self.commands.send(command);
    }
}

fn short_uuid(hex: &str) -> Option<Uuid> {
    u16::from_str_radix(hex, 16).ok().map(vendor_or_sig)
}

/// No SIG service or characteristic the app uses has these ids, so they name Zwift's, Tacx's and OpenBikeControl's own.
fn vendor_or_sig(id: u16) -> Uuid {
    match id {
        1..=4 => zwift_uuid(id),
        TACX_FEC..=TACX_FEC_CONTROL => Uuid::from_u128(TACX_BASE | (id as u128) << 96),
        OPEN_BIKE_CONTROL..=OPEN_BIKE_CONTROL_LAST => Uuid::from_u128(OPEN_BIKE_CONTROL_BASE | (id as u128) << 96),
        _ => uuid_from_u16(id),
    }
}

fn zwift_uuid(id: u16) -> Uuid {
    Uuid::from_u128(ZWIFT_BASE | (id as u128) << 96)
}

/// The short id of a UUID, as lowercase hex.
fn short_hex(uuid: &Uuid) -> String {
    format!("{:04x}", (uuid.as_u128() >> 96) as u16)
}

/// How long each Bluetooth step may take before the device counts as stuck.
const CONNECT_LIMIT: Duration = Duration::from_secs(20);
const DISCOVER_LIMIT: Duration = Duration::from_secs(10);
const COMMAND_LIMIT: Duration = Duration::from_secs(5);
/// BlueZ may abort a connection made while it scans, so the scan pauses for it.
const QUIET_TO_CONNECT: bool = cfg!(target_os = "linux");

async fn worker(mut commands: mpsc::UnboundedReceiver<Command>, events: std_mpsc::Sender<Event>, available: Arc<Mutex<bool>>) {
    let adapter = match first_adapter().await {
        Ok(adapter) => adapter,
        Err(reason) => {
            let _ = events.send(Event::new("unavailable", "", reason));
            while commands.recv().await.is_some() {}  // keep the channel alive; nothing can be done
            return;
        }
    };
    let mut central_events = match adapter.events().await {
        Ok(stream) => stream,
        Err(e) => {
            let _ = events.send(Event::new("unavailable", "", format!("Bluetooth events unavailable: {e}")));
            return;
        }
    };
    *available.lock().unwrap() = true;
    let _ = events.send(Event::new("available", "", ""));
    let (done, mut finished) = mpsc::unbounded_channel();
    let mut worker = Worker {
        adapter,
        events,
        done,
        peripherals: HashMap::new(),
        reported: HashSet::new(),
        wanted: Vec::new(),
        scan_all: false,
        scanning: false,
        connecting: HashSet::new(),
        listeners: HashMap::new(),
    };
    loop {
        tokio::select! {
            // In order: a request that answers a "failed" event must find that attempt already finished.
            biased;
            Some(id) = finished.recv() => worker.connection_ended(&id).await,
            command = commands.recv() => {
                let Some(command) = command else { return };
                worker.handle(command).await;
            }
            Some(event) = central_events.next() => match event {
                CentralEvent::DeviceDiscovered(id) | CentralEvent::DeviceUpdated(id) => {
                    if worker.wanted.is_empty() || worker.reported.contains(&id.to_string()) {
                        continue;
                    }
                    let Ok(peripheral) = worker.adapter.peripheral(&id).await else { continue };
                    worker.report(peripheral).await;
                }
                CentralEvent::DeviceDisconnected(id) => {
                    let key = id.to_string();
                    if worker.peripherals.contains_key(&key) {
                        worker.send("disconnected", &key, "");
                    }
                }
                _ => {}
            }
        }
    }
}

async fn first_adapter() -> Result<Adapter, String> {
    let manager = Manager::new().await.map_err(|e| format!("Bluetooth is not available: {e}"))?;
    let adapters = manager.adapters().await.map_err(|e| format!("Bluetooth is not available: {e}"))?;
    adapters.into_iter().next().ok_or_else(|| "No Bluetooth adapter found.".to_string())
}

/// The worker loop's state.
struct Worker {
    adapter: Adapter,
    events: std_mpsc::Sender<Event>,
    /// Tells the loop that the connection attempt to this device ended.
    done: mpsc::UnboundedSender<String>,
    peripherals: HashMap<String, Peripheral>,
    /// Devices already listed in this search.
    reported: HashSet<String>,
    /// Services the search looks for; empty when there is none, still set while the scan is paused.
    wanted: Vec<Uuid>,
    scan_all: bool,
    /// The radio is scanning now.
    scanning: bool,
    /// Devices with a connection attempt running.
    connecting: HashSet<String>,
    /// Each device's connection task, which then passes on its notifications.
    listeners: HashMap<String, JoinHandle<()>>,
}

impl Worker {
    fn send(&self, kind: &'static str, id: &str, text: impl Into<String>) {
        let _ = self.events.send(Event::new(kind, id, text));
    }

    fn fail(&self, id: &str, message: String) {
        self.send("failed", id, message);
    }

    /// Sends "found" for a peripheral that matches the scan, once per scan.
    async fn report(&mut self, peripheral: Peripheral) {
        let key = peripheral.id().to_string();
        let Ok(Some(props)) = peripheral.properties().await else { return };
        let listed = if self.scan_all { props.local_name.is_some() } else { props.services.iter().any(|s| self.wanted.contains(s)) };
        if listed && self.reported.insert(key.clone()) {
            let mut name = props.local_name.unwrap_or_else(|| "Bluetooth device".to_string());
            // A Click v2 is two pods with one name; Zwift locks the left one, so the rider must see which is which.
            match props.manufacturer_data.get(&ZWIFT_MANUFACTURER).and_then(|d| d.first()) {
                Some(0x0A) => name.push_str(" (right)"),
                Some(0x0B) => name.push_str(" (left)"),
                _ => {}
            }
            let services: Vec<String> = props.services.iter().map(short_hex).filter(|s| KNOWN.contains(&s.as_str())).collect();
            // Keep a connected device's object: a fresh one has no discovered characteristics, so writes would fail.
            self.peripherals.entry(key.clone()).or_insert(peripheral);
            // "<rssi>|<services>|<name>": the name last so it may contain "|"; rssi 0 is unknown.
            self.send("found", &key, format!("{}|{}|{}", props.rssi.unwrap_or(0), services.join(","), name));
        }
    }

    async fn start_scan(&mut self) {
        let filter = if self.scan_all { ScanFilter::default() } else { ScanFilter { services: self.wanted.clone() } };
        match self.adapter.start_scan(filter).await {
            Ok(()) => self.scanning = true,
            Err(e) => self.fail("", format!("Could not scan: {e}")),
        }
    }

    async fn stop_scan(&mut self) {
        let _ = self.adapter.stop_scan().await;
        self.scanning = false;
    }

    async fn handle(&mut self, command: Command) {
        match command {
            Command::Scan(services, all) => {
                self.reported.clear();
                self.wanted = services;
                self.scan_all = all;
                // A scan already running keeps its old service filter and BlueZ refuses a second one ("in progress").
                self.stop_scan().await;
                if !QUIET_TO_CONNECT || self.connecting.is_empty() {
                    self.start_scan().await;
                    if !self.scanning {
                        return;
                    }
                }
                // A device the system holds connected (often a paired one) no longer advertises, so list it now.
                for peripheral in self.adapter.peripherals().await.unwrap_or_default() {
                    if peripheral.is_connected().await.unwrap_or(false) {
                        self.report(peripheral).await;
                    }
                }
            }
            Command::StopScan => {
                self.wanted.clear();
                self.scan_all = false;
                self.stop_scan().await;
            }
            Command::Connect(id) => self.start_connecting(id).await,
            Command::Subscribe(id, uuid) => match self.find(&id, uuid) {
                Some((peripheral, characteristic)) => {
                    let result = limit(COMMAND_LIMIT, peripheral.subscribe(&characteristic)).await;
                    self.check(&id, &peripheral, "Could not subscribe", result).await;
                }
                None => self.fail(&id, format!("Characteristic {} not found.", short_hex(&uuid))),
            },
            Command::Write(id, uuid, bytes) => match self.find(&id, uuid) {
                Some((peripheral, characteristic)) => {
                    // The Zwift command characteristic may only take writes without response.
                    // Tacx takes both kinds; an unanswered write there must not hold up the next one.
                    let acknowledged = characteristic.properties.contains(CharPropFlags::WRITE) && uuid != vendor_or_sig(TACX_FEC_CONTROL);
                    let kind = if acknowledged { WriteType::WithResponse } else { WriteType::WithoutResponse };
                    let result = limit(COMMAND_LIMIT, peripheral.write(&characteristic, &bytes, kind)).await;
                    self.check(&id, &peripheral, "Could not write", result).await;
                }
                None => self.fail(&id, format!("Characteristic {} not found.", short_hex(&uuid))),
            },
            Command::Disconnect(id) => {
                if let Some(peripheral) = self.peripherals.get(&id) {
                    let _ = limit(COMMAND_LIMIT, peripheral.disconnect()).await;
                }
            }
        }
    }

    /// Reports a failed command. A device that left it unanswered is dropped instead: its next commands would stall too.
    async fn check(&mut self, id: &str, peripheral: &Peripheral, what: &str, result: btleplug::Result<()>) {
        match result {
            Ok(()) => {}
            Err(btleplug::Error::TimedOut(_)) => {
                // First, so the app expects the failures of the commands still queued.
                self.send("disconnected", id, "");
                self.peripherals.remove(id);
                let _ = limit(COMMAND_LIMIT, peripheral.disconnect()).await;
            }
            Err(e) => self.fail(id, format!("{what}: {e}")),
        }
    }

    /// Connects in a task of its own, so the other devices' commands don't wait for it.
    async fn start_connecting(&mut self, id: String) {
        if self.connecting.contains(&id) {
            return;  // the running attempt will answer
        }
        // Not seen in this session: a remembered device the system already knows (paired, connected or cached).
        if !self.peripherals.contains_key(&id) {
            let known = self.adapter.peripherals().await.unwrap_or_default();
            if let Some(peripheral) = known.into_iter().find(|p| p.id().to_string() == id) {
                self.peripherals.insert(id.clone(), peripheral);
            }
        }
        let out_of_range = "That device is no longer in range.".to_string();
        let Some(peripheral) = self.peripherals.get(&id).cloned() else {
            return self.fail(&id, out_of_range);
        };
        if QUIET_TO_CONNECT && !self.wanted.is_empty() {
            let connected = peripheral.is_connected().await.unwrap_or(false);
            // BlueZ only gives an rssi to devices seen while it scans; during a pause, go by the search's list.
            let seen = if self.scanning {
                matches!(peripheral.properties().await, Ok(Some(props)) if props.rssi.is_some())
            } else {
                self.reported.contains(&id)
            };
            if !may_connect(true, connected, seen) {
                return self.fail(&id, out_of_range);
            }
        }
        if QUIET_TO_CONNECT && self.scanning {
            self.stop_scan().await;
        }
        self.connecting.insert(id.clone());
        let events = self.events.clone();
        let done = self.done.clone();
        // BlueZ's notification stream outlives a drop: the old task would report everything twice.
        if let Some(old) = self.listeners.remove(&id) {
            old.abort();
        }
        let key = id.clone();
        let listener = tokio::spawn(async move {
            let result = connect(&peripheral).await;
            if result.is_err() {
                let _ = limit(COMMAND_LIMIT, peripheral.disconnect()).await;
            }
            let _ = done.send(id.clone());
            if let Err(e) = result {
                let _ = events.send(Event::new("failed", &id, format!("Could not connect: {e}")));
                return;
            }
            let services: Vec<String> = peripheral
                .services()
                .iter()
                .map(|s| short_hex(&s.uuid))
                .filter(|s| KNOWN.contains(&s.as_str()))
                .collect();
            let _ = events.send(Event::new("connected", &id, services.join(",")));
            let Ok(mut stream) = peripheral.notifications().await else { return };
            while let Some(n) = stream.next().await {
                let mut event = Event::new("notified", &id, short_hex(&n.uuid));
                event.bytes = n.value;
                if events.send(event).is_err() {
                    return;
                }
            }
        });
        self.listeners.insert(key, listener);
    }

    /// Resumes a paused scan once no connection attempt is left.
    async fn connection_ended(&mut self, id: &str) {
        self.connecting.remove(id);
        if QUIET_TO_CONNECT && self.connecting.is_empty() && !self.wanted.is_empty() && !self.scanning {
            self.start_scan().await;
        }
    }

    fn find(&self, id: &str, uuid: Uuid) -> Option<(Peripheral, Characteristic)> {
        let peripheral = self.peripherals.get(id)?;
        let characteristic = peripheral.characteristics().into_iter().find(|c| c.uuid == uuid)?;
        Some((peripheral.clone(), characteristic))
    }
}

/// Whether a connection is worth pausing the search for: a sleeping device would hold it up for nothing.
fn may_connect(searching: bool, connected: bool, seen: bool) -> bool {
    !QUIET_TO_CONNECT || !searching || connected || seen
}

/// Ends a Bluetooth step that takes too long with btleplug's own TimedOut error.
async fn limit<T>(time: Duration, step: impl Future<Output = btleplug::Result<T>>) -> btleplug::Result<T> {
    tokio::time::timeout(time, step).await.unwrap_or(Err(btleplug::Error::TimedOut(time)))
}

async fn connect(peripheral: &Peripheral) -> btleplug::Result<()> {
    limit(CONNECT_LIMIT, async {
        if !peripheral.is_connected().await? {
            peripheral.connect().await?;
        }
        Ok(())
    })
    .await?;
    limit(DISCOVER_LIMIT, peripheral.discover_services()).await
}

#[cfg(test)]
mod tests {
    use super::*;

    #[tokio::test]
    async fn limit_ends_a_stalled_step() {
        let short = Duration::from_millis(10);
        let stalled = limit(short, std::future::pending::<btleplug::Result<()>>()).await;
        assert!(matches!(stalled, Err(btleplug::Error::TimedOut(_))));
        assert_eq!(limit(short, async { Ok(7) }).await.unwrap(), 7);
    }

    #[test]
    fn short_ids_name_vendor_uuids() {
        for (id, full) in [
            ("fec1", "6e40fec1-b5a3-f393-e0a9-e50e24dcca9e"),
            ("f680", "d273f680-d548-419d-b9d1-fa0472345229"),
            ("f681", "d273f681-d548-419d-b9d1-fa0472345229"),
            ("f683", "d273f683-d548-419d-b9d1-fa0472345229"),
            ("0001", "00000001-19ca-4651-86e5-fa29dcdd09d1"),
            ("2ad2", "00002ad2-0000-1000-8000-00805f9b34fb"),
        ] {
            let uuid = short_uuid(id).unwrap();
            assert_eq!(uuid.to_string(), full);
            assert_eq!(short_hex(&uuid), id);
        }
    }

    #[test]
    fn sleeping_devices_do_not_pause_a_search() {
        assert!(may_connect(false, false, false), "no search: any device");
        assert!(may_connect(true, true, false), "already connected");
        assert!(may_connect(true, false, true), "seen by the search");
        assert_eq!(may_connect(true, false, false), !QUIET_TO_CONNECT, "refused on Linux only");
    }
}
