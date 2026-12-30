class_name TrainerService
extends Node
## The trainer, sensors and ride controller in use, the control mode, virtual gears,
## and the live values, merged from those devices, pushed to the recorder.

signal devices_changed
signal found_changed
signal message(text: String, kind: String)  # a Notify kind: ok, warn or error
## A newly pressed button of a ride controller or smart bike: harder, easier, pause, resume, lap, camera, erg, skip,
## extend or one of ObcButtons.ACTIONS, some with a value ("gear:12").
signal control_pressed(action: String)
## A Zwift controller's button let go (BleDevice.released).
signal control_released(action: String)
## An OpenBikeControl button for the menus (ObcButtons.MENU), only while not riding.
signal menu_pressed(what: String)
## The rider looks to the side during a ride: -1 (left) to 1 (right).
signal look_changed(amount: float)

enum Mode { ERG, SIMULATION }

const GEARS := 24
## Limits of the grade sent for a virtual gear: trainers ignore or misbehave beyond these.
const MIN_GEAR_GRADE := -25.0
const MAX_GEAR_GRADE := 40.0
## Below this cadence and power the rider is not pedalling: the watts are the flywheel spinning down.
const COAST_RPM := 10.0
const COAST_WATTS := 40.0
const COAST_WATTS_NO_CADENCE := 5.0
## The target of a free ride's ERG: its limits and the step of harder and easier.
const MIN_FREE_ERG := 50
const MAX_FREE_ERG := 1000
const FREE_ERG_STEP := 10
## Seconds for the uphill grade to come back once the rider pedals again.
const FREEWHEEL_RAMP := 2.0
const WHEEL_M := 2.105  # 700x28c circumference
## The variable holding each slot's device.
const SLOTS := {"trainer": "trainer", "power": "power_meter", "hr": "heart_rate", "cadence": "cadence_sensor",
	"controller": "controller"}
## What each scan kind must expose, in the order a device's slot is chosen, and what to call a device that doesn't.
const WANTED := {"trainer": [BleProtocol.FTMS, BleProtocol.TACX_FEC], "power": [BleProtocol.CYCLING_POWER],
	"hr": [BleProtocol.HEART_RATE], "cadence": [BleProtocol.SPEED_CADENCE],
	"controller": [ObcButtons.SERVICE, ZwiftController.SERVICE, ZwiftController.RIDE_SERVICE]}
## Where each live reading comes from: the first slot that still sends it.
const SOURCES := {"power": ["power", "trainer"], "cadence": ["cadence", "power", "trainer"], "speed": ["trainer"],
	"hr": ["hr", "trainer"]}
## A reading not sent for this long counts as absent.
const QUIET_SECONDS := 3.0
## Seconds between reconnection attempts after a drop; the last one repeats.
const RECONNECT_DELAYS := [2, 4, 8, 16, 30]
## A trainer that drops this soon after connecting comes back without its buttons: one that leaves their setup
## unanswered is dropped by the backend (after up to 30 s on Android), and would be each time.
const BUTTON_TRIAL_SECONDS := 40.0
## A failure this soon after a vibration is its answer: the longest a write waits for one, and a second.
const VIBRATION_REPLY_SECONDS := 6.0
const KIND_NAMES := {"trainer": "trainer or power meter", "power": "trainer or power meter", "hr": "heart rate strap",
	"cadence": "speed or cadence sensor", "controller": "ride controller"}
## A search stops by itself after this long.
const SEARCH_SECONDS := 30.0
## Each reconnection attempt also listens this long: Linux forgets an unpaired device soon after it drops.
const LISTEN_SECONDS := 15.0
## The real gear is measured over this many readings in a row that agree within this factor, above this cadence.
const MEASURE_READINGS := 10
const MEASURE_SPREAD := 1.08
const MEASURE_RPM := 50.0

var devices_path := "user://devices.json"
var settings_path := "user://settings.json"
var backend: BleBackend
var recorder: RideRecorder
var trainer = null  # SimulatedTrainer or BleDevice
var power_meter: BleDevice
var heart_rate: BleDevice
var cadence_sensor: BleDevice
var controller: BleDevice
var found := {}  # id -> {name, kind, rssi, order, connecting}, for backends that list scan results
var remembered := {}  # kind -> {id, name}
var grade_difficulty := 0.75
## The rider plus bike weight the trainer assumes in simulation; 0 = unset (40-150 kg).
var trainer_mass_kg := 0.0
## Steepest road the trainer feels (5-20 %); a hard virtual gear can go beyond.
var max_grade := BleProtocol.DEFAULT_MAX_GRADE
## The gear the bike stays in on the trainer, in teeth: virtual gears are felt relative to it.
var real_chainring := 50
var real_cog := 17
## Trainer scans list every named device, not only those advertising a trainer or power service.
var show_all_devices := false
## A listing scan is running: the devices screen shows the found list even when empty.
var scanning := false
## A search for every kind has run since the screen opened: an empty list then means nothing was found.
var searched := false
var rider_mass_kg := 84.0
## The chosen bike's weight (BikeCatalog.weight), set when a ride loads the rider's look.
var bike_kg := 9.0
var mode := Mode.SIMULATION
var erg_watts := 150
## ERG was turned on in a free ride (hold_power): harder and easier step the target, and it lets go when not recording.
var free_erg := false
var road_grade := 0.0
var road_speed := 0.0  # the ride's speed (m/s)
var wind := 0.0
## Gears drive the trainer whenever it takes commands and ERG is off; on by default, the Devices switch turns it off.
var virtual_shifting := true
var gear := start_gear()
## A ride screen is open with no dialog over it (it sets this): buttons act on the ride, else on the menus.
var riding := false:
	set(value):
		riding = value
		if not value:
			look_changed.emit(0.0)
var clock := func() -> float: return Time.get_ticks_msec() / 1000.0
var _scan_kind := "trainer"
var _search_until := INF
var _listen_until := -INF  # a scan for dropped devices runs until then, unseen by the rider
var _seen := 0  # devices found in this scan, the order's tie-break
var _devices := {}  # id -> BleDevice
var _reconnect := {}  # id -> {kind, name, attempt, next_at} for devices that dropped
var _vibrated_at := -INF
var _no_vibration := {}  # ids of controllers that dropped after a vibration
var _pedal_since := -1.0
var _pedalling_since := -1.0  # -1 while coasting
var _ratios := []  # the last wheel turns per crank turn the trainer reported
var _measured := false  # the real gear was measured since the trainer connected
var _shifted := false  # a shift not sent yet
var _sent_share := 0.0  # the freewheel share in the last simulation command
var _last_sent := {}
var _last_send_time := -INF


func _ready() -> void:
	if backend == null:
		backend = platform_backend()
	if backend:
		attach_backend(backend)
	recorder = get_node_or_null("/root/Recorder")
	load_settings()
	_start_connecting.call_deferred()


## Only a real app start: -s test and capture scripts run no main scene and must not touch the rider's devices.
func _start_connecting() -> void:
	if get_tree().current_scene != null:
		connect_remembered()


## Tries every remembered device through the calm reconnection loop, paired in the system or not, with one
## search so the system learns those it hasn't seen yet. The web's chooser needs a click, so it waits for one.
func connect_remembered() -> void:
	if backend == null or backend.picks_device:
		return
	for kind in remembered:
		var id = remembered[kind].get("id")
		if id is String and id != "" and not _devices.has(id):
			_reconnect[id] = {"kind": kind, "name": remembered[kind].get("name", "Bluetooth device"), "attempt": 0,
				"next_at": clock.call(), "startup": true}
	if not _reconnect.is_empty():
		search()


## The device in a slot, or null.
func device(kind: String) -> Variant:
	return get(SLOTS[kind])


## A slot's state for Home: "connected", "disconnected" (dropped), "connecting" (a remembered device is tried while a
## search runs: the quiet retries after it never end, so they don't count) or "missing".
func slot_status(kind: String) -> String:
	var current = device(kind)
	if current != null:
		return current.state
	if scanning and _reconnect.values().any(func(r): return r.kind == kind):
		return "connecting"
	return "missing"


## What the rider rides on: the trainer, else the power meter.
func main_device() -> Variant:
	return trainer if trainer != null else power_meter


## The Bluetooth backend for this platform, or null when there is none yet.
static func platform_backend() -> BleBackend:
	if OS.has_feature("web"):
		return WebBleBackend.new()
	if OS.has_feature("android"):
		return AndroidBleBackend.new() if AndroidBleBackend.plugin_loaded() else null
	if NativeBleBackend.library_loaded():
		return NativeBleBackend.new()
	return null


func attach_backend(b: BleBackend) -> void:
	backend = b
	if not b.is_inside_tree():
		add_child(b)
	b.device_found.connect(_on_found)
	b.connected.connect(_on_connected)
	b.disconnected.connect(_on_disconnected)
	b.notified.connect(_on_notified)
	b.failed.connect(_on_failed)
	b.availability_changed.connect(devices_changed.emit)


func bluetooth_available() -> bool:
	return backend != null and backend.is_available()


func load_settings() -> void:
	grade_difficulty = 0.75  # defaults first: a profile switch reloads from a file that may not exist yet
	virtual_shifting = true
	trainer_mass_kg = 0.0
	max_grade = BleProtocol.DEFAULT_MAX_GRADE
	real_chainring = 50
	real_cog = 17
	show_all_devices = false
	var settings = JsonFile.read(settings_path)
	if settings is Dictionary and (settings.get("grade_difficulty") is float):
		grade_difficulty = clampf(settings.grade_difficulty, 0.0, 1.0)
	# "gears", not the old "virtual_shifting": older builds saved false there by default.
	if settings is Dictionary and (settings.get("gears") is bool):
		virtual_shifting = settings.gears
	if settings is Dictionary and (settings.get("trainer_mass_kg") is float):
		trainer_mass_kg = _trainer_mass(settings.trainer_mass_kg)
	if settings is Dictionary and (settings.get("max_grade") is float):
		max_grade = clampf(settings.max_grade, 5.0, BleProtocol.MAX_TRAINER_GRADE)
	if settings is Dictionary and (settings.get("show_all_devices") is bool):
		show_all_devices = settings.show_all_devices
	if settings is Dictionary and (settings.get("real_chainring") is float):
		real_chainring = clampi(int(settings.real_chainring), 20, 60)
	if settings is Dictionary and (settings.get("real_cog") is float):
		real_cog = clampi(int(settings.real_cog), 9, 40)
	gear = start_gear()
	var devices = JsonFile.read(devices_path)
	remembered = devices if devices is Dictionary else {}


func set_grade_difficulty(value: float) -> void:
	grade_difficulty = clampf(value, 0.0, 1.0)
	_save_settings()


func set_virtual_shifting(on: bool) -> void:
	virtual_shifting = on
	_save_settings()


func set_real_gear(chainring: int, cog: int) -> void:
	real_chainring = clampi(chainring, 20, 60)
	real_cog = clampi(cog, 9, 40)
	gear = start_gear()
	_save_settings()


## Below 40 kg means unset (the slider's "Off" step).
func set_trainer_mass(kg: float) -> void:
	trainer_mass_kg = _trainer_mass(kg)
	_save_settings()


static func _trainer_mass(kg: float) -> float:
	return 0.0 if kg < 40.0 else minf(kg, 150.0)


func set_max_grade(value: float) -> void:
	max_grade = clampf(value, 5.0, BleProtocol.MAX_TRAINER_GRADE)
	_save_settings()


func set_show_all_devices(on: bool) -> void:
	show_all_devices = on
	_save_settings()


func _save_settings() -> void:
	JsonFile.write(settings_path, {"grade_difficulty": grade_difficulty, "gears": virtual_shifting,
		"trainer_mass_kg": trainer_mass_kg, "max_grade": max_grade, "show_all_devices": show_all_devices,
		"real_chainring": real_chainring, "real_cog": real_cog})
	_apply_mode(true)


## Virtual gears drive the trainer: switch on, ERG off (simulation) and a connected controllable trainer.
func gears_active() -> bool:
	return gears_off_reason() == ""


## A trainer that takes commands is connected: the hardware virtual shifting needs (a Zwift Cog can't be detected).
func controllable() -> bool:
	return trainer != null and trainer.controllable and trainer.state == "connected"


## Why gears are not in use, for the debug view; "" while they are.
func gears_off_reason() -> String:
	if not controllable():
		return "no controllable trainer"
	if mode == Mode.ERG:
		return "ERG on"
	if not virtual_shifting:
		return "switch off"
	return ""


func shift(direction: int) -> void:
	var before := gear
	gear = clampi(gear + direction, 1, GEARS)
	if direction and gear == before:
		vibrate(ObcButtons.WARNING)
	_shifted = true
	_apply_mode(false)


## Ratio of virtual gear g (1..24): 0.75 to 5.49 in even percentage steps.
static func gear_ratio(g: int) -> float:
	return 0.75 * pow(5.49 / 0.75, (g - 1) / float(GEARS - 1))


## Asks an OpenBikeControl controller to vibrate, with the pattern's own length and strength.
func vibrate(pattern: int) -> void:
	if controller == null or not controller.can_vibrate or controller.state != "connected":
		return
	_vibrated_at = clock.call()
	backend.write(controller.id, ObcButtons.SERVICE, ObcButtons.VIBRATION, PackedByteArray([0x03, pattern, 0, 0]))


## Sets the cog from the trainer's own speed and cadence once they agree. A wrong real gear leaves no gears to shift to.
## The virtual gear moves along, so the resistance stays the same.
## shortcut: trusts the trainer's speed to be its wheel's, exclude trainers that report a simulated speed if one turns up.
func _measure_real_gear() -> void:
	var now: float = clock.call()
	var speed = trainer.reading("speed", now)
	var cadence = trainer.reading("cadence", now)
	if _measured or speed == null or cadence == null or cadence < MEASURE_RPM:
		_ratios.clear()
		return
	_ratios.append(speed / (cadence / 60.0 * WHEEL_M))
	if _ratios.size() > MEASURE_READINGS:
		_ratios.pop_front()
	if _ratios.size() < MEASURE_READINGS or _ratios.min() < 1.0 or _ratios.max() > _ratios.min() * MEASURE_SPREAD:
		return
	_measured = true
	var ratio: float = _ratios.reduce(func(a, b): return a + b) / _ratios.size()
	if absf(ratio / real_ratio() - 1.0) < 0.1:
		return  # the setting is right, to about a tooth
	var before := start_gear()
	real_cog = clampi(roundi(real_chainring / ratio), 9, 40)
	gear = clampi(gear + start_gear() - before, 1, GEARS)
	_save_settings()
	devices_changed.emit()


func real_ratio() -> float:
	return real_chainring / float(real_cog)


## The virtual gear closest to the real one, where the trainer feels like the plain road.
func start_gear() -> int:
	var best := 1
	for g in range(2, GEARS + 1):
		if absf(log(gear_ratio(g) / real_ratio())) < absf(log(gear_ratio(best) / real_ratio())):
			best = g
	return best


## Grade (%) that makes the trainer feel like gear g at road speed (m/s). In a gear k times the real one the
## flywheel turns at speed / k and must push back with k times the road's force, where the trainer's own force is
## m·g·(grade + crr) + cw·v² at its flywheel speed.
static func gear_grade(g: int, real: float, speed: float, mass_kg: float, grade_pct: float) -> float:
	var k := gear_ratio(g) / real
	var wheel_speed := speed / k
	var air := BleProtocol.CW * (k * speed * speed - wheel_speed * wheel_speed) / (mass_kg * RidePhysics.GRAVITY)
	var grade := k * (grade_pct / 100.0 + RidePhysics.CRR) + air - RidePhysics.CRR
	return clampf(grade * 100.0, MIN_GEAR_GRADE, MAX_GEAR_GRADE)


## Power the road needs at the speed this cadence gives in gear g (the simulated trainer and the demo).
static func gear_watts(g: int, cadence: float, mass_kg: float, grade_pct: float) -> int:
	var speed := cadence / 60.0 * gear_ratio(g) * WHEEL_M
	return maxi(roundi(RidePhysics.resistance_power(speed, mass_kg, grade_pct)), 0)


func use_simulated() -> void:
	for kind in ["trainer", "power"]:
		_drop(device(kind))
		_cancel_retries(kind)
	power_meter = null
	var sim := SimulatedTrainer.new()
	add_child(sim)
	trainer = sim
	_apply_mode(true)
	devices_changed.emit()


## Scans for one slot (Reconnect) or "any" (Search); a remembered device of that slot connects by itself.
func scan(kind: String) -> void:
	_scan_kind = kind
	_listen_until = -INF
	found.clear()
	_seen = 0
	scanning = not backend.picks_device
	backend.scan(kind, show_all_devices and kind in ["trainer", "power", "any"])
	found_changed.emit()


## Looks for every kind at once for SEARCH_SECONDS; the rider picks from the list.
func search() -> void:
	searched = true
	_search_until = clock.call() + SEARCH_SECONDS
	scan("any")


func stop_search() -> void:
	_listen_until = -INF
	backend.stop_scan()
	scanning = false
	found_changed.emit()


func connect_found(id: String) -> void:
	_listen_until = -INF
	backend.stop_scan()
	scanning = false
	if found.has(id):
		found[id].connecting = true
	if _reconnect.has(id):  # its own retry waits, or the device would be connected twice
		_reconnect[id].next_at = clock.call() + RECONNECT_DELAYS[-1]
	backend.connect_device(id)
	found_changed.emit()


## The slot a device's services fit: trainer first, so a trainer that also sends heart rate stays a trainer.
static func kind_for(services: PackedStringArray) -> String:
	for kind in WANTED:
		if WANTED[kind].any(func(s): return s in services):
			return kind
	return "unknown"


## Signal bars (1-4) for a signal in dBm; 0 means unknown and hides them.
static func signal_bars(rssi: int) -> int:
	if rssi == 0:
		return 0
	return 4 if rssi >= -60 else 3 if rssi >= -70 else 2 if rssi >= -80 else 1


## Found ids, remembered devices first, then strongest signal; a row never moves once listed.
func found_ids() -> Array:
	var ids := found.keys()
	ids.sort_custom(func(a, b): return found[a].order < found[b].order)
	return ids


func disconnect_kind(kind: String) -> void:
	scanning = false
	found_changed.emit()
	_cancel_retries(kind)
	_drop(device(kind))
	set(SLOTS[kind], null)
	devices_changed.emit()


func set_mode(value: Mode) -> void:
	mode = value
	free_erg = false
	_apply_mode(true)


## A free ride's first ERG target: the mean of the last 30 power samples, or 60 % of FTP with too little to go on.
static func free_erg_start(recent: Array, ftp: int) -> int:
	var watts := recent.slice(-30).filter(func(p): return p != null)
	var mean: float = watts.reduce(func(a, b): return a + b, 0.0) / maxi(watts.size(), 1)
	if watts.size() < 10 or mean < MIN_FREE_ERG:
		mean = ftp * 0.6
	return clampi(snappedi(mean, FREE_ERG_STEP), MIN_FREE_ERG, MAX_FREE_ERG)


## Turns ERG on in a free ride, easing in near what the rider has been doing.
func hold_power(recent: Array, ftp: int) -> void:
	erg_watts = free_erg_start(recent, ftp)
	_pedal_since = -1.0
	mode = Mode.ERG
	free_erg = true
	_apply_mode(true)


## Back to the road after hold_power; an uphill grade eases in as after a coast.
func release_power() -> void:
	_pedalling_since = clock.call()
	set_mode(Mode.SIMULATION)


## Not forced: a held key repeats, and only its last target needs to reach the trainer.
func step_erg(direction: int) -> void:
	erg_watts = clampi(erg_watts + FREE_ERG_STEP * direction, MIN_FREE_ERG, MAX_FREE_ERG)
	_apply_mode(false)


func set_erg(watts: int) -> void:
	erg_watts = clampi(watts, 0, 2000)
	_apply_mode(true)


## Called every frame of a ride, which also keeps the simulation command repeating.
func set_road_grade(grade_pct: float, speed := 0.0, wind_mps := 0.0) -> void:
	road_grade = grade_pct
	road_speed = speed
	wind = wind_mps
	_apply_mode(false, true)


## True when the trainer or power meter has sent power before but none of them does now.
func is_quiet() -> bool:
	return [trainer, power_meter].any(func(d): return d is BleDevice and d.has_sent("power")) and live_values().power == null


## Each reading from the first of its SOURCES that still sends it; speed falls back to the flat-road model.
func live_values() -> Dictionary:
	var now: float = clock.call()
	var v := {}
	for key in SOURCES:
		v[key] = null
		for kind in SOURCES[key]:
			var source = device(kind)
			if source == null or (kind == "cadence" and trainer is SimulatedTrainer):  # its own cadence makes its power
				continue
			v[key] = source.reading(key, now) if source is BleDevice else source.values.get(key)
			if v[key] != null:
				break
	if v.power != null and v.speed == null:
		v.speed = RidePhysics.steady_speed(maxf(v.power, 0.0), rider_mass_kg)
	return v


func _process(_delta: float) -> void:
	var profile := get_node_or_null("/root/Profile") if is_inside_tree() else null
	if profile:
		rider_mass_kg = profile.data.weight_kg + bike_kg
	if trainer is BleDevice:
		trainer.mass_kg = trainer_mass_kg if trainer_mass_kg > 0.0 else rider_mass_kg  # as mass_ratio assumes
		trainer.tick(clock.call())
	if controller:
		controller.tick(clock.call())
	_apply_mode(false)
	_retry_dropped()
	if scanning and _scan_kind == "any" and clock.call() >= _search_until:
		stop_search()
	if recorder and main_device() != null:
		recorder.set_values(live_values())


## One connection attempt at a time per dropped device, waiting longer after each failure.
func _retry_dropped() -> void:
	var now: float = clock.call()
	if _listen_until > -INF and (_reconnect.is_empty() or now >= _listen_until):
		_listen_until = -INF
		backend.stop_scan()
	if not scanning and not backend.picks_device and _listen_until == -INF and _reconnect.values().any(func(r): return now >= r.next_at):
		_listen_until = now + LISTEN_SECONDS
		backend.scan("any")  # before the attempts: they need the device seen again
	for id in _reconnect:
		var r: Dictionary = _reconnect[id]
		if now >= r.next_at:
			backend.connect_device(id)
			r.attempt += 1
			r.next_at = now + RECONNECT_DELAYS[mini(r.attempt, RECONNECT_DELAYS.size() - 1)]


func _on_notified(id: String, characteristic: String, bytes: PackedByteArray) -> void:
	if _devices.has(id):
		_devices[id].last_data_at = clock.call()
		_devices[id].on_notified(characteristic, bytes)
		if trainer == _devices[id] and characteristic in [BleProtocol.INDOOR_BIKE_DATA, BleProtocol.TACX_FEC_DATA]:
			_measure_real_gear()


func _on_found(id: String, device_name: String, rssi := 0, services := PackedStringArray()) -> void:
	if not _reconnect.has(id) and ObcButtons.SERVICE in services:
		_adopt_new_address(id, device_name)
	if _reconnect.has(id):
		_reconnect[id].next_at = clock.call()  # it is back: no need to wait
	if _listen_until > -INF:
		return
	if _devices.has(id) or found.has(id):
		return
	var known := remembered.values().any(func(r): return r.get("id") == id)
	# Rank fixed on first sight (rssi 0 is unknown, ranked weakest), then arrival order.
	var rank := (0 if known else 1000) + (-rssi if rssi < 0 else 200)
	_seen += 1
	found[id] = {"name": device_name, "kind": kind_for(services), "rssi": rssi, "order": rank * 1000 + _seen, "connecting": false}
	if backend.picks_device or remembered.get(_scan_kind, {}).get("id") == id:
		connect_found(id)
	else:
		found_changed.emit()


## A phone used as a controller changes its Bluetooth address every few minutes: the lost one is known by its name.
func _adopt_new_address(id: String, device_name: String) -> void:
	for old in _reconnect:
		var r: Dictionary = _reconnect[old]
		if r.kind == "controller" and r.name == device_name and device_name != "Bluetooth device":
			_reconnect.erase(old)
			_reconnect[id] = r
			return


func _on_connected(id: String, services: PackedStringArray) -> void:
	var current: BleDevice = _devices.get(id)
	if current != null and current.state == "connected":
		return  # a retry that overlapped the rider's own connection: replacing the device would drop its link
	var again: Dictionary = _reconnect.get(id, {})
	_reconnect.erase(id)
	var kind: String = again.get("kind", _scan_kind)
	var device_name: String = again.get("name", found.get(id, {}).get("name", "Bluetooth device"))
	if found.has(id):
		found.erase(id)
		found_changed.emit()
	if again.get("skip_buttons", false):
		services = PackedStringArray(Array(services).filter(func(s): return s != ObcButtons.SERVICE))
	var fit := kind_for(services)
	# Some trainers advertise only Cycling Power, and older versions remembered a power meter as the trainer.
	# A smart bike with buttons can be listed as a controller.
	if kind == "any" or (kind in ["trainer", "power"] and fit in ["trainer", "power"]) \
			or (kind == "controller" and fit == "trainer" and ObcButtons.SERVICE in services):
		kind = fit
		if kind == "unknown":
			message.emit(tr("%s is not a trainer, sensor or controller.") % tr(device_name), "error")
			backend.disconnect_device(id)
			return
		var old = get(SLOTS[kind])
		if old != null and not (old is BleDevice and old.id == id):
			disconnect_kind(kind)  # the picked device replaces the slot's old one
	elif not WANTED[kind].any(func(s): return s in services):
		message.emit(tr("%s is not a %s.") % [tr(device_name), tr(KIND_NAMES[kind])], "error")
		backend.disconnect_device(id)
		return
	var device: BleDevice
	if kind == "controller" and not ObcButtons.SERVICE in services:
		device = ZwiftController.new(backend, id, device_name, services)
	else:
		device = BleDevice.new(backend, id, device_name, services)
	device.connected_at = clock.call()
	device.pressed.connect(control_pressed.emit)
	device.released.connect(control_released.emit)
	device.menu_pressed.connect(func(what): if not riding: menu_pressed.emit(what))
	device.look_changed.connect(func(amount): if riding or not amount: look_changed.emit(amount))
	if kind == "controller":
		_vibrated_at = -INF
		device.can_vibrate = device.can_vibrate and not _no_vibration.has(id)
	device.failed.connect(func(text): message.emit(text, "error"))
	device.message.connect(func(text): message.emit(text, "ok"))  # only good news: ERG is back
	device.calibration_changed.connect(func(_text): if not device.calibrating: _apply_mode(true))  # resume the mode
	_drop(get(SLOTS[kind]))  # the old device first: on a reconnection it has the same id
	set(SLOTS[kind], device)
	if kind == "trainer":
		_pedal_since = -1.0  # ERG eases in again
		_measured = false
	elif kind == "power" and trainer is SimulatedTrainer:
		_drop(trainer)
		trainer = null
	_devices[id] = device
	_cancel_retries(kind)  # a late start-up attempt must not replace the device now in the slot
	remembered[kind] = {"id": id, "name": device_name}
	if kind == "power" and remembered.get("trainer") == remembered.power:  # saved there by an older version
		remembered.erase("trainer")
	JsonFile.write(devices_path, remembered)
	_apply_mode(true)
	if again and not again.get("startup", false):
		message.emit(tr("%s reconnected.") % tr(device_name), "ok")
	devices_changed.emit()


func _on_failed(id: String, text: String) -> void:
	if found.has(id) and found[id].connecting:
		found[id].connecting = false
		found_changed.emit()
	if controller != null and controller.id == id and clock.call() - _vibrated_at < VIBRATION_REPLY_SECONDS:
		controller.can_vibrate = false
		return  # it can't vibrate: nothing the rider needs to know
	if not _reconnect.has(id) and not (id == "" and _listen_until > -INF):  # retries fail quietly
		message.emit(text, "error")


func _on_disconnected(id: String) -> void:
	var device: BleDevice = _devices.get(id)
	if device == null or device.state == "disconnected":
		return
	device.on_disconnected()
	if device == controller and clock.call() - _vibrated_at < BUTTON_TRIAL_SECONDS:
		_no_vibration[id] = true
	var kind: String = SLOTS.keys().filter(func(k): return get(SLOTS[k]) == device)[0]
	_reconnect[id] = {"kind": kind, "name": device.display_name, "attempt": 0, "next_at": clock.call() + RECONNECT_DELAYS[0],
		"skip_buttons": kind == "trainer" and clock.call() - device.connected_at < BUTTON_TRIAL_SECONDS}
	message.emit(tr("%s disconnected.") % tr(device.display_name), "warn")
	devices_changed.emit()


func _cancel_retries(kind: String) -> void:
	for id in _reconnect.keys():
		if _reconnect[id].kind == kind:
			_reconnect.erase(id)


func _drop(device) -> void:
	if device is SimulatedTrainer:
		device.queue_free()
	elif device is BleDevice:
		_devices.erase(device.id)
		_reconnect.erase(device.id)
		if device.state == "connected":
			device.state = "disconnected"
			backend.disconnect_device(device.id)


func _is_coasting() -> bool:
	var v := live_values()
	var power: float = v.power if v.power != null else 0.0
	if v.cadence == null:
		return power < COAST_WATTS_NO_CADENCE
	return v.cadence < COAST_RPM and power < COAST_WATTS


## resend repeats an unchanged simulation command once a second.
func _apply_mode(force: bool, resend := false) -> void:
	if trainer == null or not trainer.controllable or trainer.state != "connected" \
			or (trainer is BleDevice and trainer.calibrating):
		return
	if _is_coasting():
		_pedalling_since = -1.0
	elif _pedalling_since < 0.0:
		_pedalling_since = clock.call()
	match mode:
		Mode.ERG:
			if free_erg and recorder != null and recorder.state != RideRecorder.State.RECORDING:
				_pedal_since = -1.0  # eases in again once the ride goes on
				_send("sim", 0.0, force)
				return
			var cadence = live_values().cadence
			if cadence == null and not free_erg:
				pass  # a sensor that dies must not halve the target
			elif _is_coasting() if cadence == null else cadence < 20:
				_pedal_since = -1.0
			elif _pedal_since < 0.0:
				_pedal_since = clock.call()
			var factor := BleProtocol.erg_ramp_factor(clock.call() - _pedal_since) if _pedal_since >= 0.0 else 0.5
			_send("erg", roundi(erg_watts * factor), force)
		Mode.SIMULATION:
			var mass_ratio := rider_mass_kg / trainer_mass_kg if trainer_mass_kg > 0.0 else 1.0
			var grade := BleProtocol.trainer_grade(road_grade, grade_difficulty, max_grade, mass_ratio)
			if trainer is SimulatedTrainer:  # works out the gear itself, and no radio to spare
				trainer.gear = gear if virtual_shifting else start_gear()
				trainer.mass_kg = rider_mass_kg
				_send("sim", snappedf(grade, 0.01), true)
				return
			if virtual_shifting:
				# The speed this gear gives at the wheel's own: a shift is felt at once, not as the ride's speed catches up.
				var wheel = trainer.reading("speed", clock.call())
				var speed: float = road_speed if wheel == null else wheel * gear_ratio(gear) / real_ratio()
				# Per kilo of the mass the trainer assumes, as the trainer turns the grade back into force with that.
				grade = gear_grade(gear, real_ratio(), speed, trainer_mass_kg if trainer_mass_kg > 0.0 else rider_mass_kg, grade)
			# Freewheeling: no hill to push against, then it eases back in. Descents pass through.
			var share := clampf((clock.call() - _pedalling_since) / FREEWHEEL_RAMP, 0.0, 1.0) if _pedalling_since >= 0.0 else 0.0
			if grade > 0.0:
				grade *= share
			var gap := 0.25 if _shifted or share != _sent_share else 1.0
			if _send("sim", snappedf(grade, 0.01), force, gap, resend):
				_shifted = false
				_sent_share = share


## Sends a changed target at most every gap seconds so the trainer is not flooded; resend repeats an unchanged one.
## False when nothing was sent.
func _send(kind: String, value: Variant, force: bool, gap := 0.5, resend := false) -> bool:
	var now: float = clock.call()
	if not force and ((_last_sent.get(kind) == value and not resend) or now - _last_send_time < gap):
		return false
	_last_sent = {kind: value}
	_last_send_time = now
	match kind:
		"erg": trainer.set_erg(value)
		"sim": trainer.set_simulation(value, wind)
	return true
