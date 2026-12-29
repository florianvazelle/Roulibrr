class_name BleDevice
extends RefCounted
## A paired Bluetooth device decoded with BleProtocol. Control commands wait until the trainer grants control.

signal state_changed
signal failed(message: String)
signal message(text: String)
## Spin-down progress for the devices screen; calibrating is false once it ended.
signal calibration_changed(text: String)
## A newly pressed button, as the action it does in a ride.
signal pressed(action: String)
## That button let go, or lost with its controller; only from Zwift controllers.
signal released(action: String)
## A newly pressed OpenBikeControl button, as what it does outside a ride (ObcButtons.MENU).
signal menu_pressed(what: String)
## The rider looks to the side: -1 (left) to 1 (right).
signal look_changed(amount: float)

## Readings above this (or below 0: 65 000 W arrives as a negative sint16) are glitches and are dropped.
const MAX_POWER_W := 3000
## Seconds between control requests while another app holds the trainer.
const HELD_RETRY_SECONDS := 10.0
## A sensor repeating its last crank turn this long has stopped turning.
const CRANK_STOP_SECONDS := 2.5
## Seconds a calibration waits for its first answer, then for each further sign of life.
const CALIBRATION_REPLY_SECONDS := 10.0
const CALIBRATION_NEWS_SECONDS := 120.0
## Seconds between messages to a Tacx FE-C trainer, before repeating its target or grade, and between answers when it
## asks for the weight.
const FEC_GAP_SECONDS := 0.25
const FEC_REPEAT_SECONDS := 2.0
const FEC_WEIGHT_SECONDS := 10.0
const HELD_TEXT := "Another app holds the trainer. You ride on its power; ERG comes back when it lets go."

var id: String
var display_name: String
var services: PackedStringArray
var controllable: bool
## The app can run its spin-down; a Tacx FE-C trainer is calibrated in its maker's app.
var can_calibrate: bool
## Rider plus bike weight a Tacx FE-C trainer simulates; set by the service.
var mass_kg := 0.0
var state := "connected"
var values := {}
## Clock time of the last notification, -1 before the first; the service stamps it.
var last_data_at := -1.0
## Clock time of the connection; set by the service.
var connected_at := -INF
## A speed and cadence sensor that has sent wheel data only.
var speed_only := false
var calibrating := false
var calibration := ""
## An OpenBikeControl controller that hasn't refused to vibrate; never a trainer, which a refusal could disconnect.
var can_vibrate := false
var _seen := {}  # reading -> clock time it last arrived
var _bike_data := {}  # readings the trainer's own data has supplied: Cycling Power must not alternate with them
var _backend: BleBackend
var _buttons: ObcButtons  # null without the OpenBikeControl service
var _control := "none"  # none, requested, granted, held (by another app)
var _held_at := -1.0  # clock time of the last control request while held; -1 until the next tick
var _pending := PackedByteArray()
var _calibration_at := -1.0  # clock time the calibration wait began; -1 until the next tick
var _calibration_wait := CALIBRATION_REPLY_SECONDS
var _last_crank := {}
var _crank_at := -1.0  # last_data_at of the last crank turn
var _rejected := {}  # ops already reported as rejected, until one succeeds
var _fec := false  # controlled through Tacx's FE-C service
var _waiting := {}  # FE-C page number -> page not sent yet, the latest only
var _mode_page := PackedByteArray()  # the current target or grade, repeated because a write can be lost
var _wind_page := PackedByteArray()  # the last wind asked for; empty after ERG
var _fec_sent_at := -INF
var _told_kg := 0.0
var _told_at := -INF
var _weight_wanted := false


func _init(backend: BleBackend, device_id: String, device_name: String, device_services: PackedStringArray) -> void:
	_backend = backend
	id = device_id
	display_name = device_name
	services = device_services
	can_calibrate = BleProtocol.FTMS in services
	_fec = BleProtocol.TACX_FEC in services and not can_calibrate
	controllable = can_calibrate or _fec
	if _fec:
		_backend.subscribe(id, BleProtocol.TACX_FEC, BleProtocol.TACX_FEC_DATA)
		_control = "granted"  # nothing to ask for
	elif controllable:
		_backend.subscribe(id, BleProtocol.FTMS, BleProtocol.INDOOR_BIKE_DATA)
		_backend.subscribe(id, BleProtocol.FTMS, BleProtocol.CONTROL_POINT)
		_backend.subscribe(id, BleProtocol.FTMS, BleProtocol.FITNESS_MACHINE_STATUS)
		_control = "requested"
		_write(BleProtocol.request_control())
	if BleProtocol.CYCLING_POWER in services:
		_backend.subscribe(id, BleProtocol.CYCLING_POWER, BleProtocol.POWER_MEASUREMENT)
	elif BleProtocol.SPEED_CADENCE in services and not controllable:  # one crank counter per device
		_backend.subscribe(id, BleProtocol.SPEED_CADENCE, BleProtocol.SPEED_CADENCE_MEASUREMENT)
	if BleProtocol.HEART_RATE in services:
		_backend.subscribe(id, BleProtocol.HEART_RATE, BleProtocol.HR_MEASUREMENT)
	if ObcButtons.SERVICE in services:  # last: a trainer's control comes first
		_buttons = ObcButtons.new()
		can_vibrate = not controllable
		_backend.subscribe(id, ObcButtons.SERVICE, ObcButtons.STATE)
		_backend.write(id, ObcButtons.SERVICE, ObcButtons.APP_INFO,
			ObcButtons.app_info(ProjectSettings.get_setting("application/config/version")))


func kind_label() -> String:
	if controllable:
		return "controllable trainer"
	if BleProtocol.CYCLING_POWER in services:
		return "power only"
	if BleProtocol.HEART_RATE in services:
		return "heart rate"
	if _buttons:
		return "OpenBikeControl controller"
	return "speed only" if speed_only else "speed or cadence sensor"


## A reading's value while connected and heard from lately, else null.
func reading(key: String, now: float) -> Variant:
	if state != "connected" or now - _seen.get(key, -INF) >= TrainerService.QUIET_SECONDS:
		return null
	return values.get(key)


## True once the device has ever sent this reading.
func has_sent(key: String) -> bool:
	return _seen.has(key)


func on_notified(characteristic: String, bytes: PackedByteArray) -> void:
	match characteristic:
		BleProtocol.INDOOR_BIKE_DATA:
			var data := BleProtocol.parse_indoor_bike_data(bytes)
			_store_bike_data(data)
		BleProtocol.TACX_FEC_DATA:
			var data := BleProtocol.parse_fec(bytes)
			if data.has("weight_wanted"):
				_weight_wanted = data.weight_wanted
				data.erase("weight_wanted")
			_store_bike_data(data)
		BleProtocol.POWER_MEASUREMENT:
			var m := BleProtocol.parse_power_measurement(bytes)
			if m.is_empty():
				return
			if not _bike_data.has("power"):
				_store("power", m.power)
			if not _bike_data.has("cadence"):
				_on_crank(m)
		BleProtocol.SPEED_CADENCE_MEASUREMENT:
			var m := BleProtocol.parse_speed_cadence(bytes)
			_on_crank(m)
			var only: bool = m.get("speed_only", speed_only) and _last_crank.is_empty()
			if only != speed_only:
				speed_only = only
				state_changed.emit()
		BleProtocol.HR_MEASUREMENT:
			_store("hr", BleProtocol.parse_heart_rate(bytes))
		BleProtocol.CONTROL_POINT:
			_on_response(BleProtocol.parse_control_response(bytes))
		BleProtocol.FITNESS_MACHINE_STATUS:
			_on_status(BleProtocol.parse_machine_status(bytes))
		ObcButtons.STATE:
			var looked := _buttons.look
			var action := _buttons.read(bytes, last_data_at - connected_at < ObcButtons.SETTLE_SECONDS)
			var menu := _buttons.menu  # first: a press can open a dialog, where the same press must not act again
			if _buttons.look != looked:
				look_changed.emit(_buttons.look)
			if menu:
				menu_pressed.emit(menu)
			if action:
				pressed.emit(action)


func _store_bike_data(data: Dictionary) -> void:
	_bike_data.merge(data)
	for key in data:
		_store(key, data[key])


## Keeps a reading and when it came; a power glitch is dropped.
func _store(key: String, value: Variant) -> void:
	if key == "power" and (value < 0 or value > MAX_POWER_W):
		return
	values[key] = value
	_seen[key] = last_data_at


## Cadence from a packet's crank counters. Repeated counters keep it fresh, then bring it to 0.
func _on_crank(m: Dictionary) -> void:
	if not m.has("crank_revs"):
		return
	var cadence = BleProtocol.crank_cadence(_last_crank, m)
	if m.crank_time != _last_crank.get("crank_time"):
		_crank_at = last_data_at
	elif last_data_at - _crank_at >= CRANK_STOP_SECONDS:
		cadence = 0.0
	_last_crank = m
	if cadence == null:
		cadence = values.get("cadence")
	if cadence != null:
		_store("cadence", cadence)


func on_disconnected() -> void:
	state = "disconnected"
	values = {}
	calibrating = false
	if _buttons and _buttons.look:
		look_changed.emit(0.0)
	state_changed.emit()


func set_erg(watts: int) -> void:
	if _fec:
		_wind_page = PackedByteArray()
		_waiting.erase(0x32)
		_waiting.erase(0x33)
		_set_mode_page(BleProtocol.fec_target_power(watts))
		return
	_command(BleProtocol.target_power(watts))


func set_simulation(grade_pct: float, wind_mps: float) -> void:
	if _fec:
		_waiting.erase(0x31)
		var wind_page := BleProtocol.fec_wind(wind_mps)
		if wind_page != _wind_page:
			_wind_page = wind_page
			_waiting[0x32] = wind_page
		_set_mode_page(BleProtocol.fec_track(grade_pct))
		return
	_command(BleProtocol.simulation(grade_pct, wind_mps))


func _set_mode_page(page: PackedByteArray) -> void:
	_mode_page = page
	_waiting[page[0]] = page


func is_held() -> bool:
	return _control == "held"


## Asks for a spin-down; progress arrives through calibration_changed.
func calibrate() -> void:
	calibrating = true
	_calibration_at = -1.0
	_calibration_wait = CALIBRATION_REPLY_SECONDS
	_set_calibration("")
	_command(BleProtocol.spin_down())


## Called every frame with the service clock: ends a calibration the trainer stopped answering, and
## asks for control again while another app holds the trainer. Sends what waits for a Tacx FE-C trainer.
func tick(now: float) -> void:
	if _fec:
		_tick_fec(now)
		return
	if calibrating:
		if _calibration_at < 0.0:
			_calibration_at = now
		elif now - _calibration_at >= _calibration_wait:
			var text := tr("Calibration stopped: the trainer didn't answer. Try again.")
			_end_calibration(text)
			failed.emit(text)
	if _control != "held":
		return
	if _held_at < 0.0:
		_held_at = now
	elif now - _held_at >= HELD_RETRY_SECONDS:
		_held_at = now
		_write(BleProtocol.request_control())


## One message at a time, in the order asked for; with none waiting, the target or grade again.
func _tick_fec(now: float) -> void:
	if state != "connected":
		return
	if mass_kg != _told_kg or (_weight_wanted and now - _told_at >= FEC_WEIGHT_SECONDS):
		_told_kg = mass_kg
		_told_at = now
		_waiting[0x37] = BleProtocol.fec_weight(mass_kg)
	if _waiting.is_empty() and not _mode_page.is_empty() and now - _fec_sent_at >= FEC_REPEAT_SECONDS:
		_waiting[_mode_page[0]] = _mode_page
	if _waiting.is_empty() or now - _fec_sent_at < FEC_GAP_SECONDS:
		return
	var number: int = _waiting.keys()[0]
	_fec_sent_at = now
	_backend.write(id, BleProtocol.TACX_FEC, BleProtocol.TACX_FEC_CONTROL, BleProtocol.fec_message(_waiting[number]))
	_waiting.erase(number)


func _command(bytes: PackedByteArray) -> void:
	if not controllable:
		return
	if _control == "granted":
		_write(bytes)
	else:
		_pending = bytes  # only the latest command matters once control arrives


func _on_response(response: Dictionary) -> void:
	if response.is_empty():
		return
	if response.op == BleProtocol.OP_SPIN_DOWN:
		_calibration_news()
		if response.success and response.params.size() >= 4:
			_set_calibration(tr("Speed up to %d–%d km/h") % [response.params.decode_u16(0) / 100.0, response.params.decode_u16(2) / 100.0])
		elif response.result == BleProtocol.RESULT_NOT_SUPPORTED:
			_end_calibration(tr("This trainer can't be calibrated from the app. Use its maker's app."))
		elif not response.success:
			_end_calibration(tr("Calibration failed. Try again."))
		return
	if not response.success:
		if response.op == BleProtocol.OP_REQUEST_CONTROL:
			_hold()
		else:
			if not _rejected.has(response.op):  # commands repeat every second: say it once
				failed.emit(tr("%s rejected a command (op 0x%02x).") % [display_name, response.op])
			_rejected[response.op] = true
		return
	_rejected.erase(response.op)
	if response.op == BleProtocol.OP_REQUEST_CONTROL:
		if _control == "held":
			message.emit(tr("ERG is back: %s is yours again.") % display_name)
		_control = "granted"
		state_changed.emit()
		_write(BleProtocol.start())
		if not _pending.is_empty():
			_write(_pending)
			_pending = PackedByteArray()


func _on_status(status: Dictionary) -> void:
	match status.get("op"):
		BleProtocol.STATUS_CONTROL_LOST:
			_hold()
		BleProtocol.STATUS_SPIN_DOWN:
			_calibration_news()
			match status.value:
				2: _end_calibration(tr("Calibration done"))
				3: _end_calibration(tr("Calibration failed. Try again."))
				4: _set_calibration(tr("Stop pedalling"))


## Another app holds control: live data keeps flowing, the latest command waits in _pending.
func _hold() -> void:
	if _control == "held":
		_held_at = -1.0
		return  # a refused retry: the user already knows
	_control = "held"
	_held_at = -1.0
	failed.emit(tr(HELD_TEXT))
	state_changed.emit()


## The trainer answered: it now has the longer limit until its next sign of life.
func _calibration_news() -> void:
	_calibration_at = -1.0
	_calibration_wait = CALIBRATION_NEWS_SECONDS


func _set_calibration(text: String) -> void:
	calibration = text
	calibration_changed.emit(text)


func _end_calibration(text: String) -> void:
	calibrating = false
	_set_calibration(text)


func _write(bytes: PackedByteArray) -> void:
	_backend.write(id, BleProtocol.FTMS, BleProtocol.CONTROL_POINT, bytes)
