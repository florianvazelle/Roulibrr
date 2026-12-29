class_name ObcButtons
extends RefCounted
## Decodes the buttons of an OpenBikeControl device, a controller or a smart bike, into ride actions: one per press
## (see the openspec open-bike-control and obc-full-protocol designs). Messages list only the buttons that changed.

## Short ids the backends turn into d273XXXX-d548-419d-b9d1-fa0472345229.
const SERVICE := "f680"
const STATE := "f681"  # button notifications
const VIBRATION := "f682"
const APP_INFO := "f683"  # what the app tells the device
## A button reported this soon after connecting (seconds) was already held: it does nothing.
const SETTLE_SECONDS := 1.0
## Protocol button id -> action. When one press sends several ids, the first held one here acts.
const ACTIONS := {0x01: "harder", 0x02: "easier", 0x30: "harder", 0x31: "easier", 0x33: "pause", 0x34: "resume",
	0x35: "lap", 0x40: "camera", 0x32: "skip_now", 0x36: "previous", 0x38: "erg", 0x39: "break", 0x3C: "cruise",
	0x44: "hud", 0x45: "map", 0x24: "screenshot", 0x16: "menu", 0x10: "harder", 0x11: "easier"}
## Protocol button id -> what it does outside a ride: an input action, or "home".
const MENU := {0x10: "ui_up", 0x11: "ui_down", 0x12: "ui_left", 0x13: "ui_right", 0x14: "ui_accept", 0x15: "ui_cancel",
	0x17: "home"}
const GEAR := 0x03  # its value is the gear + 1
const CAMERA := 0x40
const CRUISE := 0x3C
const LOOK := 0x1C  # 0x80 is straight ahead, 0x02 fully left, 0xFE fully right
const LOOK_LEFT := 0x12
const LOOK_RIGHT := 0x13
## Vibration patterns.
const DOUBLE_PULSE := 0x02
const SUCCESS := 0x05
const WARNING := 0x06

## What the last message newly pressed for the menus: a MENU value, or "".
var menu := ""
## How far the rider looks to the side now, -1 (left) to 1 (right).
var look := 0.0
var _held := {}  # id -> its value while held
var _new := {}  # id -> its value, for the presses of the last message, even if it also released them
var _look_value := 0.0
var _sides := {}  # LOOK_LEFT and LOOK_RIGHT while held, unless held since the connection


## The newly pressed action of a button message, or "". While settling, it only learns what is held.
## A value goes behind a colon: "gear:12" (1 is the first), "camera:0" (0 is the first), "cruise:250" (watts).
func read(b: PackedByteArray, settling: bool) -> String:
	menu = ""
	if b.is_empty() or b[0] != 0x01:
		return ""
	var acted := _held.keys().map(func(id): return ACTIONS.get(id))
	_new = {}
	for i in range(1, b.size() - 1, 2):  # a cut last pair is left out
		_update(b[i], b[i + 1], settling)
	if settling:
		return ""
	look = _look_value if _look_value else float(_sides.has(LOOK_RIGHT)) - float(_sides.has(LOOK_LEFT))
	for id in MENU:
		if _new.has(id):
			menu = MENU[id]
			break
	if _new.has(GEAR):
		return "%s:%d" % ["gear", _new[GEAR] - 1]
	for id in ACTIONS:
		if _new.has(id) and not ACTIONS[id] in acted:
			return _with_value(ACTIONS[id], id, _new[id])
	return ""


func _update(id: int, value: int, settling: bool) -> void:
	if id == LOOK:
		if value != 0x01 and value != 0xFF and not settling:  # those two mean nothing
			_look_value = (value - 0x80) / 126.0 if value else 0.0
	elif value == 0:
		_held.erase(id)
		_sides.erase(id)
	elif not (id == GEAR and value == 1) and not (id == CRUISE and value > 1 and value < 10):  # reserved values
		if not _held.has(id) or (id == GEAR and _held[id] != value):  # each new gear acts, without a release
			_new[id] = value
			if id in [LOOK_LEFT, LOOK_RIGHT] and not settling:
				_sides[id] = true
		_held[id] = value


static func _with_value(action: String, id: int, value: int) -> String:
	if value > 1 and id == CAMERA:
		return "%s:%d" % [action, value - 2]
	if value > 1 and id == CRUISE:
		return "%s:%d" % [action, value * 5]
	return action


## Every id that does something, for the app information.
static func used_ids() -> Array:
	var ids := ACTIONS.keys() + [GEAR, LOOK]
	for id in MENU:
		if not id in ids:
			ids.append(id)
	return ids


## Tells the device the app's name, version and the buttons it uses; nothing about the rider.
static func app_info(version: String) -> PackedByteArray:
	var out := PackedByteArray([0x04, 0x01])
	for text in ["roulibrr", version]:
		var bytes: PackedByteArray = text.to_utf8_buffer().slice(0, 32)
		out.append(bytes.size())
		out.append_array(bytes)
	var ids := used_ids()
	out.append(ids.size())
	out.append_array(PackedByteArray(ids))
	return out
