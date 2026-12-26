class_name ObcButtons
extends RefCounted
## Decodes the buttons of an OpenBikeControl device, a controller or a smart bike, into ride actions: one per press
## (see the openspec open-bike-control design). Messages list only the buttons that changed.

## Short ids the backends turn into d273XXXX-d548-419d-b9d1-fa0472345229.
const SERVICE := "f680"
const STATE := "f681"  # button notifications
const APP_INFO := "f683"  # what the app tells the device
## A button reported this soon after connecting (seconds) was already held: it does nothing.
const SETTLE_SECONDS := 1.0
## Protocol button id -> action. When one press sends several ids, the first held one here acts.
const ACTIONS := {0x01: "harder", 0x02: "easier", 0x30: "harder", 0x31: "easier", 0x33: "pause", 0x34: "resume",
	0x35: "lap", 0x40: "camera"}

var _held := {}  # id -> true while held


## The newly pressed action of a button message, or "". While settling, it only learns what is held.
func read(b: PackedByteArray, settling: bool) -> String:
	if b.is_empty() or b[0] != 0x01:
		return ""
	var before := _held.keys().map(func(id): return ACTIONS.get(id))
	for i in range(1, b.size() - 1, 2):  # a cut last pair is left out
		if b[i + 1]:  # 1 is pressed, more an analog value
			_held[b[i]] = true
		else:
			_held.erase(b[i])
	if settling:
		return ""
	for id in ACTIONS:
		if _held.has(id) and not ACTIONS[id] in before:
			return ACTIONS[id]
	return ""


## Tells the device the app's name, version and the buttons it uses; nothing about the rider.
static func app_info(version: String) -> PackedByteArray:
	var out := PackedByteArray([0x04, 0x01])
	for text in ["roulibrr", version]:
		var bytes: PackedByteArray = text.to_utf8_buffer().slice(0, 32)
		out.append(bytes.size())
		out.append_array(bytes)
	out.append(ACTIONS.size())
	out.append_array(PackedByteArray(ACTIONS.keys()))
	return out
