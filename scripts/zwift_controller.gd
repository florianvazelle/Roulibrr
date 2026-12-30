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
const CLICK_V2_START := [0xFF, 0x04, 0x00]
## A Click v2 switches itself off about 65 s after its handshake, so it is greeted again well before.
const GREET_SECONDS := 25.0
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
## What each button does during a ride: RideKeys' action names, and erg, skip and extend, which have no key.
const ACTIONS := {"plus": "harder", "up": "harder", "side_right": "harder",
	"shift_up_left": "harder", "shift_up_right": "harder",
	"minus": "easier", "b": "easier", "side_left": "easier",
	"shift_down_left": "easier", "shift_down_right": "easier",
	"a": "pause", "right": "pause", "z": "lap", "left": "camera", "y": "erg", "down": "erg"}
## Where a Ride or Click v2 differs: it has both halves' buttons, so some are free for the workout.
const RIDE_ACTIONS := {"down": "easier", "right": "skip", "b": "extend"}
## The buttons the HUD can name; the others are shifters or carry the same + and − as the screen.
const LABELLED := ["left", "up", "right", "down", "a", "b", "y", "z"]
## The labelled buttons on the right half of a Click v2.
const RIGHT_HALF := ["a", "b", "y", "z"]
const LEFT_HALF_TEXT := "Without a recent unlock in the Zwift app, this half stops sending presses after about a minute. Connect the right half instead."

var _service := SERVICE
var _held := []
var _click_v2 := false
var _greeted_at := -INF
var _right_half := false  # a Click v2 used by its right half alone: + and B shift
var _play := {}  # PLAY_LEFT or PLAY_RIGHT once a message told which half this is


func _init(backend: BleBackend, device_id: String, device_name: String, device_services: PackedStringArray) -> void:
	super(backend, device_id, device_name, device_services)
	if RIDE_SERVICE in services:
		_service = RIDE_SERVICE
		_click_v2 = "Click" in device_name  # its handshake answer can be a bare "RideOn", like any controller's
		_right_half = _click_v2 and not "(left)" in device_name  # only desktop names the half; the right one is advised
	_backend.subscribe(id, _service, ASYNC)
	_backend.subscribe(id, _service, SYNC_TX)
	_backend.write(id, _service, SYNC_RX, PackedByteArray(RIDE_ON))


func tick(now: float) -> void:
	if not _click_v2 or state != "connected" or now - maxf(connected_at, _greeted_at) < GREET_SECONDS:
		return
	_greeted_at = now
	_backend.write(id, _service, SYNC_RX, PackedByteArray(RIDE_ON))


func kind_label() -> String:
	return "ride controller"


func on_notified(_characteristic: String, bytes: PackedByteArray) -> void:
	if bytes.slice(0, 6) == PackedByteArray(RIDE_ON):
		if _click_v2:
			_backend.write(id, _service, SYNC_RX, PackedByteArray(CLICK_V2_START))
		return
	var now = buttons(bytes)
	if now == null:
		return  # battery, idle or handshake messages
	if bytes[0] == PLAY:
		var side = varints(bytes.slice(1)).get(1)
		if side != null:
			_play = PLAY_RIGHT if side == 0 else PLAY_LEFT
	var before := _held
	_held = now  # first: the ride screen asks is_holding() on a press
	for button in now:
		if not button in before:
			pressed.emit(action_of(button))
	for button in before:
		if not button in now:
			released.emit(action_of(button))


## A lost controller holds nothing.
func on_disconnected() -> void:
	super()
	var before := _held
	_held = []
	for button in before:
		released.emit(action_of(button))


## The left half of a Click v2, which Zwift locks. Connected, it also passes on the right half's buttons.
func is_left_half() -> bool:
	return _click_v2 and not _right_half


func action_of(button: String) -> String:
	if _right_half and button == "b":
		button = "minus"  # the real one is on the other half
	if _click_v2 and button == "shift_up_left":
		button = "minus"  # a Click v2 sends its − as the Ride's left shift up
	if _service == RIDE_SERVICE and RIDE_ACTIONS.has(button):
		return RIDE_ACTIONS[button]
	return ACTIONS[button]


func is_holding(action: String) -> bool:
	return _held.any(func(b): return action_of(b) == action)


## The letter or arrow button of each action this controller has, action -> button. Empty for a Click, for a Play
## that hasn't told its half yet, and once disconnected.
func labels() -> Dictionary:
	var out := {}
	if state != "connected":
		return out
	for button in RIDE_BUTTONS.values() if _service == RIDE_SERVICE else _play.values():
		if button in (RIGHT_HALF if _right_half else LABELLED) and not out.has(action_of(button)):
			out[action_of(button)] = button
	return out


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
