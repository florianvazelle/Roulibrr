class_name WebBleBackend
extends BleBackend
## Web Bluetooth backend (Chrome, Edge). A small JS shim does the GATT calls and reports back through one callback.

const SHIM := """
window.roulibrrBle = (() => {
  const devices = {};
  let nextId = 1;
  let queue = Promise.resolve();
  // Short ids 0001-0004 are the Zwift controller's vendor UUIDs; no SIG service or characteristic uses them.
  // fec1-fec3 are Tacx's FE-C ones, f680-f683 OpenBikeControl's.
  const uuid = (h) => (parseInt(h, 16) <= 4 ? '0000000' + h.slice(3) + '-19ca-4651-86e5-fa29dcdd09d1'
    : /^fec[123]$/.test(h) ? '6e40' + h + '-b5a3-f393-e0a9-e50e24dcca9e'
    : /^f68[0-3]$/.test(h) ? 'd273' + h + '-d548-419d-b9d1-fa0472345229' : parseInt(h, 16));
  const known = ['1826', 'fec1', '1818', '180d', '1816', 'f680', 'fc82', '0001'];
  const enqueue = (job) => (queue = queue.then(job, job));
  const stalled = new Error('the device did not answer.');
  // Rejects with stalled when the promise takes longer than ms.
  const limit = (ms, promise) => {
    let timer;
    return Promise.race([promise, new Promise((_, reject) => { timer = setTimeout(() => reject(stalled), ms); })])
      .finally(() => clearTimeout(timer));
  };
  // A device that left a command unanswered is disconnected, which reports it: its next commands would stall too.
  const commandFailed = (id, e) => {
    if (e === stalled) devices[id].device.gatt.disconnect();
    else api.emit('failed', id, String(e.message || e), '');
  };
  const api = {
    onEvent: null,
    emit(type, id, a, b) { if (api.onEvent) api.onEvent(type, id, a, b); },
    available: () => !!(navigator.bluetooth && navigator.bluetooth.requestDevice),
    async scan(kind, all) {
      try {
        const power = [{services: [0x1818]}];
        const trainer = [{services: [0x1826]}, {services: [uuid('fec1')]}].concat(power);
        const hr = [{services: [0x180d]}];
        const cadence = [{services: [0x1816]}];
        const controller = [{services: [uuid('f680')]}, {services: [0xfc82]}, {services: [uuid('0001')]}, {namePrefix: 'Zwift'}];
        const filters = kind === 'hr' ? hr : kind === 'controller' ? controller
          : kind === 'power' ? power : kind === 'cadence' ? cadence
          : kind === 'any' ? trainer.concat(hr, cadence, controller) : trainer;
        const optionalServices = known.map(uuid);
        const device = await navigator.bluetooth.requestDevice(all ? {acceptAllDevices: true, optionalServices} : {filters, optionalServices});
        const id = String(nextId++);
        devices[id] = {device, services: {}, chars: {}};
        device.addEventListener('gattserverdisconnected', () => api.emit('disconnected', id, '', ''));
        api.emit('found', id, device.name || 'Bluetooth device', '');
      } catch (e) { api.emit('failed', '', String(e.message || e), ''); }
    },
    async open(id) {
      const d = devices[id];
      if (d.opening) return;  // the running attempt will answer
      d.opening = true;
      d.chars = {};  // those of an earlier connection are no longer valid
      try {
        const server = await limit(20000, d.device.gatt.connect());
        const found = [];
        await limit(10000, (async () => {
          for (const s of known) {
            try { d.services[s] = await server.getPrimaryService(uuid(s)); found.push(s); } catch (e) {}
          }
        })());
        if (!server.connected) throw new Error('the device disconnected.');
        d.opening = false;
        api.emit('connected', id, found.join(','), '');
      } catch (e) {
        d.device.gatt.disconnect();
        d.opening = false;
        api.emit('failed', id, String(e.message || e), '');
      }
    },
    async characteristic(id, service, c) {
      const d = devices[id];
      if (!d.chars[c]) d.chars[c] = await d.services[service].getCharacteristic(uuid(c));
      return d.chars[c];
    },
    subscribe(id, service, c) {
      enqueue(async () => {
        try {
          const ch = await limit(5000, api.characteristic(id, service, c));
          ch.addEventListener('characteristicvaluechanged', (ev) => {
            const v = ev.target.value;
            api.emit('notified', id, c, Array.from(new Uint8Array(v.buffer, v.byteOffset, v.byteLength)).join(','));
          });
          await limit(5000, ch.startNotifications());
        } catch (e) { commandFailed(id, e); }
      });
    },
    write(id, service, c, csv) {
      enqueue(async () => {
        try {
          const ch = await limit(5000, api.characteristic(id, service, c));
          const bytes = new Uint8Array(csv.split(',').map(Number));
          // Tacx takes both kinds; an unanswered write there must not hold up the next one.
          await limit(5000, ch.properties.write && c !== 'fec3' ? ch.writeValueWithResponse(bytes) : ch.writeValueWithoutResponse(bytes));
        } catch (e) { commandFailed(id, e); }
      });
    },
    close(id) { const d = devices[id]; if (d && d.device.gatt.connected) d.device.gatt.disconnect(); },
  };
  return api;
})();
"""

var _js: JavaScriptObject
var _callback: JavaScriptObject  # kept alive: JS holds only a weak handle


func _init() -> void:
	super()  # hooks the log to the signals
	picks_device = true
	JavaScriptBridge.eval(SHIM, true)
	_js = JavaScriptBridge.get_interface("roulibrrBle")
	_callback = JavaScriptBridge.create_callback(_on_event)
	_js.onEvent = _callback


func is_available() -> bool:
	return _js.available()


func _scan(kind: String, all: bool) -> void:
	_js.scan(kind, all)


func _connect_device(id: String) -> void:
	_js.open(id)


func _subscribe(id: String, service: String, characteristic: String) -> void:
	_js.subscribe(id, service, characteristic)


func _write(id: String, service: String, characteristic: String, bytes: PackedByteArray) -> void:
	_js.write(id, service, characteristic, ",".join(Array(bytes).map(str)))


func _disconnect_device(id: String) -> void:
	_js.close(id)


func _on_event(args: Array) -> void:
	var type: String = args[0]
	var id: String = args[1]
	match type:
		"found": device_found.emit(id, args[2], 0, PackedStringArray())  # the chooser already filtered
		"connected": connected.emit(id, PackedStringArray(String(args[2]).split(",", false)))
		"disconnected": disconnected.emit(id)
		"notified": notified.emit(id, args[2], PackedByteArray(Array(String(args[3]).split(",", false)).map(func(s): return s.to_int())))
		"failed": failed.emit(id, "Bluetooth: " + String(args[2]))
