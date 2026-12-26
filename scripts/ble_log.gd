class_name BleLog
extends RefCounted
## What the app and its Bluetooth devices said to each other since the app started, as text in memory, for a rider
## to save and hand over. Personal data is masked on the way in, so it is never held as text (bluetooth-log design).
## The beginning, where devices are set up, and the latest part are kept; the middle goes when the log is full.

const HEAD_BYTES := 256 * 1024
const CHUNK_BYTES := 1024 * 1024
## Bytes shown of a message whose characteristic has no rule in _payload().
const SHORT_BYTES := 10
## Characteristics logged in full: they carry power, cadence, speed, buttons and commands only.
const FULL := [BleProtocol.CONTROL_POINT, BleProtocol.FITNESS_MACHINE_STATUS, BleProtocol.POWER_MEASUREMENT,
	BleProtocol.SPEED_CADENCE_MEASUREMENT, ObcButtons.STATE, ObcButtons.APP_INFO]
## Words kept in device names, beside the brands and models of the supported trainers list.
const NAME_WORDS := "Bluetooth device trainer bike sensor monitor heart rate HR HRM strap belt power meter pedal pedals " \
	+ "speed cadence RPM controller OpenBikeControl BikeControl Click Play Cog v2 Pro Plus Dual Fit Run Move " \
	+ "Polar H7 H9 H10 OH1 Sense TICKR Magene Coospo Cycplus Xoss iGPSPORT Bryton Suunto Coros Scosche Decathlon " \
	+ "Rysel SRM Rotor Shimano SRAM Power2Max Keiser Schwinn"
## A UUID, then Bluetooth addresses: six or more pairs with one separator, three groups of four, or no separator.
const ADDRESS := "(?i)[0-9a-f]{8}([-_]?)(?:[0-9a-f]{4}\\1){3}[0-9a-f]{12}" \
	+ "|[0-9a-f]{1,2}([:_. -])(?:[0-9a-f]{1,2}\\2){4,}[0-9a-f]{1,2}" \
	+ "|[0-9a-f]{4}([.:-])[0-9a-f]{4}\\3[0-9a-f]{4}|[0-9a-f]{12,}"
## Bytes masked in Tacx's FE-C messages, by page: heart rate, rider and bike weight, serial number. The checksum too: it
## would give them away.
const FEC_PERSONAL := {0x10: [10, 12], 0x37: [5, 6, 8, 9, 12], 0x51: [8, 9, 10, 11, 12]}
const MASK := "…"

var _head := PackedByteArray()
var _old := PackedByteArray()
var _new := PackedByteArray()
var _dropped := false
var _labels := {}  # device id -> "d1", in order of first sight
var _addresses := {}  # the address in an id, as bare lower-case hex -> its label
var _known := {}  # name words that may be shown, see _word_key()
var _private := {}  # lower-case words masked in names, masked in error texts too
var _address := RegEx.create_from_string(ADDRESS)
var _name_word := RegEx.create_from_string("[^\\s\"_:()/.,|-]+")  # an odd character stays in its word, which is then unknown
var _text_word := RegEx.create_from_string("[\\p{L}\\p{N}]+")


func _init() -> void:
	var lines := [NAME_WORDS]
	for model in TrainerList.load_models():
		lines.append("%s %s" % [model.brand, model.model])
	for line in lines:
		var before := ""
		for m in _name_word.search_all(line):
			_known[_word_key(before, m.get_string())] = true
			before = m.get_string()


## One line, stamped with the seconds since the app started. Everything personal must be masked before.
func add(entry: String) -> void:
	var line := ("%.3f %s\n" % [Time.get_ticks_msec() / 1000.0, entry]).to_utf8_buffer()
	if _head.size() < HEAD_BYTES:
		_head.append_array(line)
		return
	_new.append_array(line)
	if _new.size() >= CHUNK_BYTES:
		_dropped = not _old.is_empty()
		_old = _new
		_new = PackedByteArray()


## The file to save.
func to_bytes() -> PackedByteArray:
	var out := _header().to_utf8_buffer()
	out.append_array(_head)
	if _dropped:
		out.append_array("--- entries left out here: the log was full ---\n".to_utf8_buffer())
	out.append_array(_old)
	out.append_array(_new)
	return out


func _header() -> String:
	var lines := ["Roulibrr %s Bluetooth log" % ProjectSettings.get_setting("application/config/version"),
		"System: %s %s" % [OS.get_name(), OS.get_version()]]
	if OS.has_feature("android"):
		lines.append("Device: " + OS.get_model_name())
	if OS.has_feature("web"):
		lines.append("Browser: %s" % JavaScriptBridge.eval("navigator.userAgent", true))
	lines.append_array(["Each line: seconds since the app started, then the event. d1, d2... are devices.",
		"> bytes the app asked to send, < bytes received: device, characteristic, bytes in hex.",
		"xx is a masked byte (heart rate, weight or serial number), %s anything else left out." % MASK, "", ""])
	return "\n".join(lines)


func found(id: String, device_name: String, rssi := 0, services := PackedStringArray()) -> void:
	add("found %s \"%s\"%s %s" % [label(id), mask_name(device_name), " %d dBm" % rssi if rssi else "", ",".join(services)])


func connected(id: String, services: PackedStringArray) -> void:
	add("connected %s %s" % [label(id), ",".join(services)])


func disconnected(id: String) -> void:
	add("disconnected " + label(id))


func failed(id: String, message: String) -> void:
	add("failed %s %s" % [label(id), mask_text(message)])


func received(id: String, characteristic: String, bytes: PackedByteArray) -> void:
	add("< %s %s %s" % [label(id), characteristic, _payload(characteristic, bytes)])


func sent(id: String, characteristic: String, bytes: PackedByteArray) -> void:
	add("> %s %s %s" % [label(id), characteristic, _payload(characteristic, bytes)])


## The name a device goes by in the log; "-" for none.
func label(id: String) -> String:
	if id == "":
		return "-"
	if not _labels.has(id):
		_labels[id] = "d%d" % (_labels.size() + 1)
		var address := _address.search(id)
		if address:
			_addresses[_hex(address.get_string())] = _labels[id]
	return _labels[id]


## The message in hex, without personal values. A new protocol adds its rule here.
static func _payload(characteristic: String, bytes: PackedByteArray) -> String:
	var hex := bytes.hex_encode()
	var shown := SHORT_BYTES
	match characteristic.to_lower():
		BleProtocol.HR_MEASUREMENT:  # the flags stay: they tell whether the strap touches the skin
			return hex.left(2) + "xx".repeat(maxi(bytes.size() - 1, 0))
		BleProtocol.INDOOR_BIKE_DATA:
			var at: int = BleProtocol.indoor_bike_offsets(bytes).get("hr", -1)
			return hex if at < 0 else hex.left(at * 2) + "xx" + hex.substr(at * 2 + 2)
		BleProtocol.TACX_FEC_DATA, BleProtocol.TACX_FEC_CONTROL:
			for at in FEC_PERSONAL.get(bytes[4] if bytes.size() > 4 else -1, []):
				if at < bytes.size():
					hex = hex.left(at * 2) + "xx" + hex.substr(at * 2 + 2)
			shown = BleProtocol.FEC_FRAME_BYTES
		var c when c in FULL:
			return hex
	return hex if bytes.size() <= shown else "%s%s (%d bytes)" % [hex.left(shown * 2), MASK, bytes.size()]


## The known brand, model and device words of a name; each run of other words becomes "…".
func mask_name(device_name: String) -> String:
	var out := PackedStringArray()
	var before := ""
	for m in _name_word.search_all(device_name):
		var word := m.get_string()
		if _known.has(_word_key(before, word)):
			out.append(word)
		else:
			if out.is_empty() or out[-1] != MASK:
				out.append(MASK)
			for part in _text_word.search_all(word):
				if part.get_string().length() > 1 or part.get_string().unicode_at(0) > 127:
					_private[part.get_string().to_lower()] = true
		before = word
	return " ".join(out)


## A single character ("Flux 2") could be an initial, so it only counts right after the word it follows in the list.
static func _word_key(before: String, word: String) -> String:
	return (word if word.length() > 1 else before + " " + word).to_lower()


## An error text with ids as labels, and addresses and the masked words of device names left out.
func mask_text(text: String) -> String:
	for id in _labels:
		if id.length() > 8:  # the web's ids are plain counters
			text = text.replacen(id, _labels[id])
	text = _replace(_address, text, func(match): return _addresses.get(_hex(match), MASK))
	text = _replace(_text_word, text, func(match): return MASK if _private.has(match.to_lower()) else match)
	return text.replace("\n", " ")


static func _replace(regex: RegEx, text: String, replacement: Callable) -> String:
	var out := ""
	var from := 0
	for m in regex.search_all(text):
		out += text.substr(from, m.get_start() - from) + replacement.call(m.get_string())
		from = m.get_end()
	return out + text.substr(from)


static func _hex(address: String) -> String:
	for separator in [":", "_", "-", ".", " "]:
		address = address.replace(separator, "")
	return address.to_lower()
