class_name ZwiftController
extends BleDevice
## A Zwift Click, Click v2, Ride or Play controller, following BikeControl's implementation
## (see openspec zwift-cog-compatibility and controller-actions designs). Reports each newly pressed
## button as its RideKeys action; buttons without one (on/off, power-up, paddles) are ignored.

const SERVICE := "0001"  # Click v1, Play: 00000001-19CA-4651-86E5-FA29DCDD09D1
const RIDE_SERVICE := "fc82"  # Ride, Click v2
const ASYNC := "0002"  # button notifications
const SYNC_RX := "0003"  # commands
const SYNC_TX := "0004"  # command answers
const RIDE_ON := [0x52, 0x69, 0x64, 0x65, 0x4F, 0x6E]  # "RideOn"
const CLICK_V2_ANSWER := [0x02, 0x03]  # after "RideOn"
const CLICK_V2_START := [0xFF, 0x04, 0x00]
const CLICK := 0x37
const PLAY := 0x07
const RIDE := 0x23
## Ride and Click v2 button bits; a press clears its bit.
const RIDE_BUTTONS := {0x1: "left", 0x2: "up", 0x4: "right", 0x8: "down", 0x10: "a", 0x20: "b", 0x40: "y", 0x80: "z",
	0x100: "shift_up_left", 0x200: "shift_down_left", 0x1000: "shift_up_right", 0x2000: "shift_down_right"}
## Message fields of the Click and of each Play side; 0 means pressed.
const CLICK_BUTTONS := {1: "plus", 2: "minus"}
const PLAY_LEFT := {2: "up", 3: "left", 4: "right", 5: "down", 6: "side_left"}
const PLAY_RIGHT := {2: "y", 3: "z", 4: "a", 5: "b", 6: "side_right"}
## What each button does during a ride, in RideKeys' action names.
const ACTIONS := {"plus": "harder", "up": "harder", "y": "harder", "side_right": "harder",
	"shift_up_left": "harder", "shift_up_right": "harder",
	"minus": "easier", "down": "easier", "b": "easier", "side_left": "easier",
	"shift_down_left": "easier", "shift_down_right": "easier",
	"a": "pause", "right": "pause", "z": "lap", "left": "camera"}

var _service := SERVICE
var _held := []
var _click_v2 := false


func _init(backend: BleBackend, device_id: String, device_name: String, device_services: PackedStringArray) -> void:
	super(backend, device_id, device_name, device_services)
	if RIDE_SERVICE in services:
		_service = RIDE_SERVICE
	_backend.subscribe(id, _service, ASYNC)
	_backend.subscribe(id, _service, SYNC_TX)
	_backend.write(id, _service, SYNC_RX, PackedByteArray(RIDE_ON))


func kind_label() -> String:
	return "ride controller"


func on_notified(_characteristic: String, bytes: PackedByteArray) -> void:
	if bytes.slice(0, 8) == PackedByteArray(RIDE_ON + CLICK_V2_ANSWER):
		_click_v2 = true
		_backend.write(id, _service, SYNC_RX, PackedByteArray(CLICK_V2_START))
		return
	var now = buttons(bytes)
	if now == null:
		return  # battery, idle or handshake messages
	for button in now:
		if not button in _held:
			# a Click v2 sends its − as the Ride's left shift up
			pressed.emit("easier" if _click_v2 and button == "shift_up_left" else ACTIONS[button])
	_held = now


## Names of the buttons held in a button notification, or null for other messages.
static func buttons(b: PackedByteArray) -> Variant:
	if b.is_empty() or not b[0] in [CLICK, PLAY, RIDE]:
		return null
	var f := varints(b.slice(1))
	if b[0] == RIDE:
		var map: int = f.get(1, 0xFFFFFFFF)
		return RIDE_BUTTONS.keys().filter(func(bit): return map & bit == 0).map(func(bit): return RIDE_BUTTONS[bit])
	var names := CLICK_BUTTONS
	if b[0] == PLAY:
		names = PLAY_RIGHT if f.get(1, 1) == 0 else PLAY_LEFT
	return names.keys().filter(func(field): return f.get(field, 1) == 0).map(func(field): return names[field])


## Varint fields of a protobuf message by field number; other wire types are skipped.
static func varints(b: PackedByteArray) -> Dictionary:
	var out := {}
	var i := 0
	while i < b.size():
		var key := _varint(b, i)
		i = key[1]
		match key[0] & 7:
			0:
				var value := _varint(b, i)
				out[key[0] >> 3] = value[0]
				i = value[1]
			1: i += 8
			2:
				var length := _varint(b, i)
				i = length[1] + length[0]
			5: i += 4
			_: break
	return out


## [value, index after it]; a truncated varint ends past the buffer.
static func _varint(b: PackedByteArray, i: int) -> Array:
	var value := 0
	var shift := 0
	while i < b.size():
		value |= (b[i] & 0x7F) << shift
		i += 1
		if b[i - 1] < 0x80:
			return [value, i]
		shift += 7
	return [value, b.size() + 1]
