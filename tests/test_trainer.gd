extends RefCounted

const DIR := "user://test/trainer"


## Records what the service sends; tests feed notifications and responses by hand.
class FakeBackend extends BleBackend:
	var writes := []
	var written_ids := []
	var written_to := []
	var subscriptions := []
	var disconnects := []

	func is_available() -> bool:
		return true

	func _subscribe(_id: String, _service: String, characteristic: String) -> void:
		subscriptions.append(characteristic)

	func _write(id: String, _service: String, characteristic: String, bytes: PackedByteArray) -> void:
		writes.append(bytes)
		written_to.append(characteristic)
		written_ids.append(id)

	func _disconnect_device(id: String) -> void:
		disconnects.append(id)

	var connects := []

	func _connect_device(id: String) -> void:
		connects.append(id)

	var scans := []

	func _scan(kind: String, all: bool) -> void:
		scans.append([kind, all])


func _bytes(values: Array) -> PackedByteArray:
	return PackedByteArray(values)


func _service(t, kind := "trainer") -> TrainerService:
	t.clean(DIR)
	var service := TrainerService.new()
	service.devices_path = DIR + "/devices.json"
	service.settings_path = DIR + "/settings.json"
	service.load_settings()
	var backend := FakeBackend.new()
	backend.picks_device = true
	service.attach_backend(backend)
	service.scan(kind)
	return service


func _granted(service: TrainerService) -> void:
	service.backend.device_found.emit("1", "KICKR")
	service.backend.connected.emit("1", PackedStringArray(["1826", "1818"]))
	service.backend.notified.emit("1", "2ad9", _bytes([0x80, 0x00, 0x01]))


func test_indoor_bike_data(t) -> void:
	# flags 0x0044: speed present (bit 0 clear), cadence (bit 2), power (bit 6)
	var v := BleProtocol.parse_indoor_bike_data(_bytes([0x44, 0x00, 0xA8, 0x0C, 0xB4, 0x00, 0xFA, 0x00]))
	t.check(is_equal_approx(v.speed, 9.0) and v.cadence == 90.0 and v.power == 250, "decoded %s" % v)
	t.check(BleProtocol.parse_indoor_bike_data(_bytes([0x44, 0x00, 0xA8])) == {}, "truncated packet decodes nothing")


func test_crank_cadence(t) -> void:
	var a := BleProtocol.parse_power_measurement(_bytes([0x20, 0x00, 0xC8, 0x00, 0x0A, 0x00, 0x00, 0x04]))
	var b := BleProtocol.parse_power_measurement(_bytes([0x20, 0x00, 0xC8, 0x00, 0x0C, 0x00, 0x55, 0x09]))
	t.check(a.power == 200, "power")
	t.check(absf(BleProtocol.crank_cadence(a, b) - 90.0) < 0.1, "2 revs over 1.333 s = 90 rpm, got %s" % BleProtocol.crank_cadence(a, b))
	t.check(BleProtocol.crank_cadence(b, b) == null, "no new crank event")


func test_heart_rate_formats(t) -> void:
	t.check(BleProtocol.parse_heart_rate(_bytes([0x00, 142])) == 142, "8-bit")
	t.check(BleProtocol.parse_heart_rate(_bytes([0x01, 0x2C, 0x01])) == 300, "16-bit")


func test_control_encoding(t) -> void:
	t.check(BleProtocol.target_power(225) == _bytes([0x05, 0xE1, 0x00]), "target power 225 W")
	t.check(BleProtocol.simulation(4.0) == _bytes([0x11, 0, 0, 0x90, 0x01, 40, 20]), "simulation 4 %")


func test_grade_scaling(t) -> void:
	t.check(BleProtocol.trainer_grade(8.0, 0.75) == 6.0, "8 % at default difficulty is 6 %")
	t.check(BleProtocol.trainer_grade(-8.0, 0.75) == -3.0, "-8 % is softened to -3 %")
	t.check(BleProtocol.trainer_grade(30.0, 1.0) == 15.0, "clamped to 15 %")
	t.check(BleProtocol.trainer_grade(-40.0, 1.0) == -15.0, "clamped to -15 %")
	t.check(is_equal_approx(BleProtocol.trainer_grade(6.0, 1.0, 20.0, 90.0 / 75.0), 7.2), "90 kg on a 75 kg trainer: 7.2 %")
	t.check(BleProtocol.trainer_grade(18.0, 1.0, 12.0) == 12.0, "capped at a 12 % max grade")


func test_spin_down_protocol(t) -> void:
	t.check(BleProtocol.spin_down() == _bytes([0x13, 0x01]), "spin-down start")
	var r := BleProtocol.parse_control_response(_bytes([0x80, 0x13, 0x01, 0x80, 0x0C, 0x10, 0x0E]))
	t.check(r.success and r.op == 0x13 and r.params.decode_u16(0) == 3200 and r.params.decode_u16(2) == 3600, "32.00-36.00 km/h, got %s" % [r])
	t.check(BleProtocol.parse_control_response(_bytes([0x80, 0x13, 0x02])).result == BleProtocol.RESULT_NOT_SUPPORTED, "not supported")
	for value in [1, 2, 3, 4]:
		t.check(BleProtocol.parse_machine_status(_bytes([0x14, value])) == {"op": 0x14, "value": value}, "spin-down status %d" % value)
	t.check(BleProtocol.parse_machine_status(_bytes([0xFF])).op == BleProtocol.STATUS_CONTROL_LOST, "control lost")


func test_physics(t) -> void:
	t.check(RidePhysics.steady_speed(0, 84) == 0.0, "no power, no speed on the flat")
	var v := RidePhysics.steady_speed(200, 84)
	t.check(v > 9.0 and v < 10.5, "200 W is about 33-37 km/h, got %.2f m/s" % v)
	t.check(RidePhysics.steady_speed(200, 84, 8.0) < v / 2.0, "much slower uphill")


func _key(keycode: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	return event


func test_simulated_trainer(t) -> void:
	var service := _service(t)
	service.use_simulated()
	var sim: SimulatedTrainer = service.trainer
	t.check(service.gears_active(), "gears in use on the simulated trainer")
	for i in 18:
		RideKeys.apply(1, service, func(_a): pass)  # gears win: shifts, cadence unchanged
	t.check(service.gear == 24 and sim.effort == 0, "harder shifts with gears in use")
	service.gear = 12
	for i in 18:
		sim.add_effort(SimulatedTrainer.EFFORT_STEP)
	service._apply_mode(true)
	var flat := TrainerService.gear_watts(12, 90, service.rider_mass_kg, 0.0)
	t.check(sim.values.cadence == 90 and sim.values.power == flat, "90 rpm in gear 12: the gear's power, got %s" % [sim.values])
	service.shift(1)
	t.check(sim.values.power > flat, "gear 13 gives more power")
	sim.add_effort(1000)
	t.check(sim.effort == 150, "cadence tops out at 150 rpm")
	sim.effort = 70
	sim.set_erg(200)  # direct: the service ramps ERG in over the first seconds
	t.check(sim.values.power == 200 and sim.values.cadence == 70, "ERG reports the target at any cadence")
	service.free()


## Every ride key has a HUD button: − + for the simulated effort and for the trainer-side pair (gear, intensity,
## ERG or level), Camera, and "?". Read from the source, since the ride screen needs the autoloads.
func test_ride_keys_have_buttons(t) -> void:
	var source := FileAccess.get_file_as_string("res://scenes/ride_screen.gd")
	for pair in [["effort", "_effort.bind(-SimulatedTrainer.EFFORT_STEP)", "_effort.bind(SimulatedTrainer.EFFORT_STEP)"], ["pair", "_trainer_side.bind(-1)", "_trainer_side.bind(1)"]]:
		t.check(source.contains('"−", %s' % pair[1]) and source.contains('"+", %s' % pair[2]), "%s has − and +" % pair[0])
	t.check(source.contains('"Camera", camera_pressed.emit') and source.contains('"Keys", _toggle_keys'), "camera and ? buttons")
	t.check(source.contains('"Pause", _toggle_pause') and source.contains('"Lap", Recorder.lap'), "pause and lap buttons")
	t.check(RideKeys.KEYS.map(func(k): return k.action) == ["harder", "easier", "pause", "lap", "camera", "help", "debug", "fast"], "no key without a button here (F3 debug view and F4 fast move are key-only)")


## Up and Page Up are one "harder" key, Down and Page Down one "easier" key, whatever the trainer.
func test_harder_easier_keys(t) -> void:
	for pair in [[KEY_UP, KEY_PAGEUP, "harder"], [KEY_DOWN, KEY_PAGEDOWN, "easier"]]:
		t.check(RideKeys.action_for(_key(pair[0])) == pair[2] and RideKeys.action_for(_key(pair[1])) == pair[2], "%s keys" % pair[2])
	var held := _key(KEY_PAGEUP)
	held.echo = true
	t.check(RideKeys.action_for(held) == "harder", "holding repeats")
	var question := InputEventKey.new()
	question.pressed = true
	question.unicode = "?".unicode_at(0)
	t.check(RideKeys.action_for(question) == "help", "? opens the key list")
	t.check(RideKeys.action_for(_key(KEY_V)) == "camera", "V changes the camera")
	t.check(RideKeys.action_for(_key(KEY_SPACE)) == "pause" and RideKeys.action_for(_key(KEY_L)) == "lap", "Space pauses, L laps")
	var held_space := _key(KEY_SPACE)
	held_space.echo = true
	t.check(RideKeys.action_for(held_space) == "", "holding Space doesn't toggle pause over and over")
	for entry in RideKeys.KEYS:
		t.check(entry.text != "" and not entry.keys.is_empty() and not RideKeys.key_names(entry).has(""), "%s is listed with text" % entry.action)
	# A real trainer in an ERG workout: the keys act like the HUD's + and −, which change the intensity.
	var service := _service(t)
	_granted(service)
	service.set_mode(TrainerService.Mode.ERG)
	var intensity := [0.0]
	var hud_plus_minus := func(control: String): intensity[0] += 0.05 if control == "plus" else -0.05
	RideKeys.apply(-1, service, hud_plus_minus)
	t.check(is_equal_approx(intensity[0], -0.05), "Page Down in an ERG workout lowers intensity by 5 %")
	# Simulated trainer in ERG: cadence.
	service.use_simulated()
	var sim: SimulatedTrainer = service.trainer
	for keycode in [KEY_UP, KEY_PAGEUP]:
		var before := sim.effort
		RideKeys.apply(1, service, hud_plus_minus)
		t.check(sim.effort == before + 5, "%s adds 5 rpm" % OS.get_keycode_string(keycode))
	# Gears in use: both shift.
	service.set_mode(TrainerService.Mode.SIMULATION)
	var gear := service.gear
	RideKeys.apply(1, service, hud_plus_minus)
	RideKeys.apply(1, service, hud_plus_minus)
	t.check(service.gear == gear + 2 and sim.effort == 10, "Up and Page Up shift gears, cadence unchanged")
	service.free()


## Keys, controller and the HUD pair follow one order: gear, free ride target, simulated cadence, workout intensity.
func test_harder_easier_target(t) -> void:
	var service := _service(t)
	_granted(service)
	service.set_mode(TrainerService.Mode.SIMULATION)
	t.check(RideKeys.target(service, false) == "gear", "free ride on a controllable trainer: gears")
	service.set_virtual_shifting(false)
	t.check(RideKeys.target(service, false) == "", "switch off: the road's hills, no − + target")
	service.set_virtual_shifting(true)
	service.set_mode(TrainerService.Mode.ERG)
	t.check(RideKeys.target(service, false) == "", "ERG outside a workout has no pair")
	t.check(RideKeys.target(service, true) == "intensity", "workout with ERG on")
	service.use_simulated()
	t.check(RideKeys.target(service, true) == "effort", "simulated rider's cadence before intensity")
	t.check(RideKeys.target(service, true, false) == "intensity", "the HUD pair skips effort")
	# A controller + during a workout on the simulated trainer acts like Up: effort, not intensity.
	var sim: SimulatedTrainer = service.trainer
	var before := sim.effort
	var hud := [""]
	RideKeys.apply(1, service, func(control: String): hud[0] = control)
	t.check(sim.effort == before + 5 and hud[0] == "", "controller + adds 5 rpm")
	service.set_mode(TrainerService.Mode.SIMULATION)
	t.check(RideKeys.target(service, true) == "gear" and RideKeys.target(service, true, false) == "gear", "gears win")
	service.hold_power([], 200)
	t.check(RideKeys.target(service, false) == "erg" and RideKeys.target(service, false, false) == "erg", "a free ride's ERG target")
	before = sim.effort
	RideKeys.apply(1, service, func(control: String): hud[0] = control)
	t.check(sim.effort == before and hud[0] == "plus", "+ goes to the HUD, not the cadence")
	service.free()
	service = _service(t)
	_granted(service)
	service.hold_power([], 200)
	t.check(RideKeys.target(service, false) == "erg", "on a real trainer too")
	service.backend.disconnected.emit("1")
	t.check(RideKeys.target(service, false) == "", "nothing to change once it drops")
	service.free()


func test_ftms_pairing_and_control(t) -> void:
	var service := _service(t)
	_granted(service)
	var backend: FakeBackend = service.backend
	t.check(service.trainer.controllable and service.trainer.kind_label() == "controllable trainer", "controllable")
	t.check(backend.writes[0] == BleProtocol.request_control() and backend.writes[1] == BleProtocol.start(), "control requested then started")
	t.check(backend.writes.back() == BleProtocol.simulation(0.0, 0.0), "pending flat grade sent once control granted")
	t.check(service.remembered.trainer.name == "KICKR", "last trainer remembered")
	backend.notified.emit("1", "2ad2", _bytes([0x44, 0x00, 0xA8, 0x0C, 0xB4, 0x00, 0xFA, 0x00]))
	t.check(service.live_values().power == 250, "live power")
	service.free()


func test_power_only(t) -> void:
	var service := _service(t)
	service.backend.device_found.emit("2", "Assioma")
	service.backend.connected.emit("2", PackedStringArray(["1818"]))
	service.backend.notified.emit("2", "2a63", _bytes([0x00, 0x00, 0xC8, 0x00]))
	t.check(service.trainer == null and not service.power_meter.controllable and service.power_meter.kind_label() == "power only", "power only")
	var v := service.live_values()
	t.check(v.power == 200 and v.speed > 9.0, "speed from flat-road model, got %s" % v.speed)
	service.set_erg(250)
	t.check((service.backend as FakeBackend).writes.is_empty(), "no control commands sent")
	service.free()


func test_disconnect_during_ride(t) -> void:
	var service := _service(t)
	_granted(service)
	var rec := RideRecorder.new()
	rec.current_path = DIR + "/current.jsonl"
	service.recorder = rec
	rec.start(200)
	service.backend.notified.emit("1", "2ad2", _bytes([0x44, 0x00, 0xA8, 0x0C, 0xB4, 0x00, 0xFA, 0x00]))
	var messages := []
	service.message.connect(func(text, _kind): messages.append(text))
	var kinds := []
	service.message.connect(func(_text, kind): kinds.append(kind))
	service._process(0.0)
	rec.tick()
	service.backend.disconnected.emit("1")
	service._process(0.0)
	rec.tick()
	t.check(rec.state == RideRecorder.State.RECORDING, "still recording")
	t.check(rec.ride.samples.power == [250, null], "power absent after disconnect, got %s" % [rec.ride.samples.power])
	t.check(messages == ["KICKR disconnected."], "user told, got %s" % [messages])
	t.check(kinds.back() == "warn", "KICKR disconnected. is warn, got %s" % [kinds])
	rec.free()
	service.free()


func test_control_refused(t) -> void:
	var service := _service(t)
	var now := _clocked(service)
	var backend: FakeBackend = service.backend
	var messages := []
	service.message.connect(func(text, _kind): messages.append(text))
	backend.device_found.emit("1", "KICKR")
	backend.connected.emit("1", PackedStringArray(["1826"]))
	t.check(backend.subscriptions.has("2ada"), "machine status subscribed")
	backend.notified.emit("1", "2ad9", _bytes([0x80, 0x00, 0x05]))
	t.check(service.trainer.is_held() and messages == [BleDevice.HELD_TEXT], "user told another app holds it, got %s" % [messages])
	backend.notified.emit("1", "2ad2", _bytes([0x44, 0x00, 0xA8, 0x0C, 0xB4, 0x00, 0xFA, 0x00]))
	t.check(service.live_values().power == 250 and service.trainer.state == "connected", "live data still recorded")
	service.set_mode(TrainerService.Mode.ERG)
	service.set_erg(200)
	backend.writes.clear()
	service._process(0.0)
	now[0] = 9.0
	service._process(0.0)
	t.check(backend.writes.is_empty(), "nothing sent while held, got %s" % [backend.writes])
	now[0] = 10.0
	service._process(0.0)
	t.check(backend.writes == [BleProtocol.request_control()], "control asked again after 10 s, got %s" % [backend.writes])
	backend.notified.emit("1", "2ad9", _bytes([0x80, 0x00, 0x01]))
	t.check(backend.writes.slice(1) == [BleProtocol.start(), BleProtocol.target_power(200)], "start then 200 W, got %s" % [backend.writes])
	t.check(not service.trainer.is_held() and messages.back().contains("ERG is back"), "user told, got %s" % [messages])
	service.free()


func test_control_lost(t) -> void:
	var service := _service(t)
	var now := _clocked(service)
	_granted(service)
	var backend: FakeBackend = service.backend
	backend.notified.emit("1", "2ada", _bytes([0xFF]))
	t.check(service.trainer.is_held(), "0xFF moves a granted trainer to held")
	backend.writes.clear()
	service._process(0.0)
	now[0] = 10.0
	service._process(0.0)
	t.check(backend.writes == [BleProtocol.request_control()], "control asked again 10 s later, got %s" % [backend.writes])
	service.free()


func test_calibration(t) -> void:
	var service := _service(t)
	_granted(service)
	var backend: FakeBackend = service.backend
	var texts := []
	service.trainer.calibration_changed.connect(func(text): texts.append(text))
	service.trainer.calibrate()
	t.check(backend.writes.back() == BleProtocol.spin_down(), "spin-down asked")
	backend.notified.emit("1", "2ad9", _bytes([0x80, 0x13, 0x01, 0x80, 0x0C, 0x10, 0x0E]))
	backend.notified.emit("1", "2ada", _bytes([0x14, 0x01]))
	backend.notified.emit("1", "2ada", _bytes([0x14, 0x04]))
	backend.writes.clear()
	backend.notified.emit("1", "2ada", _bytes([0x14, 0x02]))
	t.check(texts == ["", "Speed up to 32–36 km/h", "Stop pedalling", "Calibration done"], "prompts, got %s" % [texts])
	t.check(backend.writes == [BleProtocol.simulation(0.0, 0.0)], "mode resent after success, got %s" % [backend.writes])
	service.trainer.calibrate()
	backend.writes.clear()
	backend.notified.emit("1", "2ad9", _bytes([0x80, 0x13, 0x02]))
	t.check(texts.back() == "This trainer can't be calibrated from the app. Use its maker's app.", "not supported, got %s" % texts.back())
	t.check(backend.writes == [BleProtocol.simulation(0.0, 0.0)], "mode resent after not supported")
	service.trainer.calibrate()
	backend.notified.emit("1", "2ada", _bytes([0x14, 0x03]))
	t.check(texts.back() == "Calibration failed. Try again." and not service.trainer.calibrating, "error")
	service.free()


func test_trainer_details_persist(t) -> void:
	var service := _service(t)
	JsonFile.write(service.settings_path, {"grade_difficulty": 0.5, "virtual_shifting": false})
	service.load_settings()
	t.check(service.trainer_mass_kg == 0.0 and service.max_grade == 15.0 and not service.show_all_devices, "old settings file loads defaults")
	t.check(service.virtual_shifting, "an older build's virtual_shifting false is ignored: on by default")
	service.set_trainer_mass(75.0)
	service.set_max_grade(12.0)
	service.set_show_all_devices(true)
	var again := TrainerService.new()
	again.settings_path = service.settings_path
	again.load_settings()
	t.check(again.trainer_mass_kg == 75.0 and again.max_grade == 12.0 and again.show_all_devices, "kept on the device")
	service.set_trainer_mass(30.0)
	t.check(service.trainer_mass_kg == 0.0, "below 40 kg is Off")
	JsonFile.write(service.settings_path, {"trainer_mass_kg": 500.0, "max_grade": 1.0})
	again.load_settings()
	t.check(again.trainer_mass_kg == 150.0 and again.max_grade == 5.0, "clamped on load")
	_granted(service)
	service.rider_mass_kg = 90.0
	service.set_trainer_mass(75.0)
	service.set_grade_difficulty(1.0)
	service.set_virtual_shifting(false)
	var now := _clocked(service)
	service.set_road_grade(6.0)
	_pedal(service, 90, 200)
	service._process(0.0)
	now[0] += 2.0
	service.set_mode(TrainerService.Mode.SIMULATION)
	t.check((service.backend as FakeBackend).writes.back() == BleProtocol.simulation(7.2), "7.2 %% sent, got %s" % [(service.backend as FakeBackend).writes.back()])
	service.free()
	again.free()


func test_show_all_devices_scan(t) -> void:
	var service := _service(t)
	var backend: FakeBackend = service.backend
	service.set_show_all_devices(true)
	service.scan("trainer")
	service.scan("hr")
	service.search()
	t.check(backend.scans.slice(-3) == [["trainer", true], ["hr", false], ["any", true]], "trainer and search scans list all, got %s" % [backend.scans])
	service.set_show_all_devices(false)
	service.scan("trainer")
	t.check(backend.scans.back() == ["trainer", false], "filtered when off")
	service.free()


func test_scanning_flag(t) -> void:
	var service := _service(t)
	service.backend.picks_device = false
	service.scan("trainer")
	t.check(service.scanning, "a listing scan sets scanning")
	service.connect_found("5")
	t.check(not service.scanning, "connecting clears it")
	service.backend.picks_device = true
	service.scan("trainer")
	t.check(not service.scanning, "not for a chooser backend")
	service.free()


func test_erg_ramp_from_standstill(t) -> void:
	var service := _service(t)
	var now := [100.0]
	service.clock = func(): return now[0]
	_granted(service)
	service.erg_watts = 200
	service.set_mode(TrainerService.Mode.ERG)
	var backend: FakeBackend = service.backend
	t.check(backend.writes.back() == BleProtocol.target_power(100), "100 W at standstill")
	backend.notified.emit("1", "2ad2", _bytes([0x44, 0x00, 0xA8, 0x0C, 0xB4, 0x00, 0xFA, 0x00]))  # 90 rpm
	service._process(0.0)
	now[0] += 6.0
	service._process(0.0)
	t.check(backend.writes.back() == BleProtocol.target_power(200), "200 W after 6 s, got %s" % [backend.writes.back()])
	service.free()


func test_free_erg_start(t) -> void:
	var watts := func(count: int, power: Variant) -> Array:
		var list := []
		list.resize(count)
		list.fill(power)
		return list
	for c in [["30 samples of 184 W", watts.call(30, 184), 200, 180], ["only the last 30", watts.call(60, 400) + watts.call(30, 184), 200, 180],
			["nulls left out", watts.call(15, 184) + watts.call(15, null), 200, 180], ["5 samples", watts.call(5, 300), 200, 120],
			["barely pedalling", watts.call(30, 20), 200, 120], ["nothing, low FTP", [], 60, 50], ["at most 1000 W", watts.call(30, 1500), 200, 1000]]:
		var got := TrainerService.free_erg_start(c[1], c[2])
		t.check(got == c[3], "%s: %d W, got %d" % [c[0], c[3], got])


func test_free_erg(t) -> void:
	var ride := _riding(t)
	var service: TrainerService = ride[0]
	var now: Array = ride[1]
	var backend: FakeBackend = service.backend
	service.set_virtual_shifting(false)
	service.set_grade_difficulty(1.0)
	var recent := []
	recent.resize(30)
	recent.fill(200)
	for time in ["first", "second"]:
		service.hold_power(recent, 200)
		t.check(service.free_erg and backend.writes.back() == BleProtocol.target_power(100), "%s time: half at first, got %s" % [time, backend.writes.back()])
		now[0] += 6.0
		_pedal(service, 90, 200)
		service._process(0.0)
		t.check(backend.writes.back() == BleProtocol.target_power(200), "%s time: all of it after 6 s, got %s" % [time, backend.writes.back()])
		now[0] += 1.0
		_pedal(service, 90, 200)
		backend.writes.clear()
		service.set_road_grade(6.0, 4.0)
		service.shift(1)
		t.check(backend.writes.is_empty(), "no grade and no gear while on, got %s" % [backend.writes])
		service.release_power()
		t.check(not service.free_erg and _sent_grade(service) == 0.0, "off: from flat, got %s" % [backend.writes.back()])
		for step in [[1.0, 3.0], [1.0, 6.0]]:
			now[0] += step[0]
			_pedal(service, 90, 200)
			service.set_road_grade(6.0, 4.0)
			t.check(_sent_grade(service) == step[1], "the hill eases back: %s %%, got %s" % [step[1], _sent_grade(service)])
	service.hold_power(recent, 200)
	now[0] += 6.0
	_pedal(service, 90, 200)
	service._process(0.0)
	now[0] += 1.0
	service.step_erg(1)
	t.check(backend.writes.back() == BleProtocol.target_power(210), "one step is 10 W, sent at once")
	now[0] += 1.0
	backend.writes.clear()
	for i in 10:
		service.step_erg(1)
		now[0] += 0.03
	now[0] += 0.5
	service._process(0.0)
	t.check(backend.writes.size() <= 2 and backend.writes.back() == BleProtocol.target_power(310), "ten quick steps: the last target, got %s" % [backend.writes])
	for limit in [[-1, 50], [1, 1000]]:
		for i in 120:
			service.step_erg(limit[0])
		t.check(service.erg_watts == limit[1], "stops at %d W, got %d" % [limit[1], service.erg_watts])
	for mode in [TrainerService.Mode.ERG, TrainerService.Mode.SIMULATION]:
		service.hold_power(recent, 200)
		service.set_mode(mode)
		t.check(not service.free_erg, "setting a mode ends a free ride's ERG")
	service.free()


## Not recording, a free ride's ERG sends a flat road; a workout keeps its target.
func test_free_erg_lets_go(t) -> void:
	var ride := _riding(t)
	var service: TrainerService = ride[0]
	var now: Array = ride[1]
	var backend: FakeBackend = service.backend
	var rec := RideRecorder.new()
	rec.current_path = DIR + "/current.jsonl"
	service.recorder = rec
	var recent := []
	recent.resize(30)
	recent.fill(200)
	var flat := [BleProtocol.simulation(0.0, 0.0)]
	var pass_time := func(seconds: int, cadence: float, power: int) -> void:
		for i in seconds * 2:
			now[0] += 0.5
			_pedal(service, cadence, power)
			service._process(0.0)
	backend.writes.clear()
	service.hold_power(recent, 200)
	pass_time.call(5, 90, 200)
	t.check(backend.writes == flat, "waiting to start: flat once, got %s" % [backend.writes])
	var auto_pause := func() -> void:
		pass_time.call(1, 0, 0)
		for i in RideRecorder.AUTO_PAUSE_SECONDS:
			rec.tick()
	var resume := func() -> void:
		_pedal(service, 90, 200)
		service._process(0.0)
		rec.tick()
	for c in [["start", rec.start.bind(200), rec.pause], ["pause", rec.resume, auto_pause], ["auto-pause", resume, rec.finish]]:
		backend.writes.clear()
		now[0] += 1.0
		_pedal(service, 90, 200)
		c[1].call()
		service._process(0.0)
		t.check(rec.state == RideRecorder.State.RECORDING and backend.writes == [BleProtocol.target_power(100)], "after %s: half, got %s" % [c[0], backend.writes])
		pass_time.call(6, 90, 200)
		t.check(backend.writes.back() == BleProtocol.target_power(200), "after %s: all of it 6 s later, got %s" % [c[0], backend.writes.back()])
		c[2].call()
		backend.writes.clear()
		pass_time.call(5, 0, 0)
		t.check(rec.state != RideRecorder.State.RECORDING and backend.writes == flat, "then flat once and no target, got %s" % [backend.writes])
	rec.start(200)
	service.erg_watts = 200
	service.set_mode(TrainerService.Mode.ERG)  # a workout's
	pass_time.call(8, 90, 200)
	rec.pause()
	backend.writes.clear()
	service.set_mode(TrainerService.Mode.ERG)
	pass_time.call(5, 90, 200)
	t.check(backend.writes == [BleProtocol.target_power(200)], "a paused workout keeps its target, got %s" % [backend.writes])
	rec.finish()
	rec.discard_current()
	rec.free()
	service.free()


func test_free_erg_without_cadence(t) -> void:
	var service := _service(t)
	var now := _clocked(service)
	_granted(service)
	var backend: FakeBackend = service.backend
	service.hold_power([], 300)
	for second in 7:
		now[0] = float(second + 1)
		backend.notified.emit("1", "2ad2", _bytes([0x40, 0x00, 0xA8, 0x0C, 170, 0]))  # power, no cadence
		service._process(0.0)
		if second == 0:
			t.check(service.live_values().cadence == null and backend.writes.back() == BleProtocol.target_power(90), "half at first, got %s" % [backend.writes.back()])
	t.check(backend.writes.back() == BleProtocol.target_power(180), "all of it after 6 s, got %s" % [backend.writes.back()])
	now[0] += 1.0
	backend.notified.emit("1", "2ad2", _bytes([0x40, 0x00, 0xA8, 0x0C, 0, 0]))
	service._process(0.0)
	t.check(backend.writes.back() == BleProtocol.target_power(90), "no power is a stop: half again, got %s" % [backend.writes.back()])
	service.free()


func test_hr_strap_is_hr_source(t) -> void:
	var service := _service(t)
	_granted(service)
	service.scan("hr")
	service.backend.device_found.emit("3", "HRM")
	service.backend.connected.emit("3", PackedStringArray(["180d"]))
	service.backend.notified.emit("3", "2a37", _bytes([0x00, 150]))
	t.check(service.live_values().hr == 150 and service.heart_rate.display_name == "HRM", "strap heart rate")
	service.free()


func test_grade_difficulty_persists(t) -> void:
	var service := _service(t)
	service.set_grade_difficulty(0.8)
	var again := TrainerService.new()
	again.settings_path = service.settings_path
	again.devices_path = service.devices_path
	again.load_settings()
	t.check(again.grade_difficulty == 0.8, "stored on the device")
	service.free()
	again.free()


func test_native_backend_events(t) -> void:
	t.clean(DIR)
	var service := TrainerService.new()
	service.devices_path = DIR + "/devices.json"
	service.settings_path = DIR + "/settings.json"
	service.remembered = {"trainer": {"id": "AA:BB", "name": "KICKR"}}
	var backend := NativeBleBackend.new()
	backend._native = null  # events are fed by hand; no worker thread in this test
	service.attach_backend(backend)
	service._scan_kind = "trainer"
	var changed := [0]
	service.devices_changed.connect(func(): changed[0] += 1)
	backend.handle_event(["found", "11:22", "Assioma", PackedByteArray()])
	t.check(service.found.get("11:22", {}).get("name") == "Assioma", "found device listed, not auto-connected")
	var messages := []
	service.message.connect(func(text, _kind): messages.append(text))
	backend.handle_event(["unavailable", "", "No Bluetooth adapter found.", PackedByteArray()])
	t.check(backend.unavailable_reason() == "No Bluetooth adapter found." and changed[0] == 1, "unavailable reason kept, screen refreshed")
	backend.handle_event(["failed", "11:22", "timeout", PackedByteArray()])
	t.check(messages == ["Bluetooth: timeout"], "failure shown, got %s" % [messages])
	service.free()


func test_listed_scan_auto_connects_remembered(t) -> void:
	t.clean(DIR)
	var service := TrainerService.new()
	service.devices_path = DIR + "/devices.json"
	service.settings_path = DIR + "/settings.json"
	service.remembered = {"trainer": {"id": "AA:BB", "name": "KICKR"}}
	var backend := FakeConnectBackend.new()  # lists scan results like the desktop backend
	service.attach_backend(backend)
	service.scan("trainer")
	backend.device_found.emit("11:22", "Assioma")
	backend.device_found.emit("AA:BB", "KICKR")
	t.check(backend.connects == ["AA:BB"], "only the remembered trainer connects by itself, got %s" % [backend.connects])
	service.free()


class FakeConnectBackend extends BleBackend:
	var connects := []

	func _connect_device(id: String) -> void:
		connects.append(id)


## Stands in for the RoulibrrBle Android singleton.
class FakeAndroidPlugin extends RefCounted:
	var reason := "Bluetooth permission was not granted."
	var scans := []
	var saved := []
	var save_error := ""

	func unavailableReason() -> String:
		return reason

	func scan(kind: String, _all := false) -> void:
		scans.append(kind)

	func poll() -> PackedStringArray:
		return PackedStringArray()

	func saveToDownloads(name: String, _mime: String, bytes: PackedByteArray) -> String:
		saved.append([name, bytes.size()])
		return save_error


func test_android_events(t) -> void:
	var backend := AndroidBleBackend.new()
	backend._plugin = FakeAndroidPlugin.new()
	var got := []
	backend.device_found.connect(func(id, name, rssi, services): got.append(["found", id, name, rssi, services]))
	backend.connected.connect(func(id, services): got.append(["connected", id, services]))
	backend.notified.connect(func(id, c, bytes): got.append(["notified", id, c, bytes]))
	backend.handle_event("found|AA:BB||-58|1826,1818|KICKR | CORE")
	backend.handle_event("connected|AA:BB||1826,1818")
	backend.handle_event("notified|AA:BB|4400a80c|2ad2")
	t.check(got[0] == ["found", "AA:BB", "KICKR | CORE", -58, PackedStringArray(["1826", "1818"])], "name may contain |, got %s" % [got[0]])
	t.check(got[1][2] == PackedStringArray(["1826", "1818"]), "services")
	t.check(got[2][2] == "2ad2" and got[2][3] == PackedByteArray([0x44, 0x00, 0xA8, 0x0C]), "bytes from hex, got %s" % [got[2]])
	backend.free()


func test_android_permission_flow(t) -> void:
	var backend := AndroidBleBackend.new()
	var plugin := FakeAndroidPlugin.new()
	backend._plugin = plugin
	t.check(backend.is_available(), "Connect offered before the permission is asked")
	backend.scan("trainer")
	t.check(plugin.scans.is_empty(), "no scan before permission")
	var failures := []
	backend.failed.connect(func(_id, text): failures.append(text))
	backend.on_permission_result(false)
	t.check(not backend.is_available() and failures.size() == 1 and failures[0].contains("nearby devices"), "refusal explained: %s" % [failures])
	plugin.reason = ""
	backend.scan("trainer")
	backend.on_permission_result(true)
	t.check(plugin.scans == ["trainer"] and backend.is_available(), "scan runs once granted, got %s" % [plugin.scans])
	backend.free()


func test_android_export_message(t) -> void:
	var plugin := FakeAndroidPlugin.new()
	plugin.reason = ""
	var ok := ActivityExport.save_on_android(plugin, "ride-2026-12-01-1805.fit", "fit", PackedByteArray([1, 2, 3]))
	t.check(ok == "Saved to Downloads/ride-2026-12-01-1805.fit" and plugin.saved == [["ride-2026-12-01-1805.fit", 3]], "saved: %s" % ok)
	plugin.save_error = "No space left"
	t.check(ActivityExport.save_on_android(plugin, "x.fit", "fit", PackedByteArray()).contains("No space left"), "error shown")


func test_screen_on_while_riding(t) -> void:
	t.clean(DIR)
	var rec := RideRecorder.new()
	rec.current_path = DIR + "/current.jsonl"
	t.check(not rec.wants_screen_on(), "idle: screen may sleep")
	rec.start(200)
	t.check(rec.wants_screen_on(), "recording: screen on")
	rec.pause()
	t.check(rec.wants_screen_on(), "paused: screen on")
	rec.finish()
	t.check(not rec.wants_screen_on(), "finished: screen may sleep")
	rec.free()


func _controller(t) -> TrainerService:
	var service := _service(t, "controller")
	service.backend.device_found.emit("9", "Zwift Click")
	service.backend.connected.emit("9", PackedStringArray(["0001"]))
	return service


func test_zwift_click_decoding(t) -> void:
	t.check(ZwiftController.buttons(_bytes([0x37, 0x08, 0x00, 0x10, 0x01])) == ["plus"], "Click + pressed")
	t.check(ZwiftController.buttons(_bytes([0x37, 0x08, 0x01, 0x10, 0x00])) == ["minus"], "Click − pressed")
	t.check(ZwiftController.buttons(_bytes([0x37, 0x08, 0x01, 0x10, 0x01])) == [], "nothing pressed")
	t.check(ZwiftController.buttons(_bytes([0x19, 0x08, 0x50])) == null, "battery is not a button message")
	t.check(ZwiftController.buttons(_bytes([0x15])) == null, "idle message")


## A Ride (or Click v2) message with these button bits pressed.
func _ride_message(pressed: int) -> PackedByteArray:
	var out := _bytes([0x23, 0x08])
	var value := 0xFFFFFFFF & ~pressed
	while value >= 0x80:
		out.append(value & 0x7F | 0x80)
		value >>= 7
	out.append(value)
	return out


func _actions(message: PackedByteArray) -> Array:
	var backend := FakeBackend.new()
	var device := ZwiftController.new(backend, "9", "Zwift", PackedStringArray(["fc82" if message[0] == 0x23 else "0001"]))
	var out: Array = ZwiftController.buttons(message).map(device.action_of)
	backend.free()
	return out


func test_zwift_ride_and_play_decoding(t) -> void:
	t.check(_ride_message(0x2000) == _bytes([0x23, 0x08, 0xFF, 0xBF, 0xFF, 0xFF, 0x0F]), "the test's own message")
	var ride := {0x1: "camera", 0x2: "harder", 0x4: "skip", 0x8: "easier", 0x10: "pause", 0x20: "extend", 0x40: "erg", 0x80: "lap",
		0x100: "harder", 0x200: "easier", 0x1000: "harder", 0x2000: "easier"}
	for bit in ride:
		t.check(_actions(_ride_message(bit)) == [ride[bit]], "Ride bit 0x%x is %s, got %s" % [bit, ride[bit], _actions(_ride_message(bit))])
	for bit in [0x400, 0x800, 0x4000, 0x8000]:
		t.check(_actions(_ride_message(bit)) == [], "Ride power-up and on/off bit 0x%x does nothing" % bit)
	t.check(_actions(_ride_message(0) + _bytes([0x12, 0x02, 0x08, 0x00])) == [], "Ride idle, paddle message skipped")
	var play := {2: ["erg", "harder"], 3: ["lap", "camera"], 4: ["pause", "pause"], 5: ["easier", "erg"], 6: ["harder", "easier"], 7: [null, null]}
	for side in 2:  # field 1: 0 is the right side
		for field in play:
			var message := _bytes([0x07, 0x08, side])
			for f in play:
				message.append_array([f << 3, 0 if f == field else 1])
			var want: Array = [play[field][side]] if play[field][side] else []
			t.check(_actions(message) == want, "Play %s field %d is %s, got %s" % [["right", "left"][side], field, want, _actions(message)])
		t.check(_actions(_bytes([0x07, 0x08, side, 0x40, 0x64])) == [], "a Play paddle does nothing")
	var known := RideKeys.KEYS.map(func(k): return k.action) + ["erg", "skip", "extend"]
	for actions in [ZwiftController.ACTIONS, ZwiftController.RIDE_ACTIONS]:
		t.check(actions.values().all(func(a): return a in known), "every button action is a ride key's or a HUD control's")


func test_zwift_handshake_and_presses(t) -> void:
	var service := _controller(t)
	var backend: FakeBackend = service.backend
	t.check(service.controller is ZwiftController and service.controller.kind_label() == "ride controller", "controller slot")
	t.check(backend.subscriptions == ["0002", "0004"], "button and answer notifications, got %s" % [backend.subscriptions])
	t.check(backend.writes == [_bytes([0x52, 0x69, 0x64, 0x65, 0x4F, 0x6E])], "RideOn written")
	t.check(service.remembered.controller.name == "Zwift Click", "controller remembered")
	var actions := []
	service.control_pressed.connect(func(a): actions.append(a))
	backend.notified.emit("9", "0002", _bytes([0x37, 0x08, 0x00, 0x10, 0x01]))
	backend.notified.emit("9", "0002", _bytes([0x37, 0x08, 0x00, 0x10, 0x01]))
	backend.notified.emit("9", "0002", _bytes([0x37, 0x08, 0x01, 0x10, 0x01]))
	backend.notified.emit("9", "0002", _bytes([0x37, 0x08, 0x01, 0x10, 0x00]))
	t.check(actions == ["harder", "easier"], "held + counts once, got %s" % [actions])
	backend.notified.emit("9", "0004", _bytes([0x52, 0x69, 0x64, 0x65, 0x4F, 0x6E]))
	t.check(backend.writes.size() == 1, "a first Click gets no start command")
	service.disconnect_kind("controller")
	t.check(service.controller == null and backend.disconnects == ["9"], "controller disconnected")
	service.free()


class FakeNative extends RefCounted:
	var asked := []
	func disconnect_device(id: String) -> void:
		asked.append(id)
	func poll() -> Array:
		return asked.map(func(id): return ["disconnected", id, "", PackedByteArray()])


## Linux would keep them connected after the app quits.
func test_native_backend_lets_go_on_quit(t) -> void:
	var backend := NativeBleBackend.new()
	var native := FakeNative.new()
	backend._native = native
	for event in [["connected", "1", "fc82", PackedByteArray()], ["connected", "2", "1826", PackedByteArray()], ["disconnected", "2", "", PackedByteArray()]]:
		backend.handle_event(event)
	backend._exit_tree()
	t.check(native.asked == ["1"] and backend._linked.is_empty(), "only the connected device is let go: %s" % [native.asked])
	backend.free()


## A Click v2 was seen to answer with a bare "RideOn"; BikeControl lists 02 03 after it.
func test_click_v2_start_command(t) -> void:
	for case in [["Zwift Click (left)", [], true], ["Zwift Click", [0x02, 0x03], true], ["Zwift Ride", [], false]]:
		var service := _service(t, "controller")
		service.backend.device_found.emit("9", case[0])
		service.backend.connected.emit("9", PackedStringArray(["fc82"]))
		service.backend.notified.emit("9", "0004", _bytes([0x52, 0x69, 0x64, 0x65, 0x4F, 0x6E] + case[1]))
		t.check((service.backend.writes.back() == _bytes([0xFF, 0x04, 0x00])) == case[2], "%s answering %s" % [case[0], case[1]])
		service.free()


## The actions a connected Ride or Click v2 of this name reports for these messages, after its handshake answer.
func _presses(t, device_name: String, messages: Array) -> Array:
	var service := _service(t, "controller")
	var actions := []
	service.control_pressed.connect(func(a): actions.append(a))
	service.backend.device_found.emit("9", device_name)
	service.backend.connected.emit("9", PackedStringArray(["fc82"]))
	service.backend.notified.emit("9", "0004", _bytes([0x52, 0x69, 0x64, 0x65, 0x4F, 0x6E]))
	for message in messages:
		service.backend.notified.emit("9", "0002", message)
	service.free()
	return actions


func test_controller_acts_once_per_press(t) -> void:
	var a := _ride_message(0x10)
	var got := _presses(t, "Zwift Ride", [a, a, a])
	t.check(got == ["pause"], "A held pauses once: %s" % [got])
	got = _presses(t, "Zwift Ride", [a, a, _ride_message(0), a])
	t.check(got == ["pause", "pause"], "a new press counts again: %s" % [got])
	got = _presses(t, "Zwift Ride", [_ride_message(0x2), _ride_message(0x1002)])
	t.check(got == ["harder", "harder"], "a shift while Up is held counts: %s" % [got])
	got = _presses(t, "Zwift Ride", [a, _bytes([0x19, 0x08, 0x50]), _bytes([0x15]), a])
	t.check(got == ["pause"], "battery and idle messages don't release a button: %s" % [got])


func test_controller_releases(t) -> void:
	var service := _service(t, "controller")
	var events := []
	service.control_pressed.connect(func(a): events.append("+" + a))
	service.control_released.connect(func(a): events.append("-" + a))
	_connect(service, "controller", "9", ["fc82"])
	var controller: ZwiftController = service.controller
	service.control_pressed.connect(func(a): t.check(controller.is_holding(a), "%s is held as it is reported" % a))
	for bits in [0x10, 0x10, 0x90, 0x80]:
		service.backend.notified.emit("9", "0002", _ride_message(bits))
	t.check(events == ["+pause", "+lap", "-pause"] and not controller.is_holding("pause"), "one release per press: %s" % [events])
	service.backend.disconnected.emit("9")
	t.check(events.back() == "-lap" and events.size() == 4 and not controller.is_holding("lap"), "a drop releases what was held: %s" % [events])
	service.free()


## The HUD names only buttons the connected controller has.
func test_controller_labels(t) -> void:
	var service := _service(t, "controller")
	_connect(service, "controller", "9", ["fc82"])
	var ride := {"camera": "left", "harder": "up", "skip": "right", "easier": "down", "pause": "a", "extend": "b", "erg": "y", "lap": "z"}
	t.check(service.controller.labels() == ride, "Ride: %s" % service.controller.labels())
	service.backend.notified.emit("9", "0004", _bytes([0x52, 0x69, 0x64, 0x65, 0x4F, 0x6E, 0x02, 0x03]))
	t.check(service.controller.labels() == ride, "Ride after its answer: %s" % service.controller.labels())
	service.backend.disconnected.emit("9")
	t.check(service.controller.labels() == {}, "none once it dropped")
	var play := [{"erg": "y", "lap": "z", "pause": "a", "easier": "b"}, {"harder": "up", "camera": "left", "pause": "right", "erg": "down"}]
	for side in 2:
		_connect(service, "controller", "1%d" % side, ["0001"])
		t.check(service.controller.labels() == {}, "none before a Play tells its half")
		service.backend.notified.emit("1%d" % side, "0002", _bytes([0x07, 0x08, side]))
		t.check(service.controller.labels() == play[side], "Play %d: %s" % [side, service.controller.labels()])
	_connect(service, "controller", "20", ["0001"])
	service.backend.notified.emit("20", "0002", _bytes([0x37, 0x08, 0x00, 0x10, 0x01]))
	t.check(service.controller.labels() == {}, "none on a Click")
	service.free()


## The right half alone shifts with + and B; the left half, unlocked with Zwift, has every button of both.
func test_click_v2_halves(t) -> void:
	var press := [_ride_message(0x1000), _ride_message(0), _ride_message(0x20)]
	for case in [["Zwift Click (right)", ["harder", "easier"], {"pause": "a", "easier": "b", "erg": "y", "lap": "z"}, false],
			["Zwift Click", ["harder", "easier"], {"pause": "a", "easier": "b", "erg": "y", "lap": "z"}, false],
			["Zwift Click (left)", ["harder", "extend"], {"camera": "left", "harder": "up", "skip": "right", "easier": "down",
				"pause": "a", "extend": "b", "erg": "y", "lap": "z"}, true]]:
		var got := _presses(t, case[0], press)
		t.check(got == case[1], "%s + and B: %s" % [case[0], got])
		var backend := BleBackend.new()
		var click := ZwiftController.new(backend, "9", case[0], PackedStringArray(["fc82"]))
		t.check(click.labels() == case[2] and click.is_left_half() == case[3], "%s: %s" % [case[0], click.labels()])
		backend.free()


## A Click v2 sends its − as the Ride's left shift up.
func test_click_v2_minus_is_easier(t) -> void:
	var both := [_ride_message(0x100), _ride_message(0), _ride_message(0x1000)]
	var got := _presses(t, "Zwift Click (left)", both)
	t.check(got == ["easier", "harder"], "Click v2 − and +: %s" % [got])
	got = _presses(t, "Zwift Ride", both)
	t.check(got == ["harder", "harder"], "the Ride's two shift-ups: %s" % [got])


func test_controller_slot_refuses_trainer(t) -> void:
	var service := _service(t, "controller")
	service.backend.device_found.emit("1", "KICKR")
	service.backend.connected.emit("1", PackedStringArray(["1826"]))
	t.check(service.controller == null and service.trainer == null, "a trainer is not a controller")
	t.check((service.backend as FakeBackend).disconnects == ["1"], "and is disconnected")
	service.free()


func test_gear_table(t) -> void:
	t.check(is_equal_approx(TrainerService.gear_ratio(1), 0.75) and is_equal_approx(TrainerService.gear_ratio(24), 5.49), "0.75 to 5.49")
	for g in range(2, 25):
		t.check(TrainerService.gear_ratio(g) > TrainerService.gear_ratio(g - 1), "gear %d is harder than %d" % [g, g - 1])
	var flat := TrainerService.gear_watts(12, 90, 84, 0.0)
	t.check(TrainerService.gear_watts(13, 90, 84, 0.0) > flat, "harder gear, more power")
	t.check(TrainerService.gear_watts(12, 90, 84, 6.0) > flat, "climb, more power")
	t.check(TrainerService.gear_watts(12, 0, 84, 0.0) == 0, "no cadence, no power")
	t.check(TrainerService.gear_watts(1, 60, 84, -10.0) == 0, "steep descent never goes negative")
	# gear 12 at 90 rpm: 1.943 x 2.105 m x 1.5 rev/s = 6.14 m/s on the flat
	t.check(flat == roundi(RidePhysics.resistance_power(90 / 60.0 * TrainerService.gear_ratio(12) * 2.105, 84, 0.0)), "road model at the virtual speed")


func test_demo_rider_pedals_hands_off(t) -> void:
	var service := _service(t)
	service.use_simulated()
	service.set_mode(TrainerService.Mode.SIMULATION)
	Demo.start_rider(service, 250)
	var power: int = service.trainer.values.power
	t.check(service.trainer.values.cadence == 85, "pedals at 85 rpm")
	t.check(absf(power - 175) <= 17.5, "about 70 %% of FTP on the flat: %d W" % power)
	service.free()


func test_heavier_rider_harder_gear(t) -> void:
	t.check(TrainerService.gear_watts(12, 90, 90 + 9, 6.0) > TrainerService.gear_watts(12, 90, 60 + 9, 6.0), "90 kg rider needs more on 6 %")
	var service := TrainerService.new()
	t.check(service.bike_kg == 9.0, "bike weight defaults to the generic bike's 9 kg")
	service.free()


func _pedal(service: TrainerService, cadence: float, power: int, kph := 32.4) -> void:
	var b := _bytes([0x44, 0x00, 0, 0, 0, 0, 0, 0])
	b.encode_u16(2, roundi(kph * 100.0))
	b.encode_u16(4, roundi(cadence * 2.0))
	b.encode_s16(6, power)
	service.backend.notified.emit("1", "2ad2", b)


## The road speed gear g gives at _pedal's 9 m/s in the default real gear.
func _gear_speed(g: int) -> float:
	return 9.0 * TrainerService.gear_ratio(g) * 17 / 50.0


## Grade (%) of the last simulation command.
func _sent_grade(service: TrainerService) -> float:
	var b: PackedByteArray = service.backend.writes.back()
	return b.decode_s16(3) / 100.0 if b[0] == BleProtocol.OP_SIMULATION else NAN


## A granted trainer whose rider has pedalled long enough to feel the whole grade.
func _riding(t) -> Array:
	var service := _service(t)
	var now := _clocked(service)
	_granted(service)
	_pedal(service, 90, 200)
	service._process(0.0)
	now[0] += 10.0
	_pedal(service, 90, 200)
	return [service, now]


func test_gear_grade(t) -> void:
	var real := 50 / 17.0
	t.check(is_equal_approx(TrainerService.gear_grade(12, TrainerService.gear_ratio(12), 8.0, 84.0, 4.5), 4.5), "the real gear leaves the grade alone")
	for c in [[14, 3.13], [17, 4.61], [20, 6.35]]:
		var grade := TrainerService.gear_grade(c[0], real, 4.0, 84.0, 4.5)
		t.check(absf(grade - c[1]) < 0.02, "gear %d on 4.5 %%: %.2f" % [c[0], grade])
	for g in range(2, 25):
		t.check(TrainerService.gear_grade(g, real, 9.0, 84.0, 0.0) > TrainerService.gear_grade(g - 1, real, 9.0, 84.0, 0.0), "gear %d is harder on the flat" % g)
	t.check(TrainerService.gear_grade(24, 20 / 40.0, 4.0, 84.0, 15.0) == 40.0, "capped at 40 %")
	for g in [1, 24]:
		for speed in [0.0, 25.0]:
			var grade := TrainerService.gear_grade(g, real, speed, 84.0, -15.0)
			t.check(grade >= -25.0 and grade <= 40.0, "gear %d at %d m/s stays in range: %.2f" % [g, speed, grade])


func test_real_gear(t) -> void:
	var service := _service(t)
	t.check(service.real_chainring == 50 and service.real_cog == 17 and service.gear == 17, "50x17 by default, starting in gear 17")
	service.set_real_gear(50, 14)
	t.check(service.gear == 19, "50x14 starts in gear 19, got %d" % service.gear)
	service.set_real_gear(34, 14)
	t.check(service.gear == 15, "34x14 starts in gear 15, got %d" % service.gear)
	var again := TrainerService.new()
	again.settings_path = service.settings_path
	again.load_settings()
	t.check(again.real_chainring == 34 and again.real_cog == 14 and again.gear == 15, "kept on the device")
	JsonFile.write(service.settings_path, {"grade_difficulty": 0.5, "max_grade": 20.0, "real_chainring": 500, "real_cog": 0})
	again.load_settings()
	t.check(again.real_chainring == 60 and again.real_cog == 9, "clamped on load")
	t.check(again.grade_difficulty == 0.5 and again.max_grade == 20.0, "an older build's values are kept")
	JsonFile.write(service.settings_path, {"gears": true})
	again.load_settings()
	t.check(again.real_chainring == 50 and again.real_cog == 17 and again.grade_difficulty == 0.75 and again.max_grade == 15.0, "defaults without the keys")
	again.free()
	service.free()


func test_virtual_shifting_drives_grade(t) -> void:
	var ride := _riding(t)
	var service: TrainerService = ride[0]
	var now: Array = ride[1]
	var backend: FakeBackend = service.backend
	t.check(service.gears_active() and service.gear == 17, "on by default in simulation, starting in gear 17")
	t.check(service.gears_off_reason() == "", "no off reason while in use")
	backend.writes.clear()
	service.set_road_grade(6.0, 4.0)
	var before := _sent_grade(service)
	t.check(absf(before - TrainerService.gear_grade(17, 50 / 17.0, _gear_speed(17), service.rider_mass_kg, 4.5)) < 0.01, "gear 17 on 6 %%, got %.2f" % before)
	now[0] += 1.0
	service.shift(1)
	t.check(_sent_grade(service) > before, "gear 18 is harder")
	service.trainer.values.erase("cadence")
	before = _sent_grade(service)
	now[0] += 1.0
	service.shift(1)
	t.check(_sent_grade(service) > before, "and gear 19, with no cadence")
	t.check(backend.writes.all(func(b): return b[0] == BleProtocol.OP_SIMULATION), "never a power target")
	for i in 30:
		service.shift(1)
	t.check(service.gear == 24, "top gear stays 24")
	service.set_virtual_shifting(false)
	t.check(not service.gears_active() and service.gears_off_reason() == "switch off", "switch off")
	t.check(_sent_grade(service) == 4.5, "switch off: the scaled grade is sent, got %s" % _sent_grade(service))
	var again := TrainerService.new()
	again.settings_path = DIR + "/settings.json"
	again.load_settings()
	t.check(not again.virtual_shifting and again.grade_difficulty == 0.75, "switch kept beside grade difficulty")
	t.check(JsonFile.read(DIR + "/settings.json").get("gears") == false, "stored under the new gears key")
	again.free()
	service.set_virtual_shifting(true)
	service.set_trainer_mass(75.0)
	var by_weight := []
	for kg in [60.0, 90.0]:
		service.rider_mass_kg = kg
		service.set_mode(TrainerService.Mode.SIMULATION)
		by_weight.append(_sent_grade(service))
	t.check(by_weight[1] > by_weight[0], "a heavier rider than the trainer assumes gets a steeper grade: %s" % [by_weight])
	service.set_mode(TrainerService.Mode.ERG)
	t.check(not service.gears_active() and service.gears_off_reason() == "ERG on", "not while ERG is on")
	service.free()
	var none := TrainerService.new()
	t.check(none.gears_off_reason() == "no controllable trainer", "no trainer, no gears")
	none.free()


## From a rider's log: set to 50x10, but 95 rpm turned the wheel at 28.5 km/h, so only one gear was left to shift up.
func test_real_gear_measured(t) -> void:
	var service := _service(t)
	var now := _clocked(service)
	service.set_real_gear(50, 10)
	_granted(service)
	t.check(service.gear == 23, "one gear left before the measure")
	service.shift(1)
	for i in 9:
		now[0] += 1.0
		_pedal(service, 95, 90, 28.5 + 0.1 * (i % 3))
	t.check(service.real_cog == 10, "not yet")
	_pedal(service, 95, 90, 28.5)
	t.check(service.real_cog == 21 and service.gear == service.start_gear() + 1 and service.gear < 18, "50x21, the shift kept, got %d in gear %d" % [service.real_cog, service.gear])
	now[0] += 1.0
	service.set_road_grade(0.0)
	var before := _sent_grade(service)
	now[0] += 0.3
	service.shift(5)
	service.set_road_grade(0.0)
	t.check(_sent_grade(service) > before + 2.0, "a flat free ride gets hard at once, from %.2f to %.2f" % [before, _sent_grade(service)])
	service.set_real_gear(50, 12)
	for i in 20:
		_pedal(service, 95, 90, 28.5)
	t.check(service.real_cog == 12, "the rider's own change stays")
	service.free()
	service = _service(t)
	_granted(service)
	for i in 40:
		_pedal(service, 90, 90, 20.0 + 10.0 * (i % 2))
	t.check(service.real_cog == 17, "readings that disagree change nothing")
	service.free()


func test_freewheel(t) -> void:
	var service := _service(t)
	var now := _clocked(service)
	_granted(service)
	service.set_virtual_shifting(false)
	service.set_grade_difficulty(1.0)
	var send := func(cadence: float, power: int) -> float:
		_pedal(service, cadence, power)
		service.set_road_grade(6.0)
		return _sent_grade(service)
	now[0] = 10.0
	t.check(send.call(0, 0) == 0.0, "not pedalling on a climb: flat")
	now[0] = 20.0
	t.check(send.call(80, 200) == 0.0, "starts from flat")
	now[0] = 21.0
	t.check(send.call(80, 200) == 3.0, "half after 1 s, got %s" % _sent_grade(service))
	now[0] = 22.0
	t.check(send.call(80, 200) == 6.0, "all of it after 2 s, got %s" % _sent_grade(service))
	now[0] = 22.3
	t.check(send.call(0, 60) == 6.0, "60 W at 0 rpm is still pedalling")
	t.check(send.call(0, 25) == 0.0, "25 W at 0 rpm is the flywheel: flat within 250 ms, got %s" % _sent_grade(service))
	now[0] = 30.0
	service.set_road_grade(-6.0)
	t.check(_sent_grade(service) == -3.0, "descents pass through while coasting")
	_pedal(service, 0, 0)  # fresh data, so the trainer is not silent
	service.trainer.values = {"power": 100}
	t.check(not service._is_coasting(), "100 W with no cadence is pedalling")
	service.trainer.values = {"power": 3}
	t.check(service._is_coasting(), "3 W with no cadence is not")
	_pedal(service, 90, 200)
	t.check(not service._is_coasting(), "pedalling")
	now[0] += TrainerService.QUIET_SECONDS
	t.check(service._is_coasting(), "a silent trainer is coasting")
	service.free()


func test_simulation_send_rate(t) -> void:
	var ride := _riding(t)
	var service: TrainerService = ride[0]
	var now: Array = ride[1]
	var backend: FakeBackend = service.backend
	service.set_road_grade(4.0, 5.0)
	backend.writes.clear()
	for frame in 500:
		now[0] += 0.02
		_pedal(service, 90, 200)
		service._process(0.0)
		service.set_road_grade(4.0, 5.0)
	t.check(backend.writes.size() in [9, 10, 11], "about one a second on a steady road, got %d in 10 s" % backend.writes.size())
	now[0] += 0.3
	backend.writes.clear()
	for i in 5:
		service.shift(1)
		now[0] += 0.04
	for frame in 10:
		now[0] += 0.02
		service.set_road_grade(4.0, 5.0)
	var last := TrainerService.gear_grade(22, 50 / 17.0, _gear_speed(22), service.rider_mass_kg, 3.0)
	t.check(backend.writes.size() == 2 and absf(_sent_grade(service) - last) < 0.01, "five quick shifts: the first, then the last gear, got %s" % [backend.writes])
	backend.writes.clear()
	for frame in 500:
		now[0] += 0.02
		_pedal(service, 90, 200)
		service._process(0.0)
	t.check(backend.writes.is_empty(), "nothing repeats outside a ride, got %d" % backend.writes.size())
	service.free()


func test_repeated_rejection_said_once(t) -> void:
	var service := _service(t)
	_granted(service)
	var messages := []
	service.message.connect(func(text, _kind): messages.append(text))
	for i in 3:
		service.backend.notified.emit("1", "2ad9", _bytes([0x80, 0x11, 0x02]))
	t.check(messages.size() == 1, "three rejections, one message, got %s" % [messages])
	service.backend.notified.emit("1", "2ad9", _bytes([0x80, 0x11, 0x01]))
	service.backend.notified.emit("1", "2ad9", _bytes([0x80, 0x11, 0x02]))
	t.check(messages.size() == 2, "said again after a success")
	service.free()


func _clocked(service: TrainerService) -> Array:
	var now := [0.0]
	service.clock = func() -> float: return now[0]
	return now


func test_power_spike_ignored(t) -> void:
	var service := _service(t)
	service.backend.device_found.emit("2", "Assioma")
	service.backend.connected.emit("2", PackedStringArray(["1818"]))
	service.backend.notified.emit("2", "2a63", _bytes([0x00, 0x00, 0xF0, 0x00]))
	service.backend.notified.emit("2", "2a63", _bytes([0x00, 0x00, 0xE8, 0xFD]))  # 65 000 W, a negative sint16
	t.check(service.live_values().power == 240, "65 000 W ignored, got %s" % service.live_values().power)
	service.backend.notified.emit("2", "2a63", _bytes([0x00, 0x00, 0xB9, 0x0B]))
	t.check(service.live_values().power == 240, "3001 W ignored")
	service.backend.notified.emit("2", "2a63", _bytes([0x00, 0x00, 0xB8, 0x0B]))
	t.check(service.live_values().power == 3000, "3000 W kept")
	service.free()


func test_quiet_source(t) -> void:
	var service := _service(t)
	var now := _clocked(service)
	service.backend.device_found.emit("2", "Assioma")
	service.backend.connected.emit("2", PackedStringArray(["1818"]))
	t.check(not service.is_quiet(), "not quiet before the first notification")
	var rec := RideRecorder.new()
	rec.current_path = DIR + "/current.jsonl"
	service.recorder = rec
	rec.start(200)
	service.backend.notified.emit("2", "2a63", _bytes([0x00, 0x00, 0xC8, 0x00]))
	for second in 10:
		now[0] = second + 1.0
		service._process(0.0)
		rec.tick()
	t.check(service.is_quiet() and service.live_values().power == null, "power absent 3 s after the last notification")
	t.check(rec.state == RideRecorder.State.PAUSED and rec.auto_paused, "ride auto-paused")
	service.backend.notified.emit("2", "2a63", _bytes([0x00, 0x00, 0xC8, 0x00]))
	t.check(not service.is_quiet() and service.live_values().power == 200, "back on the next notification")
	service._process(0.0)
	rec.tick()
	t.check(rec.state == RideRecorder.State.RECORDING, "ride resumed")
	rec.free()
	service.free()


func test_remembered_connect_at_start(t) -> void:
	t.clean(DIR)
	var service := TrainerService.new()
	service.devices_path = DIR + "/devices.json"
	service.settings_path = DIR + "/settings.json"
	var now := _clocked(service)
	var backend := FakeBackend.new()  # lists scan results like the desktop backend
	service.attach_backend(backend)
	service.remembered = {"trainer": {"id": "1", "name": "KICKR"}, "controller": {"id": "3", "name": "Zwift Click"}}
	var messages := []
	service.message.connect(func(text, _kind): messages.append(text))
	service.connect_remembered()
	service._process(0.0)
	t.check(backend.connects == ["1", "3"], "both remembered devices tried at once, with no scan result, got %s" % [backend.connects])
	t.check(backend.scans.back() == ["any", false], "one search so the system learns unpaired devices")
	backend.failed.emit("1", "Bluetooth: That device is no longer in range.")
	backend.failed.emit("3", "Bluetooth: That device is no longer in range.")
	backend.connects.clear()
	now[0] = 3.9
	service._process(0.0)
	t.check(backend.connects.is_empty(), "calm: no new attempt before 4 s")
	now[0] = 4.0
	service._process(0.0)
	t.check(backend.connects == ["1", "3"], "second attempt after 4 s, got %s" % [backend.connects])
	backend.connected.emit("1", PackedStringArray(["1826"]))
	t.check(service.trainer is BleDevice and service.trainer.id == "1", "the paired trainer connects with no user action")
	t.check(messages.is_empty(), "start-up failures and success stay quiet, got %s" % [messages])
	service.use_simulated()
	service.disconnect_kind("controller")
	backend.connects.clear()
	for second in 60:
		now[0] = 5.0 + second
		service._process(0.0)
	t.check(backend.connects.is_empty(), "no attempt once the rider disconnects the slot, got %s" % [backend.connects])
	backend.picks_device = true
	service.connect_remembered()
	t.check(service._reconnect.is_empty(), "the web waits for the rider's click")
	service.free()


func test_slot_status(t) -> void:
	t.clean(DIR)
	var service := TrainerService.new()
	service.devices_path = DIR + "/devices.json"
	service.settings_path = DIR + "/settings.json"
	var now := _clocked(service)
	var backend := FakeBackend.new()
	service.attach_backend(backend)
	service.remembered = {"trainer": {"id": "1", "name": "KICKR"}}
	t.check(service.slot_status("trainer") == "missing" and service.slot_status("hr") == "missing", "remembered or never used, nothing tried")
	service.connect_remembered()
	t.check(service.slot_status("trainer") == "connecting" and service.slot_status("hr") == "missing", "only the remembered slot is connecting")
	now[0] = TrainerService.SEARCH_SECONDS
	service._process(0.0)
	t.check(not service._reconnect.is_empty() and service.slot_status("trainer") == "missing", "the search ended: quiet retries don't count")
	backend.connected.emit("1", PackedStringArray(["1826"]))
	t.check(service.slot_status("trainer") == "connected", "a late retry connects")
	backend.disconnected.emit("1")
	t.check(service.slot_status("trainer") == "disconnected", "dropped")
	service.use_simulated()
	t.check(service.slot_status("trainer") == "connected", "the simulated trainer counts")
	service.free()


func test_calm_reconnection(t) -> void:
	var service := _service(t)
	var now := _clocked(service)
	_granted(service)
	var backend: FakeBackend = service.backend
	var messages := []
	service.message.connect(func(text, _kind): messages.append(text))
	backend.connects.clear()  # the first pairing
	backend.disconnected.emit("1")
	var attempts := []
	for second in 600:
		now[0] = second + 1.0
		service._process(0.0)
		while attempts.size() < backend.connects.size():
			attempts.append(second + 1)
			backend.failed.emit("1", "Bluetooth: timed out")
	t.check(attempts.slice(0, 5) == [2, 6, 14, 30, 60], "backoff 2, 4, 8, 16, 30 s, got %s" % [attempts.slice(0, 5)])
	t.check(attempts.size() <= 25, "at most 25 attempts in 10 min, got %d" % attempts.size())
	t.check(messages == ["KICKR disconnected."], "no message per failed attempt, got %s" % [messages])
	service.disconnect_kind("trainer")
	var count: int = backend.connects.size()
	for second in 120:
		now[0] = 601.0 + second
		service._process(0.0)
	t.check(backend.connects.size() == count, "no attempt after the user disconnects")
	service.free()


## Linux forgets an unpaired device after a drop, so each attempt listens for it too, without showing a search.
func test_dropped_device_is_listened_for(t) -> void:
	var service := _service(t)
	var now := _clocked(service)
	var backend: FakeBackend = service.backend
	backend.picks_device = false
	_connect(service, "controller", "9", ["fc82"])
	service.stop_search()
	backend.scans.clear()
	backend.connects.clear()
	backend.disconnected.emit("9")
	now[0] = 2.0
	service._process(0.0)
	t.check(backend.scans == [["any", false]] and not service.scanning and backend.connects == ["9"], "listens, got %s %s" % [backend.scans, backend.connects])
	backend.device_found.emit("5", "Somebody's strap", -50, PackedStringArray(["180d"]))
	t.check(service.found.is_empty(), "strangers are not listed")
	now[0] = 3.0
	backend.device_found.emit("9", "Device 9", -50, PackedStringArray(["fc82"]))
	service._process(0.0)
	t.check(backend.connects == ["9", "9"], "tried as soon as it is heard")
	backend.connected.emit("9", PackedStringArray(["fc82"]))
	service._process(0.0)
	t.check(service.controller.state == "connected" and service._listen_until == -INF, "back, and quiet again")
	service.free()


## A phone comes back under a new Bluetooth address.
func test_phone_controller_changes_address(t) -> void:
	var service := _service(t)
	var now := _clocked(service)
	var backend: FakeBackend = service.backend
	backend.picks_device = false
	service.scan("controller")
	backend.device_found.emit("7", "Phone", -50, PackedStringArray(["f680"]))
	backend.connected.emit("7", PackedStringArray(["f680"]))
	service.stop_search()
	backend.disconnected.emit("7")
	now[0] = 2.0
	service._process(0.0)
	backend.connects.clear()
	backend.device_found.emit("3", "Other phone", -50, PackedStringArray(["f680"]))
	backend.device_found.emit("8", "Phone", -50, PackedStringArray(["f680"]))
	service._process(0.0)
	t.check(backend.connects == ["8"], "the phone of that name only, got %s" % [backend.connects])
	backend.connected.emit("8", PackedStringArray(["f680"]))
	t.check(service.controller.id == "8" and service.controller.state == "connected" and service.remembered.controller.id == "8"
		and service._reconnect.is_empty(), "in its slot under the new address")
	service.free()


func test_click_v2_kept_awake(t) -> void:
	for case in [["Zwift Click (right)", 2], ["Zwift Ride", 0]]:
		var service := _service(t, "controller")
		var now := _clocked(service)
		service.backend.device_found.emit("9", case[0])
		service.backend.connected.emit("9", PackedStringArray(["fc82"]))
		service.backend.writes.clear()
		for second in 60:
			now[0] += 1.0
			service._process(0.0)
		t.check(service.backend.writes.size() == case[1], "%s greeted again %d times in a minute, got %s" % [case[0], case[1], service.backend.writes])
		service.free()


func test_trainer_reconnects_during_workout(t) -> void:
	var service := _service(t)
	var now := _clocked(service)
	_granted(service)
	var backend: FakeBackend = service.backend
	var rec := RideRecorder.new()
	rec.current_path = DIR + "/current.jsonl"
	service.recorder = rec
	rec.start(200)
	var player := WorkoutPlayer.new()
	player.setup("Test", [{"duration": 600, "from": 100.0, "to": 100.0}], 200, service, rec)
	var messages := []
	service.message.connect(func(text, _kind): messages.append(text))
	var kinds := []
	service.message.connect(func(_text, kind): kinds.append(kind))
	var ride := func(seconds: int) -> void:
		for i in seconds:
			now[0] += 1.0
			if service.trainer.state == "connected":
				backend.notified.emit("1", "2ad2", _bytes([0x44, 0x00, 0xA8, 0x0C, 0xB4, 0x00, 0xC8, 0x00]))
			service._process(0.0)
			rec.tick()
	ride.call(60)
	backend.disconnected.emit("1")
	ride.call(20)
	t.check(rec.state == RideRecorder.State.PAUSED and player.elapsed == 63, "paused, workout held at %d s" % player.elapsed)
	t.check(backend.connects.size() >= 1, "reconnection attempted")
	backend.writes.clear()
	backend.connected.emit("1", PackedStringArray(["1826", "1818"]))
	t.check(service.trainer.state == "connected" and service.trainer.display_name == "KICKR", "same trainer back")
	t.check(backend.writes == [BleProtocol.request_control()], "control requested again")
	backend.notified.emit("1", "2ad9", _bytes([0x80, 0x00, 0x01]))
	t.check(backend.writes.back()[0] == BleProtocol.target_power(200)[0] and service.erg_watts == 200,
		"ERG target resent (ramping up from standstill), got %s" % [backend.writes.back()])
	t.check(messages.back() == "KICKR reconnected.", "user told, got %s" % [messages])
	t.check(kinds.back() == "ok", "KICKR reconnected. is ok, got %s" % [kinds])
	ride.call(5)
	t.check(rec.state == RideRecorder.State.RECORDING and player.elapsed == 68, "resumed where it was, at %d s" % player.elapsed)
	player.free()
	rec.free()
	service.free()


func _searching(t) -> TrainerService:
	var service := _service(t)
	service.backend.picks_device = false
	service.search()
	return service


func test_search_lists_every_kind(t) -> void:
	var service := _searching(t)
	var backend: FakeBackend = service.backend
	t.check(backend.scans.back() == ["any", false] and service.scanning, "one scan for every kind")
	backend.device_found.emit("1", "KICKR", -65, PackedStringArray(["1826"]))
	backend.device_found.emit("2", "HRM-Pro", -75, PackedStringArray(["180d"]))
	backend.device_found.emit("3", "Zwift Click", -85, PackedStringArray(["fc82"]))
	backend.device_found.emit("4", "Speaker", -50)  # old callers: no services
	backend.device_found.emit("6", "Cadence", -88, PackedStringArray(["1816"]))
	var kinds := service.found_ids().map(func(id): return service.found[id].kind)
	t.check(kinds == ["unknown", "trainer", "hr", "controller", "cadence"], "kinds by signal, got %s" % [kinds])
	t.check(backend.connects.is_empty(), "nothing connects by itself")
	backend.device_found.emit("5", "Assioma", -55, PackedStringArray(["1818"]))
	var ids := service.found_ids()
	t.check(service.found["5"].kind == "power", "a power meter has its own kind")
	t.check(ids == ["4", "5", "1", "2", "3", "6"], "stronger device inserted at its place, others keep their order, got %s" % [ids])
	service.free()


func test_search_remembered_first_and_stable(t) -> void:
	var service := _searching(t)
	service.remembered = {"hr": {"id": "2", "name": "HRM-Pro"}}
	service.search()
	service.backend.device_found.emit("1", "KICKR", -40, PackedStringArray(["1826"]))
	service.backend.device_found.emit("2", "HRM-Pro", -90, PackedStringArray(["180d"]))
	service.backend.device_found.emit("1", "KICKR", -90, PackedStringArray(["1826"]))  # seen again weaker: no move
	t.check(service.found_ids() == ["2", "1"], "remembered first, got %s" % [service.found_ids()])
	t.check(service.found["1"].rssi == -40, "first sighting kept")
	service.free()


func test_tap_strap_fills_hr_slot(t) -> void:
	var service := _searching(t)
	_granted(service)  # a trainer connected: a strap must not replace it
	service.search()
	service.backend.device_found.emit("3", "HRM-Pro", -60, PackedStringArray(["180d"]))
	service.connect_found("3")
	t.check(not service.scanning and service.found["3"].connecting, "tap stops the search, row connecting")
	service.backend.connected.emit("3", PackedStringArray(["180d"]))
	t.check(service.heart_rate.display_name == "HRM-Pro" and service.trainer.display_name == "KICKR", "strap in the hr slot")
	t.check(not service.found.has("3") and service.remembered.hr.id == "3", "row left the list, strap remembered")
	service.search()
	service.backend.device_found.emit("3", "HRM-Pro", -60, PackedStringArray(["180d"]))
	t.check(not service.found.has("3"), "connected devices are not listed")
	service.free()


func test_power_meter_beside_trainer(t) -> void:
	var service := _searching(t)
	_granted(service)
	var backend: FakeBackend = service.backend
	service.search()
	backend.device_found.emit("2", "Assioma", -60, PackedStringArray(["1818"]))
	service.connect_found("2")
	backend.connected.emit("2", PackedStringArray(["1818"]))
	t.check(service.power_meter.display_name == "Assioma" and service.trainer.display_name == "KICKR", "each in its slot")
	t.check(backend.disconnects.is_empty() and service.main_device() == service.trainer, "none dropped, got %s" % [backend.disconnects])
	_connect(service, "any", "3", ["1818", "1816"])
	t.check(service.power_meter.id == "3" and backend.disconnects == ["2"] and service.trainer.id == "1", "a second meter replaces the first only")
	service.free()


func test_unknown_device_refused(t) -> void:
	var service := _searching(t)
	var texts := []
	service.message.connect(func(text, _kind): texts.append(text))
	service.backend.device_found.emit("7", "Speaker", -50)
	service.connect_found("7")
	service.backend.failed.emit("7", "Bluetooth: timeout")
	t.check(not service.found["7"].connecting, "a failed connection leaves the row tappable")
	service.connect_found("7")
	service.backend.connected.emit("7", PackedStringArray())
	t.check(texts.back() == "Speaker is not a trainer, sensor or controller.", "got %s" % [texts])
	t.check(service.trainer == null and "7" in (service.backend as FakeBackend).disconnects, "disconnected")
	service.free()


func test_search_times_out(t) -> void:
	var service := _service(t)
	var now := _clocked(service)
	service.backend.picks_device = false
	service.search()
	now[0] = 29.0
	service._process(0.0)
	t.check(service.scanning, "still searching at 29 s")
	now[0] = 30.0
	service._process(0.0)
	t.check(not service.scanning and service.searched, "stopped after 30 s")
	service.free()


## Reconnect looks for one slot's device: left running, it kept a trainer that dropped later from being listened for.
func test_reconnect_scan_times_out(t) -> void:
	var service := _service(t)
	var now := _clocked(service)
	var backend: FakeBackend = service.backend
	backend.picks_device = false
	_connect(service, "trainer", "9", ["1826"])
	service.scan("controller")
	now[0] = 30.0
	service._process(0.0)
	t.check(not service.scanning, "stopped after 30 s")
	backend.scans.clear()
	backend.disconnected.emit("9")
	now[0] = 32.0
	service._process(0.0)
	t.check(backend.scans == [["any", false]], "listens for the dropped trainer, got %s" % [backend.scans])
	service.free()


func test_search_on_web_picks_into_slot(t) -> void:
	var service := _service(t)  # chooser backend
	service.search()
	service.backend.device_found.emit("1", "HRM-Pro")
	t.check(service.backend.connects == ["1"], "the chooser's pick connects")
	service.backend.connected.emit("1", PackedStringArray(["180d"]))
	t.check(service.heart_rate != null and service.trainer == null, "into the slot its services fit")
	service.free()


func test_signal_bars(t) -> void:
	var bars := [0, -55, -60, -65, -75, -85].map(TrainerService.signal_bars)
	t.check(bars == [0, 4, 4, 3, 2, 1], "got %s" % [bars])


func _crank(watts: int, revs: int, time: int) -> PackedByteArray:
	return _bytes([0x20, 0x00, watts & 0xFF, watts >> 8, revs & 0xFF, revs >> 8, time & 0xFF, (time >> 8) & 0xFF])


func test_stopped_cadence(t) -> void:
	var service := _service(t)
	var now := _clocked(service)
	var backend: FakeBackend = service.backend
	backend.device_found.emit("2", "Assioma")
	backend.connected.emit("2", PackedStringArray(["1818"]))
	var rec := RideRecorder.new()
	rec.current_path = DIR + "/current.jsonl"
	service.recorder = rec
	rec.start(200)
	backend.notified.emit("2", "2a63", _crank(200, 100, 1000))
	now[0] = 1.0
	backend.notified.emit("2", "2a63", _crank(200, 102, 1000 + 1365))
	t.check(absf(service.live_values().cadence - 90.0) < 0.1, "90 rpm, got %s" % service.live_values().cadence)
	now[0] = 3.4
	backend.notified.emit("2", "2a63", _crank(0, 102, 2365))
	t.check(absf(service.live_values().cadence - 90.0) < 0.1, "kept 2.4 s after the last turn")
	now[0] = 3.5
	backend.notified.emit("2", "2a63", _crank(0, 102, 2365))
	t.check(service.live_values().cadence == 0.0, "0 after 2.5 s, got %s" % service.live_values().cadence)
	service._process(0.0)
	for second in RideRecorder.AUTO_PAUSE_SECONDS:
		rec.tick()
	t.check(rec.state == RideRecorder.State.PAUSED and rec.auto_paused, "the ride pauses by itself")
	now[0] = 5.0
	backend.notified.emit("2", "2a63", _crank(200, 104, 2365 + 2048))
	t.check(service.live_values().cadence == 60.0, "turning again, got %s" % service.live_values().cadence)
	for turn in range(1, 5):  # a turn every 2 s, a packet every 0.5 s
		for quarter in 4:
			now[0] = 5.0 + turn * 2.0 + quarter * 0.5
			backend.notified.emit("2", "2a63", _crank(80, 104 + turn, 4413 + turn * 2048))
			t.check(service.live_values().cadence == 30.0, "30 rpm throughout, got %s" % service.live_values().cadence)
	rec.free()
	service.free()


func test_no_crank_data_no_cadence(t) -> void:
	var service := _service(t)
	var now := _clocked(service)
	service.backend.device_found.emit("2", "Assioma")
	service.backend.connected.emit("2", PackedStringArray(["1818"]))
	for second in 11:
		now[0] = float(second)
		service.backend.notified.emit("2", "2a63", _bytes([0x00, 0x00, 0xC8, 0x00]))
	t.check(service.live_values().power == 200 and service.live_values().cadence == null, "absent, not 0")
	service.free()


func test_zero_heart_rate_is_no_reading(t) -> void:
	var service := _service(t)
	_granted(service)
	var backend: FakeBackend = service.backend
	# flags 0x0241: no speed, power (bit 6), heart rate (bit 9)
	backend.notified.emit("1", "2ad2", _bytes([0x41, 0x02, 0xC8, 0x00, 140]))
	t.check(service.live_values().hr == 140, "140 from the trainer")
	backend.notified.emit("1", "2ad2", _bytes([0x41, 0x02, 0xC8, 0x00, 0]))
	t.check(service.live_values().hr == null and service.live_values().power == 200, "0 clears it, got %s" % service.live_values())
	service.scan("hr")
	backend.device_found.emit("3", "HRM")
	backend.connected.emit("3", PackedStringArray(["180d"]))
	backend.notified.emit("3", "2a37", _bytes([0x00, 140]))
	t.check(service.live_values().hr == 140, "140 from the strap")
	backend.notified.emit("3", "2a37", _bytes([0x00, 0]))
	t.check(service.live_values().hr == null, "8-bit 0 clears it")
	t.check(BleProtocol.parse_heart_rate(_bytes([0x01, 0, 0])) == null, "16-bit 0 too")
	service.free()


const CALIBRATION_TIMEOUT := "Calibration stopped: the trainer didn't answer. Try again."


## A granted trainer whose calibration was asked at 0 s: [service, now, messages].
func _calibrating(t) -> Array:
	var service := _service(t)
	var now := _clocked(service)
	_granted(service)
	var messages := []
	service.message.connect(func(text, kind): messages.append([text, kind]))
	service.trainer.calibrate()
	service._process(0.0)
	service.backend.writes.clear()
	return [service, now, messages]


func test_calibration_no_reply(t) -> void:
	var c := _calibrating(t)
	var service: TrainerService = c[0]
	c[1][0] = 9.9
	service._process(0.0)
	t.check(service.backend.writes.is_empty() and c[2].is_empty() and service.trainer.calibrating, "still waiting at 9.9 s")
	c[1][0] = 10.0
	service._process(0.0)
	service._process(0.0)
	t.check(c[2] == [[CALIBRATION_TIMEOUT, "error"]], "told once, got %s" % [c[2]])
	t.check(service.backend.writes == [BleProtocol.simulation(0.0, 0.0)], "mode resent, got %s" % [service.backend.writes])
	service.free()


func test_calibration_slow(t) -> void:
	var c := _calibrating(t)
	var service: TrainerService = c[0]
	var news := {1: ["2ad9", [0x80, 0x13, 0x01, 0x80, 0x0C, 0x10, 0x0E]], 100: ["2ada", [0x14, 0x04]], 200: ["2ada", [0x14, 0x02]]}
	for second in range(1, 211):
		c[1][0] = float(second)
		if news.has(second):
			service.backend.notified.emit("1", news[second][0], _bytes(news[second][1]))
		service._process(0.0)
	t.check(service.trainer.calibration == "Calibration done" and c[2].is_empty(), "done without an error, got %s" % [c[2]])
	service.free()


func test_calibration_goes_silent(t) -> void:
	var c := _calibrating(t)
	var service: TrainerService = c[0]
	c[1][0] = 5.0
	service.backend.notified.emit("1", "2ad9", _bytes([0x80, 0x13, 0x01, 0x80, 0x0C, 0x10, 0x0E]))
	service._process(0.0)
	c[1][0] = 124.9
	service._process(0.0)
	t.check(service.trainer.calibrating and c[2].is_empty(), "still waiting 119.9 s after the reply")
	c[1][0] = 125.0
	service._process(0.0)
	t.check(not service.trainer.calibrating and c[2] == [[CALIBRATION_TIMEOUT, "error"]], "ends 120 s after the reply, got %s" % [c[2]])
	service.free()


func test_calibration_dropped_trainer(t) -> void:
	var c := _calibrating(t)
	var service: TrainerService = c[0]
	service.backend.disconnected.emit("1")
	for second in range(1, 130):
		c[1][0] = float(second)
		service._process(0.0)
	t.check(c[2] == [["KICKR disconnected.", "warn"]], "only the disconnection, got %s" % [c[2]])
	service.free()


func test_calibration_while_held(t) -> void:
	var service := _service(t)
	var now := _clocked(service)
	service.backend.device_found.emit("1", "KICKR")
	service.backend.connected.emit("1", PackedStringArray(["1826"]))
	service.backend.notified.emit("1", "2ad9", _bytes([0x80, 0x00, 0x05]))
	service.trainer.calibrate()
	service._process(0.0)
	now[0] = 10.0
	service._process(0.0)
	service.backend.notified.emit("1", "2ad9", _bytes([0x80, 0x00, 0x01]))
	t.check(not service.backend.writes.has(BleProtocol.spin_down()), "no late spin-down")
	t.check(service.backend.writes.back() == BleProtocol.simulation(0.0, 0.0), "the mode is sent instead")
	service.free()


## What the desktop backend sends when a trainer leaves a command unanswered.
func test_stalled_trainer(t) -> void:
	var service := _service(t)
	var now := _clocked(service)
	_granted(service)
	var backend: FakeBackend = service.backend
	var messages := []
	service.message.connect(func(text, _kind): messages.append(text))
	backend.connects.clear()
	backend.disconnected.emit("1")
	backend.failed.emit("1", "Bluetooth: Characteristic 2ad9 not found.")
	t.check(messages == ["KICKR disconnected."], "told once, got %s" % [messages])
	now[0] = 1.9
	service._process(0.0)
	t.check(backend.connects.is_empty(), "not before 2 s")
	now[0] = 2.0
	service._process(0.0)
	service._process(0.0)
	t.check(backend.connects == ["1"], "one request 2 s later, got %s" % [backend.connects])
	service.free()


## Scans for kind, picks a device named after its id and connects it.
func _connect(service: TrainerService, kind: String, id: String, services: Array) -> void:
	service.scan(kind)
	service.backend.device_found.emit(id, "Device " + id)
	service.backend.connected.emit(id, PackedStringArray(services))


## A Cycling Speed and Cadence packet: crank only, or with wheel data before it.
func _csc(revs: int, time: int, wheel := false) -> PackedByteArray:
	var b := _bytes([0x03, 9, 0, 0, 0, 1, 0] if wheel else [0x02])
	b.append_array(_bytes([revs & 0xFF, revs >> 8, time & 0xFF, time >> 8]))
	return b


func _meter(service: TrainerService, power: int) -> void:
	service.backend.notified.emit("2", "2a63", _bytes([0x00, 0x00, power & 0xFF, power >> 8]))


const WHEEL_ONLY := [0x01, 9, 0, 0, 0, 1, 0]


func test_speed_cadence_measurement(t) -> void:
	t.check(BleProtocol.parse_speed_cadence(_csc(10, 1024)) == {"speed_only": false, "crank_revs": 10, "crank_time": 1024}, "crank only")
	t.check(BleProtocol.parse_speed_cadence(_csc(10, 1024, true)) == {"speed_only": false, "crank_revs": 10, "crank_time": 1024}, "wheel and crank")
	t.check(BleProtocol.parse_speed_cadence(_bytes(WHEEL_ONLY)) == {"speed_only": true}, "wheel only")
	t.check(BleProtocol.parse_speed_cadence(_csc(10, 1024, true).slice(0, 9)) == {"speed_only": false}, "truncated: no crank data")
	t.check(BleProtocol.parse_speed_cadence(PackedByteArray()) == {}, "empty")
	var a := BleProtocol.parse_speed_cadence(_csc(65535, 65000))
	var b := BleProtocol.parse_speed_cadence(_csc(1, 65000 + 1365 - 65536))
	t.check(absf(BleProtocol.crank_cadence(a, b) - 90.0) < 0.1, "90 rpm across both wraps, got %s" % BleProtocol.crank_cadence(a, b))


func test_reading_freshness(t) -> void:
	var service := _service(t)
	var now := _clocked(service)
	_granted(service)
	_pedal(service, 85, 200)
	now[0] = 2.9
	service.backend.notified.emit("1", "2ad9", _bytes([0x80, 0x11, 0x01]))
	t.check(service.trainer.reading("power", now[0]) == 200, "kept at 2.9 s")
	now[0] = 3.0
	t.check(service.trainer.reading("power", now[0]) == null and service.live_values().power == null, "a command's reply is not data")
	_pedal(service, 85, 210)
	t.check(service.trainer.reading("power", now[0]) == 210, "back on the next packet")
	service.backend.disconnected.emit("1")
	t.check(service.trainer.reading("power", now[0]) == null, "null once disconnected")
	service.free()


func test_trainer_with_cycling_power(t) -> void:
	var service := _service(t)
	_granted(service)
	var backend: FakeBackend = service.backend
	t.check(backend.subscriptions.has("2a63") and backend.subscriptions.has("2ad2"), "both read, got %s" % [backend.subscriptions])
	backend.notified.emit("1", "2ad2", _bytes([0x00, 0x00, 0xA8, 0x0C]))  # speed alone
	backend.notified.emit("1", "2a63", _bytes([0x00, 0x00, 180, 0]))
	t.check(service.live_values().power == 180 and service.controllable(), "180 W from Cycling Power, still controllable")
	_pedal(service, 85, 200)
	backend.notified.emit("1", "2a63", _crank(204, 100, 1000))
	backend.notified.emit("1", "2a63", _crank(204, 102, 2365))
	t.check(service.live_values().power == 200 and service.live_values().cadence == 85.0, "bike data wins, got %s" % service.live_values())
	service.free()


func test_cadence_sensor(t) -> void:
	for wheel in [false, true]:
		var service := _service(t)
		var now := _clocked(service)
		_connect(service, "any", "4", ["1816"])
		var backend: FakeBackend = service.backend
		t.check(service.cadence_sensor.kind_label() == "speed or cadence sensor" and backend.subscriptions == ["2a5b"], "in the cadence slot")
		backend.notified.emit("4", "2a5b", _csc(100, 1000, wheel))
		now[0] = 1.0
		backend.notified.emit("4", "2a5b", _csc(102, 2365, wheel))
		t.check(absf(service.live_values().cadence - 90.0) < 0.1, "90 rpm, got %s" % service.live_values().cadence)
		for second in [2.0, 3.0]:
			now[0] = second
			backend.notified.emit("4", "2a5b", _csc(102, 2365, wheel))
		t.check(absf(service.live_values().cadence - 90.0) < 0.1, "kept 2 s after the last turn")
		for second in [4.0, 6.0, 8.0]:
			now[0] = second
			backend.notified.emit("4", "2a5b", _csc(102, 2365, wheel))
			t.check(service.live_values().cadence == 0.0, "0 while it repeats itself, not absent, got %s" % service.live_values().cadence)
		service.free()


func test_speed_only_sensor(t) -> void:
	var service := _service(t)
	_granted(service)
	_connect(service, "any", "4", ["1816"])
	var changes := [0]
	service.cadence_sensor.state_changed.connect(func(): changes[0] += 1)
	for i in 2:
		service.backend.notified.emit("4", "2a5b", _bytes(WHEEL_ONLY))
	_pedal(service, 85, 200)
	t.check(service.cadence_sensor.kind_label() == "speed only" and changes[0] == 1, "says so once, got %d" % changes[0])
	t.check(service.live_values().cadence == 85.0 and service.live_values().speed == 9.0, "live values are the trainer's")
	service.backend.notified.emit("4", "2a5b", _csc(100, 1000, true))
	service.backend.notified.emit("4", "2a5b", _bytes(WHEEL_ONLY))
	t.check(service.cadence_sensor.kind_label() == "speed or cadence sensor" and changes[0] == 2, "crank data settles it")
	service.free()


func test_power_meter_with_speed_cadence(t) -> void:
	var service := _service(t)
	_connect(service, "any", "2", ["1818", "1816"])
	t.check(service.power_meter != null and (service.backend as FakeBackend).subscriptions == ["2a63"], "one crank counter, got %s" % [service.backend.subscriptions])
	service.free()


func test_slot_from_services(t) -> void:
	var service := _service(t)
	var texts := []
	service.message.connect(func(text, _kind): texts.append(text))
	_connect(service, "power", "1", ["1826", "1818"])
	t.check(service.trainer.id == "1" and service.power_meter == null and texts.is_empty(), "FTMS through a power scan is the trainer")
	_connect(service, "trainer", "3", ["180d"])
	t.check(service.heart_rate == null and texts == ["Device 3 is not a trainer or power meter."], "a strap is refused, got %s" % [texts])
	_connect(service, "any", "3", ["180d", "1816"])
	t.check(service.heart_rate.id == "3" and service.cadence_sensor == null, "a strap that measures speed stays a strap")
	service.free()


func test_every_kind_remembered_and_reconnected(t) -> void:
	var service := _service(t)
	var now := _clocked(service)
	service.backend.picks_device = false
	var backend: FakeBackend = service.backend
	var services := {"trainer": ["1826"], "power": ["1818"], "hr": ["180d"], "cadence": ["1816"], "controller": ["fc82"]}
	var id := 0
	for kind in services:
		id += 1
		service.remembered[kind] = {"id": str(id), "name": kind}
	service.connect_remembered()
	service._process(0.0)
	t.check(backend.connects == ["1", "2", "3", "4", "5"], "all five tried at start, got %s" % [backend.connects])
	for kind in services:
		backend.connected.emit(service.remembered[kind].id, PackedStringArray(services[kind]))
	for kind in services:
		var before = service.device(kind)
		t.check(before != null and before.id == service.remembered[kind].id, "%s in its slot" % kind)
		backend.disconnected.emit(before.id)
		backend.connects.clear()
		now[0] += 2.0
		service._process(0.0)
		t.check(backend.connects == [before.id], "%s retried" % kind)
		backend.connected.emit(before.id, PackedStringArray(services[kind]))
		t.check(service.device(kind) != before and service.device(kind).state == "connected", "%s back in its slot" % kind)
	t.check(JsonFile.read(service.devices_path).size() == 5, "all five saved")
	service.free()


func test_old_power_meter_moves(t) -> void:
	for at_start in [true, false]:
		var service := _service(t)
		_clocked(service)
		service.backend.picks_device = false
		service.remembered = {"trainer": {"id": "2", "name": "Assioma"}}
		var texts := []
		service.message.connect(func(text, _kind): texts.append(text))
		if at_start:
			service.connect_remembered()
			service._process(0.0)
		else:
			service.scan("trainer")
			service.backend.device_found.emit("2", "Assioma")
		t.check(service.backend.connects == ["2"], "tried, got %s" % [service.backend.connects])
		service.backend.connected.emit("2", PackedStringArray(["1818"]))
		t.check(service.trainer == null and service.power_meter.id == "2" and texts.is_empty(), "the power meter, quietly: %s" % [texts])
		t.check(JsonFile.read(service.devices_path) == {"power": {"id": "2", "name": "Assioma"}}, "remembered there only, got %s" % service.remembered)
		service.free()
	var web := _service(t)  # ids restart at 1 in every session
	web.remembered = {"trainer": {"id": "2", "name": "KICKR"}}
	_connect(web, "any", "2", ["1818"])
	t.check(web.remembered.trainer.name == "KICKR" and web.remembered.power.name == "Device 2", "another device's entry stays")
	web.free()


## A trainer at 200 W and 85 rpm with a power meter, a cadence sensor and a strap: [service, now].
func _all_sensors(t) -> Array:
	var service := _service(t)
	var now := _clocked(service)
	_granted(service)
	_connect(service, "any", "2", ["1818"])
	_connect(service, "any", "3", ["180d"])
	_connect(service, "any", "4", ["1816"])
	return [service, now]


func test_merged_readings(t) -> void:
	var all := _all_sensors(t)
	var service: TrainerService = all[0]
	var now: Array = all[1]
	var backend: FakeBackend = service.backend
	var rec := RideRecorder.new()
	rec.current_path = DIR + "/current.jsonl"
	service.recorder = rec
	rec.start(200)
	# flags 0x0244: speed, cadence, power, heart rate
	var trainer_sends := func(): backend.notified.emit("1", "2ad2", _bytes([0x44, 0x02, 0xA8, 0x0C, 170, 0, 200, 0, 140]))
	trainer_sends.call()
	backend.notified.emit("2", "2a63", _crank(210, 100, 1000))
	backend.notified.emit("4", "2a5b", _csc(100, 1000))
	now[0] = 1.0
	trainer_sends.call()
	backend.notified.emit("2", "2a63", _crank(210, 102, 1000 + 1396))  # 88 rpm
	backend.notified.emit("4", "2a5b", _csc(102, 2365))  # 90 rpm
	backend.notified.emit("3", "2a37", _bytes([0x00, 150]))
	var v := service.live_values()
	t.check(v.power == 210 and absf(v.cadence - 90.0) < 0.1 and v.hr == 150 and v.speed == 9.0, "the sensors win, got %s" % v)
	service._process(0.0)
	rec.tick()
	now[0] = 3.9
	trainer_sends.call()
	t.check(service.live_values().power == 210, "still the meter at 2.9 s")
	now[0] = 4.0
	v = service.live_values()
	t.check(v.power == 200 and v.cadence == 85.0 and v.hr == 140, "the trainer's after 3 s, got %s" % v)
	t.check(not service.is_quiet(), "not quiet while the trainer covers")
	service._process(0.0)
	rec.tick()
	backend.notified.emit("2", "2a63", _crank(220, 104, 1000 + 1396 * 2))
	v = service.live_values()
	t.check(v.power == 220 and absf(v.cadence - 88.0) < 0.1, "the meter is back, and its cadence covers for the sensor, got %s" % v)
	backend.notified.emit("4", "2a5b", _csc(104, 2365 + 1365))
	backend.notified.emit("3", "2a37", _bytes([0x00, 151]))
	v = service.live_values()
	t.check(absf(v.cadence - 90.0) < 0.1 and v.hr == 151, "sensor and strap back, got %s" % v)
	service._process(0.0)
	rec.tick()
	t.check(rec.ride.samples.power == [210, 200, 220], "recorded the same, got %s" % [rec.ride.samples.power])
	now[0] = 7.0
	t.check(service.is_quiet() and service.live_values().power == null, "quiet once neither sends")
	service.disconnect_kind("trainer")
	backend.disconnected.emit("2")
	t.check(service.is_quiet(), "and when the meter dropped")
	rec.free()
	service.free()


func test_power_meter_and_simulated_trainer(t) -> void:
	var service := _service(t)
	var now := _clocked(service)
	var backend: FakeBackend = service.backend
	_connect(service, "any", "2", ["1818"])
	service.use_simulated()
	t.check(service.power_meter == null and backend.disconnects == ["2"], "simulated replaces the meter")
	_connect(service, "any", "2", ["1818"])
	_meter(service, 210)
	t.check(service.trainer == null and service.main_device() == service.power_meter and service.live_values().power == 210, "and the meter replaces it")
	backend.disconnected.emit("2")
	service.use_simulated()
	backend.connects.clear()
	for second in 60:
		now[0] += 1.0
		service._process(0.0)
	t.check(backend.connects.is_empty(), "its retries stop, got %s" % [backend.connects])
	_connect(service, "any", "4", ["1816"])
	service.trainer.effort = 80
	service.trainer._update()
	var power = service.live_values().power
	backend.notified.emit("4", "2a5b", _csc(100, 1000))
	backend.notified.emit("4", "2a5b", _csc(101, 2024))  # 60 rpm
	service._process(0.0)
	t.check(service.live_values().cadence == 80 and service.live_values().power == power, "the pretend cadence stays, got %s" % service.live_values())
	service.free()


func test_erg_with_separate_sensors(t) -> void:
	var all := _all_sensors(t)
	var service: TrainerService = all[0]
	var now: Array = all[1]
	var backend: FakeBackend = service.backend
	service.set_mode(TrainerService.Mode.ERG)
	service.set_erg(200)
	t.check(backend.writes.back() == BleProtocol.target_power(100), "100 W at standstill")
	backend.notified.emit("4", "2a5b", _csc(0, 0))
	for second in range(1, 12):  # 60 rpm from the sensor alone; the trainer sends no cadence (flags 0x0040)
		now[0] = float(second)
		backend.notified.emit("1", "2ad2", _bytes([0x40, 0x00, 0xA8, 0x0C, 200, 0]))
		_meter(service, 210)
		backend.notified.emit("4", "2a5b", _csc(second, second * 1024))
		service._process(0.0)
		if second == 1:
			t.check(backend.writes.back() == BleProtocol.target_power(100), "still 100 W on the first turn")
	t.check(backend.writes.back() == BleProtocol.target_power(200) and service.live_values().power == 210, "200 W asked, 210 W shown")
	backend.writes.clear()
	for second in range(12, 20):  # the sensor's battery dies
		now[0] = float(second)
		_meter(service, 210)
		service._process(0.0)
	t.check(service.live_values().cadence == null and backend.writes.is_empty(), "the target stays, got %s" % [backend.writes])
	t.check(backend.written_ids.all(func(id): return id == "1"), "only the trainer is written to")
	backend.disconnected.emit("1")
	backend.connected.emit("1", PackedStringArray(["1826"]))
	backend.notified.emit("1", "2ad9", _bytes([0x80, 0x00, 0x01]))
	t.check(backend.writes.back() == BleProtocol.target_power(100), "a trainer that comes back eases in, got %s" % [backend.writes.back()])
	service.free()


## The log's lines without their times.
func _log(backend: BleBackend) -> Array:
	var lines := Array(backend.ble_log.to_bytes().get_string_from_utf8().split("\n", false))
	return lines.filter(func(l): return l.get_slice(" ", 0).is_valid_float()).map(func(l): return l.substr(l.find(" ") + 1))


func test_ble_log_is_bounded(t) -> void:
	var ble_log := BleLog.new()
	ble_log.add("first")
	ble_log.received("1", "2ad2", _bytes([0x44, 0x00, 0xA8, 0x0C, 0xB4, 0x00, 0xFA, 0x00]))
	var text := ble_log.to_bytes().get_string_from_utf8()
	t.check(not text.contains("left out here"), "a short log is whole")
	t.check(text.begins_with("Roulibrr %s Bluetooth log\nSystem: %s" % [ProjectSettings.get_setting("application/config/version"), OS.get_name()]), "header: " + text.left(80))
	for i in 100000:
		ble_log.received("1", "2ad2", _bytes([0x44, 0x00, 0xA8, 0x0C, 0xB4, 0x00, 0xFA, 0x00]))
	ble_log.add("last")
	var bytes := ble_log.to_bytes()
	text = bytes.get_string_from_utf8()
	t.check(bytes.size() < 2500000 and bytes.size() > BleLog.CHUNK_BYTES, "%d bytes" % bytes.size())
	t.check(text.contains(" first\n") and text.ends_with(" last\n") and text.count("left out here") == 1, "beginning, one gap and end")


func test_ble_log_session_order(t) -> void:
	var service := _service(t)
	var backend: FakeBackend = service.backend
	var now := [0.0]
	service.clock = func(): return now[0]
	_granted(service)
	backend.notified.emit("1", "2ad9", _bytes([0x80, 0x11, 0x03]))  # rejected
	backend.disconnected.emit("1")
	for at in [2.0, 6.0, 14.0]:
		now[0] = at
		service._process(0.0)
		if at < 14.0:
			backend.failed.emit("1", "Bluetooth: Could not connect")
	backend.connected.emit("1", PackedStringArray(["1826", "1818"]))
	var lines := _log(backend)
	var at := -1
	for expected in ["scan trainer", "found d1 \"KICKR\"", "connect d1", "connected d1 1826,1818", "subscribe d1 2ad2",
			"> d1 2ad9 00", "< d1 2ad9 800001", "> d1 2ad9 07", "> d1 2ad9 11", "< d1 2ad9 801103", "disconnected d1",
			"connect d1", "failed d1 Bluetooth: Could not connect", "connect d1", "failed d1 Bluetooth: Could not connect",
			"connect d1", "connected d1 1826,1818"]:
		var next := at + 1
		while next < lines.size() and not lines[next].begins_with(expected):
			next += 1
		t.check(next < lines.size(), "%s is missing after line %d of\n%s" % [expected, at, "\n".join(lines)])
		at = next
	service.free()


## Each platform has its own _init, which must call the base's. The web one needs a browser, so its source is read.
func test_ble_log_hears_every_platform(t) -> void:
	for backend in [NativeBleBackend.new(), AndroidBleBackend.new()]:
		backend.connected.emit("1", PackedStringArray(["1826"]))
		backend.notified.emit("1", "2ad9", _bytes([0x80, 0x00, 0x01]))
		var text := "\n".join(_log(backend))
		t.check(text.contains("connected d1 1826") and text.contains("< d1 2ad9 800001"), "incoming events are logged, got %s" % text)
		backend.free()
	t.check(FileAccess.get_file_as_string("res://scripts/web_ble_backend.gd").contains("func _init() -> void:\n\tsuper()"), "web calls super()")


## A retry can overlap the connection the rider asked for, so "connected" comes twice.
func test_connected_twice_keeps_the_link(t) -> void:
	var service := _service(t, "hr")
	service.backend.device_found.emit("1", "Polar H10")
	service.backend.connected.emit("1", PackedStringArray(["180d"]))
	var strap := service.heart_rate
	service.backend.connected.emit("1", PackedStringArray(["180d"]))
	t.check((service.backend as FakeBackend).disconnects.is_empty() and service.heart_rate == strap, "the strap stays connected")
	t.check(service.remembered.hr.name == "Polar H10", "and keeps its name, got %s" % service.remembered.hr.name)
	var now := [100.0]
	service.clock = func(): return now[0]
	service.backend.disconnected.emit("1")
	service.connect_found("1")
	var attempts: int = (service.backend as FakeBackend).connects.size()
	now[0] = 110.0
	service._retry_dropped()
	t.check((service.backend as FakeBackend).connects.size() == attempts, "the retry waits while the rider's own attempt runs")
	service.backend.connected.emit("1", PackedStringArray(["180d"]))
	t.check(service.heart_rate != strap and service.heart_rate.state == "connected", "a real reconnection still works")
	service.free()


func test_ble_log_masks_heart_rate_and_long_messages(t) -> void:
	for sample in [["2a37", [0x10, 142, 0xA0, 0x01], "10xxxxxx"], ["2a37", [0x11, 142, 0, 0xA0, 0x01], "11xxxxxxxx"],
			["2A37", [0x00, 142], "00xx"], ["2a37", [], ""],
			["2ad2", [0x44, 0x02, 0xA8, 0x0C, 0xB4, 0x00, 0xFA, 0x00, 142], "4402a80cb400fa00xx"],
			["2ad2", [0x01, 0x07, 1, 0, 2, 0, 3, 142, 9, 9], "01070100020003xx0909"],  # energy before, more after
			["2ad2", [0x44, 0x00, 0xA8, 0x0C, 0xB4, 0x00, 0xFA, 0x00], "4400a80cb400fa00"],
			["2ad2", [0x44, 0x02, 0xA8, 0x0C, 0xB4], "4402a80cb4"],
			["2ad9", range(12), "000102030405060708090a0b"], ["2a63", range(12), "000102030405060708090a0b"],
			["2a5b", range(11), "000102030405060708090a"], ["2ada", [0x14, 0x02], "1402"],
			["0002", range(40), "00010203040506070809… (40 bytes)"], ["0004", range(10), "00010203040506070809"]]:
		t.check(BleLog._payload(sample[0], _bytes(sample[1])) == sample[2], "%s %s gives %s" % [sample[0], sample[1], BleLog._payload(sample[0], _bytes(sample[1]))])


func test_ble_log_names(t) -> void:
	var names := {"Florian's KICKR CORE 5A3F": "… KICKR CORE …", "Marie": "…", "Tacx Flux 2 12345": "Tacx Flux 2 …",
		"MarieKICKR": "…", "KICKR-Marie": "KICKR …", "KICKR_CORE_Marie": "KICKR CORE …", "HRM-Dual:123456": "HRM Dual …",
		"KICKR L 2 T": "KICKR …", "Jérôme’s Polar H10 98765432": "… Polar H10 …", "ASSIOMA12345L": "…", "": "",
		"Marie\"\n1.000 kickr": "… kickr", "Suito-T": "Suito T", "Zwift Click": "Zwift Click", "Bluetooth device": "Bluetooth device"}
	for device_name in names:
		var got := BleLog.new().mask_name(device_name)
		t.check(got == names[device_name], "%s gives %s" % [device_name, got])


func test_ble_log_ids(t) -> void:
	var ble_log := BleLog.new()
	var linux := "hci0/dev_AA_BB_CC_DD_EE_01"
	var macos := "5F8A6C1E-0B1D-4E52-9C37-3D0A5E1B7F42"
	ble_log.found("1", "Web")
	ble_log.found(linux, "AA Florian's KICKR 5A3F")  # "AA" must not break an address up
	ble_log.found("11:22:33:44:55:66", "Zoé")
	ble_log.found(macos, "Neo")
	ble_log.disconnected(linux)
	ble_log.connected(linux, PackedStringArray(["1826"]))
	for sample in [["Characteristic 0x1826 not found (status 1).", "Characteristic 0x1826 not found (status 1)."],
			["no " + linux, "no d2"], ["/org/bluez/hci1/dev_aa_bb_cc_dd_ee_01 gone", "/org/bluez/hci1/dev_d2 gone"],
			["AA:BB:CC:DD:EE:01 added", "d2 added"], ["aa-bb-cc-dd-ee-01", "d2"], ["aabbccddee01!", "d2!"], ["AABB.CCDD.EE01", "d2"],
			["aa bb cc dd ee 01", "d2"], ["at 112233445566", "at d3"], [macos.to_lower(), "d4"], [macos.replace("-", ""), "d4"],
			["unknown 99:88:77:66:55:44, 0:1a:7d:da:71:13", "unknown …, …"], ["E621E1F8-C36C-495A-93FC-0C247A3E6E5F", "…"],
			["\"Florian's KICKR 5A3F\" and ZOÉ\nfailed", "\"…'s KICKR …\" and … failed"], ["for FLORIAN_KICKR", "for …_KICKR"]]:
		ble_log.failed(linux, sample[0])
		var line: String = ble_log.to_bytes().get_string_from_utf8().split("\n", false)[-1]
		t.check(line.ends_with(" failed d2 " + sample[1]), "%s gives %s" % [sample[0], line])
	var text := ble_log.to_bytes().get_string_from_utf8().to_lower()
	t.check(text.contains(" connected d2 1826"), "the label stays after a reconnection")
	for secret in ["aa_bb", "bb:cc", "aabb", "5f8a6c1e", "7f42", "florian", "5a3f", "zoé", "11:22"]:
		t.check(not text.contains(secret), secret + " is in the log")


func test_ble_log_has_no_rider_data(t) -> void:
	var service := _service(t, "any")
	var backend: FakeBackend = service.backend
	backend.picks_device = false
	RouteLibrary.selected = RouteLibrary.load_route(Demo.CLIMB)
	var route_name: String = RouteLibrary.selected.name
	for device in [["AA:BB:CC:DD:EE:01", "Clothilde KICKR", "1826"], ["AA:BB:CC:DD:EE:02", "Clothilde Polar", "180d"]]:
		backend.device_found.emit(device[0], device[1])
		service.connect_found(device[0])
		backend.connected.emit(device[0], PackedStringArray([device[2]]))
	backend.notified.emit("AA:BB:CC:DD:EE:01", "2ad9", _bytes([0x80, 0x00, 0x01]))
	backend.notified.emit("AA:BB:CC:DD:EE:01", "2ad2", _bytes([0x44, 0x02, 0xA8, 0x0C, 0xB4, 0x00, 0xFA, 0x00, 0xB7]))
	backend.notified.emit("AA:BB:CC:DD:EE:02", "2a37", _bytes([0x10, 0xB7, 0xC3, 0x01]))
	service.set_road_grade(7.0, 5.0)
	var text := "\n".join(_log(backend))
	t.check(text.contains("< d2 2a37 10xxxxxx") and text.contains("< d1 2ad2 4402a80cb400fa00xx"), "both logged: " + text)
	for secret in ["Clothilde", route_name, "AA:BB", "AA_BB", "b7", "c301"]:
		t.check(not text.containsn(secret), "%s is in\n%s" % [secret, text])
	RouteLibrary.selected = null
	service.free()


func test_ble_log_file_name(t) -> void:
	var name := ActivityExport.file_name(1796144700, 60, "txt", "bluetooth-log")
	t.check(name == "bluetooth-log-2026-12-01-1805.txt", "got " + name)


func _hex(text: String) -> PackedByteArray:
	return text.replace(" ", "").hex_decode()


## Page 25 of a Tacx: cadence 255 and power 4095 mean invalid.
func _tacx_data(cadence: int, power: int, weight_wanted := false) -> PackedByteArray:
	var b := _bytes([0xA4, 9, 0x4E, 5, 0x19, 1, cadence, 0, 0, power & 0xFF, power >> 8 | (0x40 if weight_wanted else 0), 0x30, 0])
	for i in 12:
		b[12] ^= b[i]
	return b


## A connected Tacx without FTMS, its rider pedalling, with a clock.
func _tacx(t, kind := "trainer") -> Array:
	var service := _service(t, kind)
	var now := _clocked(service)
	service.backend.device_found.emit("1", "Tacx Vortex")
	service.backend.connected.emit("1", PackedStringArray(["fec1", "1818"]))
	return [service, now]


## Runs seconds of 0.05 s frames. Returns the pages sent as [time, page number, frame].
func _tacx_ride(service: TrainerService, now: Array, seconds: float, cadence := 90, frame := func(): pass) -> Array:
	var backend: FakeBackend = service.backend
	var sent := []
	for i in roundi(seconds / 0.05):
		now[0] += 0.05
		backend.notified.emit("1", "fec2", _tacx_data(cadence, 200 if cadence else 0))
		var before := backend.writes.size()
		service._process(0.0)
		frame.call()
		for b in backend.writes.slice(before):
			sent.append([now[0], b[4], b])
	return sent


func _pages(sent: Array) -> Array:
	return sent.map(func(s): return s[1])


func test_fec_parsing(t) -> void:
	for sample in [["A4 09 4E 05 10 19 04 00 00 00 FF 24 30", {"speed": 0.0}], ["A4 09 4E 05 10 19 04 00 28 23 FF 24 3B", {"speed": 9.0}],
			["A4 09 4E 05 19 01 5A 00 00 FA 00 30 6E", {"cadence": 90.0, "power": 250, "weight_wanted": false}],
			["A4 09 4E 05 19 01 5A 00 00 FA 40 30 2E", {"cadence": 90.0, "power": 250, "weight_wanted": true}],
			["A4 09 4E 05 19 01 FF 00 00 FF 0F 30 00", {"weight_wanted": false}],
			["A4 09 4E 05 10 19 04 00 FF FF 00 24 00", {}], ["A4 09 4E 05 10 19 04 00 FF FF 8E 24 00", {"hr": 142}],
			["A4 09 4E 05 19 01 5A 00 00 FA 00 30", {}], ["A5 09 4E 05 19 01 5A 00 00 FA 00 30 6E", {}],
			["A4 09 4E 05 50 01 5A 00 00 FA 00 30 6E", {}], ["", {}]]:
		var got := BleProtocol.parse_fec(_hex(sample[0]))
		t.check(got == sample[1], "%s gives %s, got %s" % [sample[0], sample[1], got])


func test_fec_messages(t) -> void:
	for sample in [[BleProtocol.fec_target_power(225), "A4 09 4F 05 31 FF FF FF FF FF 84 03 AE"],
			[BleProtocol.fec_track(0.0), "A4 09 4F 05 33 FF FF FF FF 20 4E 50 EA"],
			[BleProtocol.fec_track(4.0), "A4 09 4F 05 33 FF FF FF FF B0 4F 50 7B"],
			[BleProtocol.fec_track(-3.0), "A4 09 4F 05 33 FF FF FF FF F4 4C 50 3C"],
			[BleProtocol.fec_wind(0.0), "A4 09 4F 05 32 FF FF FF FF 14 7F 64 DA"],
			[BleProtocol.fec_weight(85.0), "A4 09 4F 05 37 4C 1D FF 8F 0C 46 00 BB"]]:
		var got := BleProtocol.fec_message(sample[0])
		t.check(got == _hex(sample[1]), "%s, got %s" % [sample[1], got.hex_encode()])
	t.check(BleProtocol.fec_wind(10.0)[6] == 127 + 36, "36 km/h of headwind")


func test_tacx_trainer(t) -> void:
	for kind in ["trainer", "power"]:
		var service: TrainerService = _tacx(t, kind)[0]
		t.check(service.controllable() and service.power_meter == null and service.gears_active(), "the trainer, through a %s scan" % kind)
		t.check(service.trainer.kind_label() == "controllable trainer" and not service.trainer.can_calibrate, "controlled, not calibrated here")
		var backend: FakeBackend = service.backend
		t.check(backend.subscriptions == ["fec2", "2a63"], "got %s" % [backend.subscriptions])
		service._process(0.0)
		t.check(backend.written_to == ["fec3"], "no FTMS bytes, got %s" % [backend.written_to])
		service.free()
	var both := []
	for services in [["1826"], ["1826", "fec1"]]:
		var service := _service(t)
		var now := _clocked(service)
		service.backend.device_found.emit("1", "Flux 2")
		service.backend.connected.emit("1", PackedStringArray(services))
		service.backend.notified.emit("1", "2ad9", _bytes([0x80, 0x00, 0x01]))
		for i in 40:
			now[0] += 0.25
			_pedal(service, 90, 200)
			service._process(0.0)
		service.set_erg(200)
		both.append([service.backend.subscriptions, service.backend.writes, service.backend.written_to, service.trainer.can_calibrate])
		service.free()
	t.check(both[0] == both[1] and both[0][3], "FTMS only when it has both, got %s" % [both])


func test_tacx_live_data(t) -> void:
	var tacx := _tacx(t)
	var service: TrainerService = tacx[0]
	var now: Array = tacx[1]
	var backend: FakeBackend = service.backend
	backend.notified.emit("1", "fec2", _tacx_data(255, 4095))
	backend.notified.emit("1", "2a63", _bytes([0x00, 0x00, 180, 0]))
	t.check(service.live_values().power == 180, "power from Cycling Power when the messages have none")
	backend.notified.emit("1", "fec2", _tacx_data(255, 250))
	t.check(service.live_values().power == 250 and service.live_values().cadence == null, "250 W, no cadence, got %s" % service.live_values())
	backend.notified.emit("1", "fec2", _tacx_data(90, 200))
	backend.notified.emit("1", "2a63", _bytes([0x00, 0x00, 204, 0]))
	backend.notified.emit("1", "fec2", _hex("A4 09 4E 05 10 19 04 00 28 23 8E 24 4A"))
	var values := service.live_values()
	t.check(values == {"power": 200, "cadence": 90.0, "speed": 9.0, "hr": 142}, "got %s" % values)
	backend.notified.emit("1", "fec2", _tacx_data(50, 100).slice(0, 12))
	backend.notified.emit("1", "fec2", _tacx_data(50, 100).slice(1))
	t.check(service.live_values() == values, "unreadable messages change nothing")
	now[0] = 3.0
	t.check(service.live_values().power == null, "absent after 3 s")
	service.free()


func test_tacx_commands(t) -> void:
	var tacx := _tacx(t)
	var service: TrainerService = tacx[0]
	var now: Array = tacx[1]
	var backend: FakeBackend = service.backend
	service.set_virtual_shifting(false)
	service.set_grade_difficulty(1.0)
	var sent := _tacx_ride(service, now, 1.0)
	t.check(_pages(sent).slice(0, 3) == [0x32, 0x33, 0x37], "wind, road, weight, got %s" % [_pages(sent)])
	var road := func(): service.set_road_grade(4.0, 5.0)
	sent = _tacx_ride(service, now, 10.0, 90, road)
	t.check(_pages(sent).all(func(p): return p == 0x33), "then the road only, got %s" % [_pages(sent)])
	t.check(sent.back()[2] == BleProtocol.fec_message(BleProtocol.fec_track(4.0)), "4 %%, got %s" % [sent.back()])
	# ERG replaces a road still waiting, and the wind comes back after it.
	service.trainer.set_simulation(7.0, 0.0)
	service.trainer.set_erg(225)
	t.check(service.trainer._waiting == {0x31: BleProtocol.fec_target_power(225)}, "the target only, got %s" % [service.trainer._waiting])
	service.trainer.set_simulation(3.0, 0.0)
	t.check(service.trainer._waiting.keys() == [0x32, 0x33], "the wind again after ERG, got %s" % [service.trainer._waiting])
	service.trainer.set_simulation(3.0, 2.0)
	sent = _tacx_ride(service, now, 0.5)
	t.check(sent[0][2] == BleProtocol.fec_message(BleProtocol.fec_wind(2.0)), "the latest wind, got %s" % [sent])
	# Quick shifts
	service.set_virtual_shifting(true)
	sent = _tacx_ride(service, now, 3.0, 90, road)
	for i in 5:
		service.shift(1)
		sent.append_array(_tacx_ride(service, now, 0.05, 90, road))
	sent.append_array(_tacx_ride(service, now, 1.0, 90, road))
	var last := snappedf(TrainerService.gear_grade(service.gear, service.real_ratio(), 5.0, service.rider_mass_kg, 4.0), 0.01)
	t.check(sent.back()[2] == BleProtocol.fec_message(BleProtocol.fec_track(last)), "the last gear's %s %%, got %s" % [last, sent.back()])
	for i in range(1, sent.size()):
		t.check(sent[i][0] - sent[i - 1][0] >= 0.249, "at least 0.25 s apart, got %s" % [sent[i][0] - sent[i - 1][0]])
	t.check(backend.written_to.all(func(c): return c == "fec3"), "all on fec3")
	service.free()


## The service asks a Tacx for the same targets and grades as an FTMS trainer.
func test_tacx_same_as_ftms(t) -> void:
	var asked := []
	for fec in [true, false]:
		var service := _service(t)
		var now := _clocked(service)
		if fec:
			service.backend.device_found.emit("1", "Tacx")
			service.backend.connected.emit("1", PackedStringArray(["fec1", "1818"]))
		else:
			_granted(service)
		var list := []
		for i in 160:
			now[0] += 0.25
			var cadence := 0 if i in range(40, 60) else 90
			if fec:
				service.backend.notified.emit("1", "fec2", _tacx_data(cadence, 200 if cadence else 0))
				service.backend.notified.emit("1", "fec2", _bytes([0xA4, 9, 0x4E, 5, 0x10, 0x19, 4, 0, 0x28, 0x23, 0xFF, 0x24, 0x3B]))  # 9 m/s, as _pedal
			else:
				_pedal(service, cadence, 200 if cadence else 0)
			if i == 80:
				service.shift(3)
			if i == 100:
				service.set_mode(TrainerService.Mode.ERG)
				service.set_erg(220)
			service._process(0.0)
			if i < 100:
				service.set_road_grade(6.0, 5.0)
			if fec:
				var page: PackedByteArray = service.trainer._mode_page
				list.append(["erg", page.decode_u16(6) / 4] if page[0] == 0x31 else ["sim", page.decode_u16(5) - 20000])
			else:
				var b: PackedByteArray = service.backend.writes.back()
				list.append(["erg", b.decode_s16(1)] if b[0] == BleProtocol.OP_TARGET_POWER else ["sim", b.decode_s16(3)])
		asked.append(list)
		service.free()
	t.check(asked[0] == asked[1] and asked[0].back() == ["erg", 220], "same commands, got\n%s\n%s" % asked)


func test_tacx_repeats(t) -> void:
	var tacx := _tacx(t)
	var service: TrainerService = tacx[0]
	var now: Array = tacx[1]
	var backend: FakeBackend = service.backend
	var rec := RideRecorder.new()
	rec.current_path = DIR + "/current.jsonl"
	service.recorder = rec
	rec.start(200)
	_tacx_ride(service, now, 1.0)
	service.hold_power([], 200)
	_tacx_ride(service, now, 8.0)
	var target := BleProtocol.fec_message(BleProtocol.fec_target_power(120))
	var sent := _tacx_ride(service, now, 10.0)
	t.check(sent.size() in [4, 5, 6] and sent.all(func(s): return s[2] == target), "an unchanged 120 W every 2 s, got %s" % [sent])
	rec.pause()
	sent = _tacx_ride(service, now, 10.0)
	var flat := BleProtocol.fec_message(BleProtocol.fec_track(0.0))
	var roads := sent.filter(func(s): return s[2] == flat)
	t.check(roads.size() in [4, 5, 6] and not _pages(sent).has(0x31), "paused: the flat road comes again, got %s" % [sent])
	rec.resume()
	sent = _tacx_ride(service, now, 1.0)
	t.check(_pages(sent).has(0x31), "the target is back, got %s" % [_pages(sent)])
	service.release_power()
	_tacx_ride(service, now, 1.0)
	sent = _tacx_ride(service, now, 10.0)
	t.check(sent.size() in [4, 5, 6] and _pages(sent).all(func(p): return p == 0x33), "after ERG only the road, got %s" % [_pages(sent)])
	backend.disconnected.emit("1")
	backend.writes.clear()
	for i in 200:
		now[0] += 0.05
		service._process(0.0)
	t.check(backend.writes.is_empty(), "nothing to a dropped trainer, got %s" % [backend.writes])
	rec.finish()
	rec.discard_current()
	rec.free()
	service.free()
	# An FTMS trainer gets an unchanged target once.
	service = _riding(t)[0]
	now = _clocked(service)
	service.set_mode(TrainerService.Mode.ERG)
	for i in 60:
		now[0] += 0.25
		_pedal(service, 90, 200)
		service._process(0.0)
	service.backend.writes.clear()
	for i in 60:
		now[0] += 0.25
		_pedal(service, 90, 200)
		service._process(0.0)
	t.check(service.backend.writes.is_empty(), "no repeat over FTMS, got %s" % [service.backend.writes])
	service.free()


func test_tacx_reconnects_in_erg(t) -> void:
	var tacx := _tacx(t)
	var service: TrainerService = tacx[0]
	var now: Array = tacx[1]
	service.set_mode(TrainerService.Mode.ERG)
	service.set_erg(200)
	_tacx_ride(service, now, 8.0)
	service.backend.disconnected.emit("1")
	now[0] += 5.0
	service.backend.connected.emit("1", PackedStringArray(["fec1", "1818"]))
	var sent := _tacx_ride(service, now, 8.0)
	t.check(_pages(sent).has(0x37), "the weight again, got %s" % [_pages(sent)])
	t.check(sent.back()[2] == BleProtocol.fec_message(BleProtocol.fec_target_power(200)), "200 W again, got %s" % [sent.back()])
	service.free()


func test_tacx_weight(t) -> void:
	var tacx := _tacx(t)
	var service: TrainerService = tacx[0]
	var now: Array = tacx[1]
	var backend: FakeBackend = service.backend
	var weights := func(sent: Array) -> Array: return sent.filter(func(s): return s[1] == 0x37).map(func(s): return s[2])
	service.rider_mass_kg = 85.0
	var sent := _tacx_ride(service, now, 12.0)
	t.check(weights.call(sent) == [_hex("A4 09 4F 05 37 4C 1D FF 8F 0C 46 00 BB")], "85 kg once, got %s" % [weights.call(sent)])
	service.set_trainer_mass(75.0)
	sent = _tacx_ride(service, now, 2.0)
	t.check(weights.call(sent) == [BleProtocol.fec_message(BleProtocol.fec_weight(75.0))], "the trainer mass, got %s" % [weights.call(sent)])
	service.free()
	tacx = _tacx(t)
	service = tacx[0]
	now = tacx[1]
	backend = service.backend
	for i in 100:
		backend.notified.emit("1", "fec2", _tacx_data(90, 200, true))
		service._process(0.0)
		now[0] += 0.25
	t.check(backend.writes.filter(func(b): return b[4] == 0x37).size() == 3, "3 times in 25 s when always asked")
	service.free()
	service = _riding(t)[0]
	service._process(0.0)
	t.check(service.backend.written_to.all(func(c): return c == "2ad9"), "none to an FTMS trainer")
	service.free()


func test_ble_log_tacx(t) -> void:
	for sample in [["fec2", "a4094e0519015a0000fa00306e", "a4094e0519015a0000fa00306e"],
			["fec3", "a4094f0533ffffffffb04f507b", "a4094f0533ffffffffb04f507b"],
			["fec2", "a4094e051019040028238e244a", "a4094e05101904002823xx24xx"],
			["fec3", "a4094f05374c1dff8f0c4600bb", "a4094f0537xxxxffxxxx4600xx"],
			["fec2", "a4094e055101020311223344aa", "a4094e0551010203xxxxxxxxxx"],
			["fec3", "a4094f05374c", "a4094f0537xx"], ["fec2", "a409", "a409"], ["fec2", "", ""],
			["fec2", "a4094e0519015a0000fa00306ea409", "a4094e0519015a0000fa00306e… (15 bytes)"]]:
		var got := BleLog._payload(sample[0], sample[1].hex_decode())
		t.check(got == sample[2], "%s gives %s, got %s" % [sample[1], sample[2], got])


## The actions of a run of OpenBikeControl messages.
func _obc_actions(messages: Array) -> Array:
	var buttons := ObcButtons.new()
	return messages.map(func(m): return buttons.read(_bytes(m), false)).filter(func(a): return a != "")


func test_obc_decoding(t) -> void:
	var held := [0x01, 0x01, 0x01]
	for sample in [[[held], ["harder"]], [[[0x01, 0x01, 0x01, 0x30, 0x01, 0x14, 0x01]], ["harder"]],
			[[held, [0x01, 0x30, 0x01]], ["harder"]], [[held, held, held, [0x01, 0x01, 0x00]], ["harder"]],
			[[held, [0x01, 0x01, 0x00], held], ["harder", "harder"]],
			[[[0x01, 0x40, 0x80], [0x01, 0x40, 0x90]], ["camera:126"]], [[held, [0x01, 0x35, 0x01]], ["harder", "lap"]],
			[[held, [0x01, 0x35, 0x01, 0x02]], ["harder", "lap"]]]:
		t.check(_obc_actions(sample[0]) == sample[1], "%s gives %s, got %s" % [sample[0], sample[1], _obc_actions(sample[0])])
	var actions := {0x01: "harder", 0x02: "easier", 0x30: "harder", 0x31: "easier", 0x33: "pause", 0x34: "resume", 0x35: "lap", 0x40: "camera",
		0x32: "skip_now", 0x36: "previous", 0x38: "erg", 0x39: "break", 0x3C: "cruise", 0x44: "hud", 0x45: "map",
		0x24: "screenshot", 0x16: "menu", 0x10: "harder", 0x11: "easier"}
	for id in actions:
		t.check(_obc_actions([[0x01, id, 0x01]]) == [actions[id]], "0x%02x is %s" % [id, actions[id]])
	for nothing in [[], [0x00, 0x00], [0x04, 0x01, 0x01], [0x01], [0x01, 0x01], [0x01, 0x1B, 0x94],
			[0x01, 0x03, 0x01], [0x01, 0x3C, 0x05]]:
		t.check(_obc_actions([nothing]) == [], "%s does nothing" % [nothing])


## Values: a gear, a view and a power go with the action; looking follows its button.
func test_obc_values(t) -> void:
	for sample in [[[[0x01, 0x03, 0x0D], [0x01, 0x03, 0x0E], [0x01, 0x03, 0x0E], [0x01, 0x03, 0x00]], ["gear:12", "gear:13"]],
			[[[0x01, 0x01, 0x01, 0x03, 0x0D]], ["gear:12"]], [[[0x01, 0x3C, 0x32]], ["cruise:250"]],
			[[[0x01, 0x40, 0x03]], ["camera:1"]], [[[0x01, 0x32, 0x01, 0x32, 0x00]], ["skip_now"]],
			[[[0x01, 0x32, 0x01], [0x01, 0x32, 0x00]], ["skip_now"]]]:
		t.check(_obc_actions(sample[0]) == sample[1], "%s gives %s, got %s" % [sample[0], sample[1], _obc_actions(sample[0])])
	var buttons := ObcButtons.new()
	for step in [[0x1C, 0xBF, 0.5], [0x1C, 0xFF, 0.5], [0x1C, 0x01, 0.5], [0x12, 0x01, 0.5], [0x1C, 0x80, -1.0], [0x12, 0x00, 0.0],
			[0x1C, 0x02, -1.0], [0x1C, 0x00, 0.0], [0x13, 0x01, 1.0], [0x13, 0x00, 0.0]]:
		t.check(buttons.read(_bytes([0x01, step[0], step[1]]), false) == "" and is_equal_approx(buttons.look, step[2]),
			"0x%02x %d looks %s, got %s" % [step[0], step[1], step[2], buttons.look])


func test_obc_menu(t) -> void:
	var buttons := ObcButtons.new()
	t.check(buttons.read(_bytes([0x01, 0x01, 0x01, 0x14, 0x01]), false) == "harder" and buttons.menu == "ui_accept", "one press, a ride action and a menu one")
	buttons.read(_bytes([0x01, 0x14, 0x01]), false)
	t.check(buttons.menu == "", "still held: no second press")
	for id in ObcButtons.MENU:
		buttons = ObcButtons.new()
		buttons.read(_bytes([0x01, id, 0x01]), false)
		t.check(buttons.menu == ObcButtons.MENU[id], "0x%02x is %s" % [id, ObcButtons.MENU[id]])
	buttons = ObcButtons.new()
	buttons.read(_bytes([0x01, 0x14, 0x01, 0x12, 0x01]), true)
	buttons.read(_bytes([0x01, 0x14, 0x01, 0x12, 0x01]), false)
	t.check(buttons.menu == "" and buttons.look == 0.0, "held at connection does nothing, even repeated")


## The app information names exactly the ids that do something.
func test_obc_used_ids(t) -> void:
	var used := []
	for id in range(1, 256):
		var buttons := ObcButtons.new()
		var acts := buttons.read(_bytes([0x01, id, 0x32]), false) != "" or buttons.menu != "" or buttons.look != 0.0
		if acts:
			used.append(id)
	var told := ObcButtons.used_ids()
	told.sort()
	t.check(told == used and told.size() == 26, "%s are told, %s act" % [told, used])
	for id in [0x04, 0x05, 0x18, 0x19, 0x1A, 0x1B, 0x20, 0x21, 0x37, 0x3A, 0x3B, 0x46, 0x50, 0x51, 0x52]:
		t.check(not id in told, "0x%02x has nothing to act on" % id)


## A press goes to the ride or to the menus, never both; looking stops with the ride and with the controller.
func test_obc_riding(t) -> void:
	var obc := _obc(t, ["f680"])
	var service: TrainerService = obc[0]
	var menus := []
	var looks := []
	service.menu_pressed.connect(func(what): menus.append(what))
	service.look_changed.connect(func(amount): looks.append(amount))
	obc[1][0] = 2.0
	var press := func(id: int):
		for state in [1, 0]:
			service.backend.notified.emit("7", "f681", _bytes([0x01, id, state]))
	press.call(0x14)
	press.call(0x13)
	t.check(menus == ["ui_accept", "ui_right"] and not 1.0 in looks, "outside a ride, menus only: %s %s" % [menus, looks])
	service.riding = true
	menus.clear()
	looks.clear()
	press.call(0x14)
	press.call(0x13)
	t.check(menus == [] and looks == [1.0, 0.0], "in a ride, the view only: %s %s" % [menus, looks])
	service.backend.notified.emit("7", "f681", _bytes([0x01, 0x1C, 0xFE]))
	service.riding = false
	t.check(looks.back() == 0.0, "leaving the ride looks ahead")
	service.riding = true
	service.backend.notified.emit("7", "f681", _bytes([0x01, 0x1C, 0x02]))
	service.backend.disconnected.emit("7")
	t.check(looks.slice(-2) == [-1.0, 0.0], "so does a lost controller: %s" % [looks])
	service.free()


func _vibrations(backend: FakeBackend) -> Array:
	return range(backend.writes.size()).filter(func(i): return backend.written_to[i] == "f682").map(func(i): return Array(backend.writes[i]))


func test_obc_vibration(t) -> void:
	var obc := _obc(t, ["f680"])
	var service: TrainerService = obc[0]
	var now: Array = obc[1]
	var backend: FakeBackend = service.backend
	var texts := []
	service.message.connect(func(text, _kind): texts.append(text))
	service.gear = 23
	service.shift(1)
	t.check(_vibrations(backend).is_empty(), "a normal shift doesn't vibrate")
	now[0] = 100.0
	service.shift(1)
	service.gear = 1
	service.shift(-1)
	t.check(_vibrations(backend) == [[3, 6, 0, 0], [3, 6, 0, 0]], "the last gear does, both ways: %s" % [_vibrations(backend)])
	now[0] = 110.0
	backend.failed.emit("7", "Bluetooth: late")
	t.check(texts == ["Bluetooth: late"] and service.controller.can_vibrate, "a later failure is shown")
	service.vibrate(ObcButtons.SUCCESS)
	now[0] = 111.0
	backend.failed.emit("7", "Bluetooth: Characteristic f682 not found.")
	service.vibrate(ObcButtons.SUCCESS)
	t.check(texts.size() == 1 and _vibrations(backend).size() == 3, "a refusal is not told and ends them")
	now[0] = 200.0
	backend.disconnected.emit("7")
	backend.connected.emit("7", PackedStringArray(["f680"]))
	t.check(service.controller.can_vibrate, "connected again, it is asked again")
	service.vibrate(ObcButtons.SUCCESS)
	now[0] = 205.0
	backend.disconnected.emit("7")
	backend.connected.emit("7", PackedStringArray(["f680"]))
	service.vibrate(ObcButtons.SUCCESS)
	t.check(_vibrations(backend).size() == 4 and not service.controller.can_vibrate, "one that dropped after it is not")
	now[0] = 210.0
	backend.notified.emit("7", "f681", _bytes([0x01, 0x35, 0x01]))
	t.check(obc[2] == ["lap"], "and its buttons work")
	service.free()
	for services in [["fc82"], ["1826", "f680"]]:
		service = _obc(t, services, "any")[0]
		service.vibrate(ObcButtons.SUCCESS)
		t.check(_vibrations(service.backend).is_empty(), "%s never vibrates" % [services])
		service.free()


func test_obc_app_info(t) -> void:
	var info := ObcButtons.app_info("0.3.0")
	var want := "040108726f756c6962727205302e332e301a".hex_decode()
	want.append_array(PackedByteArray(ObcButtons.used_ids()))
	t.check(want.size() == 44 and info == want, "44 bytes, got %s" % info.hex_encode())
	var long := ObcButtons.app_info("x".repeat(40))
	t.check(long[11] == 32 and long.slice(12, 44).get_string_from_utf8() == "x".repeat(32) and long[44] == 26, "a long version is cut to 32 bytes")


## A service with an OpenBikeControl device connected at 0 s: [service, clock, actions].
func _obc(t, services: Array, kind := "controller") -> Array:
	var service := _service(t)
	var now := _clocked(service)
	var actions := []
	service.control_pressed.connect(func(a): actions.append(a))
	_connect(service, kind, "7", services)
	return [service, now, actions]


func _obc_info() -> PackedByteArray:
	return ObcButtons.app_info(ProjectSettings.get_setting("application/config/version"))


func test_obc_controller_slot(t) -> void:
	for kind in ["controller", "any"]:
		var service: TrainerService = _obc(t, ["f680"], kind)[0]
		var backend: FakeBackend = service.backend
		t.check(service.controller != null and service.controller.kind_label() == "OpenBikeControl controller", "%s: in the controller slot" % kind)
		t.check(backend.subscriptions == ["f681"] and backend.written_to == ["f683"] and backend.writes == [_obc_info()],
			"%s: buttons, then the app info only, got %s %s" % [kind, backend.subscriptions, backend.writes])
		t.check(service.remembered.controller == {"id": "7", "name": "Device 7"}, "%s: remembered" % kind)
		_connect(service, "any", "9", ["fc82"])
		t.check(service.controller is ZwiftController and backend.disconnects == ["7"], "%s: a Zwift controller replaces it" % kind)
		_connect(service, "any", "7", ["f680", "fc82"])
		t.check(not service.controller is ZwiftController and backend.disconnects == ["7", "9"], "%s: with both services, the open one" % kind)
		service.free()


func test_obc_held_at_connection(t) -> void:
	var obc := _obc(t, ["f680"])
	var service: TrainerService = obc[0]
	var now: Array = obc[1]
	var actions: Array = obc[2]
	service.backend.failed.emit("7", "Bluetooth: Could not write: refused")
	for start in [0.0, 100.0]:
		if start:
			service.backend.disconnected.emit("7")
			now[0] = start
			service.backend.connected.emit("7", PackedStringArray(["f680"]))
		actions.clear()
		for step in [[0.2, 1], [0.5, 1], [1.5, 1], [1.8, 0]]:
			now[0] = start + step[0]
			service.backend.notified.emit("7", "f681", _bytes([0x01, 0x33, step[1]]))
		t.check(actions.is_empty(), "held at connection does nothing, got %s" % [actions])
		now[0] = start + 2.0
		service.backend.notified.emit("7", "f681", _bytes([0x01, 0x33, 0x01]))
		t.check(actions == ["pause"], "the next press does, got %s" % [actions])
	service.free()
	obc = _obc(t, ["f680"])
	obc[1][0] = 2.0
	obc[0].backend.notified.emit("7", "f681", _bytes([0x01, 0x33, 0x01]))
	t.check(obc[2] == ["pause"], "a first press counts")
	obc[0].free()


## A smart bike with buttons (the Stages SB200) is controlled like any trainer, and its buttons act.
func test_obc_trainer(t) -> void:
	for kind in ["trainer", "any", "controller"]:  # it may be listed as a controller
		var obc := _obc(t, ["1826", "1818", "f680"], kind)
		var service: TrainerService = obc[0]
		var now: Array = obc[1]
		var actions: Array = obc[2]
		var backend: FakeBackend = service.backend
		var texts := []
		service.message.connect(func(text, _kind): texts.append(text))
		t.check(service.trainer != null and service.controller == null and service.trainer.kind_label() == "controllable trainer", "%s: the trainer" % kind)
		t.check(backend.subscriptions == ["2ad2", "2ad9", "2ada", "2a63", "f681"] and backend.writes == [_bytes([0x00]), _obc_info()],
			"%s: control first, then the buttons, got %s %s" % [kind, backend.subscriptions, backend.writes])
		for what in ["subscribe", "write"]:
			backend.failed.emit("7", "Bluetooth: Could not %s: refused" % what)
		t.check(texts.size() == 2 and service.trainer.state == "connected" and backend.disconnects.is_empty(), "%s: a refusal is only told" % kind)
		backend.notified.emit("7", "2ad9", _bytes([0x80, 0x00, 0x01]))
		service.set_mode(TrainerService.Mode.ERG)
		service.set_erg(200)
		t.check(service.trainer._control == "granted" and backend.writes.back() == BleProtocol.target_power(100), "%s: and ERG works" % kind)
		backend.notified.emit("7", "f681", _bytes([0x01, 0x01, 0x01]))  # held at connection
		now[0] = 1.5
		_connect(service, "any", "8", ["f680"])
		t.check(service.trainer.id == "7" and service.controller.id == "8", "%s: a separate controller too" % kind)
		now[0] = 3.0
		var sent := backend.writes.size()
		for message in [[0x01, 0x01, 0x01], [0x01, 0x01, 0x00], [0x01, 0x01, 0x01, 0x30, 0x01], [0x01, 0x30, 0x02]]:
			backend.notified.emit("7", "f681", _bytes(message))
		backend.notified.emit("8", "f681", _bytes([0x01, 0x35, 0x01]))
		t.check(actions == ["harder", "lap"] and backend.writes.size() == sent, "%s: one action per press from each, got %s" % [kind, actions])
		service.free()


## A trainer that leaves the button setup unanswered is dropped by the backend: it must not be, time after time.
func test_obc_trainer_dropped_by_its_buttons(t) -> void:
	var obc := _obc(t, ["1826", "f680"], "trainer")
	var service: TrainerService = obc[0]
	var now: Array = obc[1]
	var backend: FakeBackend = service.backend
	for step in [[10.0, false], [100.0, true]]:  # dropped early, then after a normal ride
		now[0] = step[0]
		backend.disconnected.emit("7")
		backend.subscriptions.clear()
		backend.connected.emit("7", PackedStringArray(["1826", "f680"]))
		t.check(service.trainer.state == "connected" and "2ad9" in backend.subscriptions and ("f681" in backend.subscriptions) == step[1],
			"dropped at %s s, back with %s" % [step[0], backend.subscriptions])
	service.free()


func test_ble_log_obc(t) -> void:
	for sample in [["f683", _obc_info()], ["f681", _bytes(range(1, 14))]]:
		t.check(BleLog._payload(sample[0], sample[1]) == sample[1].hex_encode(), sample[0] + " is logged in full")
	t.check(BleLog.new().mask_name("Marie's OpenBikeControl") == "… OpenBikeControl", "its name is known")
