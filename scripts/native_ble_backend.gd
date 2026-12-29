class_name NativeBleBackend
extends BleBackend
## Desktop Bluetooth through the NativeBle GDExtension (native/ble, btleplug). Polls its events every frame.

## Longest the app waits for its devices to disconnect when it quits.
const QUIT_WAIT_MS := 1500

var _native: RefCounted  # NativeBle; typed loosely because the class only exists when the library loaded
var _unavailable_reason := ""
var _linked := {}  # ids of the connected devices


static func library_loaded() -> bool:
	return ClassDB.class_exists("NativeBle")


func _init() -> void:
	super()  # hooks the log to the signals
	picks_device = false
	if library_loaded():
		_native = ClassDB.instantiate("NativeBle")


func is_available() -> bool:
	return _native != null and _native.is_available()


func unavailable_reason() -> String:
	return _unavailable_reason


func _scan(kind: String, all: bool) -> void:
	_native.scan(kind, all)


func _stop_scan() -> void:
	_native.stop_scan()


func _connect_device(id: String) -> void:
	_native.connect_device(id)


func _subscribe(id: String, _service: String, characteristic: String) -> void:
	_native.subscribe(id, characteristic)


func _write(id: String, _service: String, characteristic: String, bytes: PackedByteArray) -> void:
	_native.write(id, characteristic, bytes)


func _disconnect_device(id: String) -> void:
	_native.disconnect_device(id)


func _process(_delta: float) -> void:
	if _native:
		for event in _native.poll():
			handle_event(event)


## Linux keeps a device connected after the app quits. A Click v2 then stays in its old, silent session, so let go first.
func _exit_tree() -> void:
	for id in _linked:
		_native.disconnect_device(id)
	var until := Time.get_ticks_msec() + QUIT_WAIT_MS
	while not _linked.is_empty() and Time.get_ticks_msec() < until:
		OS.delay_msec(20)
		for event in _native.poll():
			if event[0] == "disconnected":
				_linked.erase(event[1])


## [kind, id, text, bytes] from the native worker.
func handle_event(event: Array) -> void:
	var id: String = event[1]
	if event[0] == "connected" and _native:
		_linked[id] = true
	elif event[0] == "disconnected":
		_linked.erase(id)
	match event[0]:
		"available":
			availability_changed.emit()
		"unavailable":
			_unavailable_reason = event[2]
			availability_changed.emit()
		"found": emit_found(id, event[2])
		"connected": connected.emit(id, PackedStringArray(String(event[2]).split(",", false)))
		"notified": notified.emit(id, event[2], event[3])
		"disconnected": disconnected.emit(id)
		"failed": failed.emit(id, "Bluetooth: " + String(event[2]))
