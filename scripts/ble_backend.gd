class_name BleBackend
extends Node
## Raw Bluetooth LE byte pipe. Decoding lives in BleDevice and BleProtocol. Each platform overrides the methods with
## an underscore; callers use the plain ones, which log first.

## rssi is the signal in dBm (0 when unknown); services are the advertised short ids the app uses.
signal device_found(id: String, name: String, rssi: int, services: PackedStringArray)
signal connected(id: String, services: PackedStringArray)
signal disconnected(id: String)
signal notified(id: String, characteristic: String, bytes: PackedByteArray)
signal failed(id: String, message: String)
## The platform finished checking (or lost) its Bluetooth adapter.
signal availability_changed

## True when the platform picks one device itself (the Web Bluetooth chooser) instead of listing scan results.
var picks_device := false
var ble_log := BleLog.new()


## The log connects first, so a received message comes before the command it triggers.
func _init() -> void:
	device_found.connect(ble_log.found)
	connected.connect(ble_log.connected)
	disconnected.connect(ble_log.disconnected)
	notified.connect(ble_log.received)
	failed.connect(ble_log.failed)
	availability_changed.connect(log_availability)


## Emits device_found from "<rssi>|<services>|<name>" (native and Android); the name may contain "|".
func emit_found(id: String, text: String) -> void:
	var parts := text.split("|", true, 2)
	if parts.size() < 3:
		device_found.emit(id, text, 0, PackedStringArray())
	else:
		device_found.emit(id, parts[2], parts[0].to_int(), PackedStringArray(parts[1].split(",", false)))


func is_available() -> bool:
	return false


## Why there is no Bluetooth, for the rider; "" when unknown.
func unavailable_reason() -> String:
	return ""


func log_availability() -> void:
	ble_log.add("Bluetooth available" if is_available() else "Bluetooth unavailable: " + ble_log.mask_text(unavailable_reason()))


## kind is "trainer" (which includes power meters), "power", "hr", "cadence", "controller" or "any" (every service the app uses); all lists every named device instead of filtering on services.
func scan(kind: String, all := false) -> void:
	ble_log.add("scan %s%s" % [kind, " (all devices)" if all else ""])
	_scan(kind, all)


func stop_scan() -> void:
	ble_log.add("stop scan")
	_stop_scan()


func connect_device(id: String) -> void:
	ble_log.add("connect " + ble_log.label(id))
	_connect_device(id)


func subscribe(id: String, service: String, characteristic: String) -> void:
	ble_log.add("subscribe %s %s" % [ble_log.label(id), characteristic])
	_subscribe(id, service, characteristic)


func write(id: String, service: String, characteristic: String, bytes: PackedByteArray) -> void:
	ble_log.sent(id, characteristic, bytes)
	_write(id, service, characteristic, bytes)


func disconnect_device(id: String) -> void:
	ble_log.add("disconnect " + ble_log.label(id))
	_disconnect_device(id)


func _scan(_kind: String, _all: bool) -> void:
	pass


func _stop_scan() -> void:
	pass


func _connect_device(_id: String) -> void:
	pass


func _subscribe(_id: String, _service: String, _characteristic: String) -> void:
	pass


func _write(_id: String, _service: String, _characteristic: String, _bytes: PackedByteArray) -> void:
	pass


func _disconnect_device(_id: String) -> void:
	pass
