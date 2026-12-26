class_name BleProtocol
## Byte-level decoding and encoding for the Bluetooth SIG FTMS, Cycling Power, Cycling Speed and Cadence and
## Heart Rate profiles, and Tacx's FE-C over Bluetooth.
## UUIDs are 16-bit, written as lowercase hex strings.

const FTMS := "1826"
const INDOOR_BIKE_DATA := "2ad2"
const CONTROL_POINT := "2ad9"
const FITNESS_MACHINE_STATUS := "2ada"
const CYCLING_POWER := "1818"
const POWER_MEASUREMENT := "2a63"
const HEART_RATE := "180d"
const HR_MEASUREMENT := "2a37"
const SPEED_CADENCE := "1816"
const SPEED_CADENCE_MEASUREMENT := "2a5b"
## Tacx's own service, by the short ids the backends turn into 6e40XXXX-b5a3-f393-e0a9-e50e24dcca9e. Each packet is
## one ANT+ FE-C message.
const TACX_FEC := "fec1"
const TACX_FEC_DATA := "fec2"
const TACX_FEC_CONTROL := "fec3"
const FEC_FRAME_BYTES := 13
const FEC_BIKE_KG := 10.0  # the bike's share of the total weight sent, which is all the trainer uses

const OP_REQUEST_CONTROL := 0x00
const OP_TARGET_POWER := 0x05
const OP_START := 0x07
const OP_SIMULATION := 0x11
const OP_SPIN_DOWN := 0x13
const OP_RESPONSE := 0x80
const RESULT_SUCCESS := 0x01
const RESULT_NOT_SUPPORTED := 0x02
## Fitness Machine Status ops: spin-down status (value 1 requested, 2 success, 3 error, 4 stop pedalling).
const STATUS_SPIN_DOWN := 0x14
const STATUS_CONTROL_LOST := 0xFF

const MAX_TRAINER_GRADE := 20.0  # the max grade setting's own limit
const DEFAULT_MAX_GRADE := 15.0
const DOWNHILL_SHARE := 0.5  # descents are softened so the rider doesn't spin out
## Air drag (kg/m) of the speed model, so the trainer feels the same air.
const CW := 0.5 * RidePhysics.AIR_DENSITY * RidePhysics.CDA
const ERG_RAMP_SECONDS := 6.0
## Indoor Bike Data in message order: [flag bit, size in bytes, field ("" when not used)]. Bit 0 is inverted:
## "More Data" clear means speed is present.
const INDOOR_BIKE_FIELDS := [[0, 2, "speed"], [1, 2, ""], [2, 2, "cadence"], [3, 2, ""], [4, 3, ""], [5, 2, ""],
	[6, 2, "power"], [7, 2, ""], [8, 5, ""], [9, 1, "hr"]]


## Where each named Indoor Bike Data field present in the message starts. Stops at the first one cut short.
static func indoor_bike_offsets(b: PackedByteArray) -> Dictionary:
	var out := {}
	if b.size() < 2:
		return out
	var flags := b.decode_u16(0)
	var i := 2
	for field in INDOOR_BIKE_FIELDS:
		var present: bool = (flags & (1 << field[0]) == 0) if field[0] == 0 else (flags & (1 << field[0]) != 0)
		if not present:
			continue
		if i + field[1] > b.size():
			return out  # truncated packet: keep what was complete
		if field[2]:
			out[field[2]] = i
		i += field[1]
	return out


## FTMS Indoor Bike Data. Returns the fields present among speed (m/s), cadence, power, hr (null when 0).
static func parse_indoor_bike_data(b: PackedByteArray) -> Dictionary:
	var out := {}
	var offsets := indoor_bike_offsets(b)
	for field in offsets:
		var i: int = offsets[field]
		match field:
			"speed": out.speed = b.decode_u16(i) / 100.0 / 3.6
			"cadence": out.cadence = b.decode_u16(i) / 2.0
			"power": out.power = b.decode_s16(i)
			"hr": out.hr = b[i] if b[i] > 0 else null  # the key stays, so a merge clears the older reading
	return out


## Cycling Power Measurement. Returns power and, when present, cumulative crank revolutions and event time.
static func parse_power_measurement(b: PackedByteArray) -> Dictionary:
	if b.size() < 4:
		return {}
	var flags := b.decode_u16(0)
	var out := {"power": b.decode_s16(2)}
	var i := 4
	if flags & 1:
		i += 1  # pedal power balance
	if flags & 4:
		i += 2  # accumulated torque
	if flags & 16:
		i += 6  # wheel revolutions
	if flags & 32 and i + 4 <= b.size():
		out.crank_revs = b.decode_u16(i)
		out.crank_time = b.decode_u16(i + 2)
	return out


## Cycling Speed and Cadence Measurement. Returns speed_only (wheel data without crank data) and, when present,
## the crank counters under the same keys as parse_power_measurement.
static func parse_speed_cadence(b: PackedByteArray) -> Dictionary:
	if b.is_empty():
		return {}
	var out := {"speed_only": b[0] & 3 == 1}
	var i := 7 if b[0] & 1 else 1  # flags, then wheel revolutions and time
	if b[0] & 2 and i + 4 <= b.size():
		out.crank_revs = b.decode_u16(i)
		out.crank_time = b.decode_u16(i + 2)
	return out


## Cadence from two crank readings (time in 1/1024 s, both counters wrap at 65536); null if no new event.
static func crank_cadence(prev: Dictionary, cur: Dictionary) -> Variant:
	if not prev.has("crank_revs") or not cur.has("crank_revs"):
		return null
	var revs: int = (cur.crank_revs - prev.crank_revs) & 0xFFFF
	var ticks: int = (cur.crank_time - prev.crank_time) & 0xFFFF
	if ticks == 0:
		return null
	return revs / (ticks / 1024.0) * 60.0


## Null for 0 too: a strap without skin contact can send it.
static func parse_heart_rate(b: PackedByteArray) -> Variant:
	if b.size() < 2:
		return null
	if b[0] & 1 and b.size() < 3:
		return null
	var hr := b.decode_u16(1) if b[0] & 1 else b[1]
	return hr if hr > 0 else null


## Control point response: {op, success, result, params}, or {} when the packet is not a response.
## A spin-down reply's params are the target speed low and high, uint16 in 0.01 km/h.
static func parse_control_response(b: PackedByteArray) -> Dictionary:
	if b.size() < 3 or b[0] != OP_RESPONSE:
		return {}
	return {"op": b[1], "success": b[2] == RESULT_SUCCESS, "result": b[2], "params": b.slice(3)}


## Fitness Machine Status: {op, value} (value is the first parameter byte, or -1), or {} when empty.
static func parse_machine_status(b: PackedByteArray) -> Dictionary:
	if b.is_empty():
		return {}
	return {"op": b[0], "value": b[1] if b.size() > 1 else -1}


## Starts a spin-down calibration.
static func spin_down() -> PackedByteArray:
	return PackedByteArray([OP_SPIN_DOWN, 0x01])


static func request_control() -> PackedByteArray:
	return PackedByteArray([OP_REQUEST_CONTROL])


static func start() -> PackedByteArray:
	return PackedByteArray([OP_START])


static func target_power(watts: int) -> PackedByteArray:
	var b := PackedByteArray([OP_TARGET_POWER, 0, 0])
	b.encode_s16(1, clampi(watts, 0, 4000))
	return b


static func simulation(grade_pct: float, wind_mps := 0.0, crr := RidePhysics.CRR, cw := CW) -> PackedByteArray:
	var b := PackedByteArray([OP_SIMULATION, 0, 0, 0, 0, 0, 0])
	b.encode_s16(1, clampi(roundi(wind_mps * 1000.0), -32768, 32767))
	b.encode_s16(3, roundi(grade_pct * 100.0))
	b[5] = clampi(roundi(crr * 10000.0), 0, 255)
	b[6] = clampi(roundi(cw * 100.0), 0, 255)
	return b


## The road the trainer feels: road grade times difficulty (0..1), softened downhill, times rider mass over the
## mass the trainer assumes, clamped to ± max_grade. Virtual gears apply after this (TrainerService.gear_grade).
static func trainer_grade(road_grade_pct: float, difficulty: float, max_grade := DEFAULT_MAX_GRADE, mass_ratio := 1.0) -> float:
	var downhill := DOWNHILL_SHARE if road_grade_pct < 0.0 else 1.0
	return clampf(road_grade_pct * difficulty * downhill * mass_ratio, -max_grade, max_grade)


## ERG target factor after starting from standstill: 50 % rising linearly to 100 % over 6 s.
static func erg_ramp_factor(seconds_pedalling: float) -> float:
	return 0.5 + 0.5 * clampf(seconds_pedalling / ERG_RAMP_SECONDS, 0.0, 1.0)


## An 8-byte FE-C page as a whole ANT message: sync, length, acknowledged data, channel 5, page, XOR checksum.
static func fec_message(page: PackedByteArray) -> PackedByteArray:
	var b := PackedByteArray([0xA4, 0x09, 0x4F, 0x05])
	b.append_array(page)
	var checksum := 0
	for byte in b:
		checksum ^= byte
	b.append(checksum)
	return b


## Speed (m/s) and hr from page 16; cadence, power and weight_wanted from page 25. Values marked invalid are left out.
## The checksum isn't checked: Tacx's document contradicts itself on it, and Bluetooth already guards the bytes.
static func parse_fec(b: PackedByteArray) -> Dictionary:
	var out := {}
	if b.size() < FEC_FRAME_BYTES or b[0] != 0xA4 or b[1] < 9:
		return out
	match b[4]:
		0x10:
			if b.decode_u16(8) != 0xFFFF:
				out.speed = b.decode_u16(8) / 1000.0
			if b[10] != 0xFF and b[10] != 0:
				out.hr = b[10]
		0x19:
			if b[6] != 0xFF:
				out.cadence = float(b[6])
			var power := b.decode_u16(9) & 0xFFF
			if power != 0xFFF:
				out.power = power
			out.weight_wanted = b[10] & 0x40 != 0
	return out


static func fec_target_power(watts: int) -> PackedByteArray:
	var b := PackedByteArray([0x31, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0, 0])
	b.encode_u16(6, clampi(watts, 0, 4000) * 4)
	return b


## Without this page the trainer assumes more air drag than the speed model.
static func fec_wind(wind_mps: float) -> PackedByteArray:
	return PackedByteArray([0x32, 0xFF, 0xFF, 0xFF, 0xFF, roundi(CW * 100.0), clampi(roundi(wind_mps * 3.6) + 127, 0, 254), 100])


static func fec_track(grade_pct: float) -> PackedByteArray:
	var b := PackedByteArray([0x33, 0xFF, 0xFF, 0xFF, 0xFF, 0, 0, roundi(RidePhysics.CRR / 0.00005)])
	b.encode_u16(5, roundi((grade_pct + 200.0) * 100.0))
	return b


## The rider and bike weight, on 0.70 m wheels.
static func fec_weight(total_kg: float) -> PackedByteArray:
	var bike := roundi(FEC_BIKE_KG / 0.05)
	var b := PackedByteArray([0x37, 0, 0, 0xFF, (bike & 0xF) << 4 | 0xF, bike >> 4, 70, 0])
	b.encode_u16(1, clampi(roundi((total_kg - FEC_BIKE_KG) * 100.0), 0, 0xFFFE))
	return b
