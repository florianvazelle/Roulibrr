extends SceneTree
## Headless check that the ride world builds in stages: godot --headless -s tests/world_load_check.gd
## The world reports rising progress, rides nothing before it is loaded, and can be freed mid-load.

const SENTINEL_GRADE := 99.0

var failures := 0


func _initialize() -> void:
	await process_frame
	var recorder: RideRecorder = root.get_node("Recorder")
	recorder.current_path = "user://tests/world_load/current.jsonl"  # never touch the rider's own ride files
	ClimbBests.dir = "user://tests/world_load"
	DirAccess.make_dir_recursive_absolute(ClimbBests.dir)
	var trainer: TrainerService = root.get_node("Trainer")
	Demo.prepare("climb", trainer)
	Demo.active = false  # a demo ride starts recording by itself
	await _check_stages(recorder, trainer)
	await _check_freed_mid_load()
	await _check_trainer_road(recorder, trainer)
	await _check_cover()
	_check_reduced_motion()
	print("%d failure(s)" % failures)
	quit(1 if failures else 0)


func _check_stages(recorder: RideRecorder, trainer: TrainerService) -> void:
	trainer.road_grade = SENTINEL_GRADE  # the world must not send a grade before it is loaded
	trainer.trainer.effort = 150  # pedalling all through the load must not start the ride early
	trainer.trainer._update()
	var fractions: Array[float] = []
	var world = load("res://scenes/free_ride.tscn").instantiate()  # untyped: FreeRideWorld names autoloads
	world.load_progress.connect(func(fraction: float, label: String):
		fractions.append(fraction)
		if label.is_empty():
			_fail("stage %.2f has no label" % fraction))
	var done := [false]
	world.loaded.connect(func(): done[0] = true)
	root.add_child(world)
	for i in 600:
		if done[0]:
			break
		if world.distance != 0.0 or recorder.state != RideRecorder.State.IDLE or trainer.road_grade != SENTINEL_GRADE:
			_fail("the ride moved, recorded or sent a grade before loading ended")
			break
		await process_frame
	if not done[0]:
		_fail("never loaded")
	if not world.is_loaded:
		_fail("loaded emitted but is_loaded is false")
	var rises := 0
	for k in range(1, fractions.size()):
		if fractions[k] < fractions[k - 1]:
			_fail("progress went back from %.2f to %.2f" % [fractions[k - 1], fractions[k]])
		elif fractions[k] > fractions[k - 1]:
			rises += 1
	if rises < 6 or fractions.is_empty() or fractions.back() != 1.0:
		_fail("expected at least 6 rising steps ending at 1.0, got %s" % [fractions])
	await process_frame
	if trainer.road_grade == SENTINEL_GRADE:
		_fail("no grade sent once loaded")
	var weight: float = root.get_node("Profile").data.weight_kg
	if not is_equal_approx(trainer.rider_mass_kg, weight + BikeCatalog.weight(RiderLook.load_look().bike)):
		_fail("mass %.1f kg is not the rider weight %.1f kg plus the chosen bike" % [trainer.rider_mass_kg, weight])
	for i in 10:
		await process_frame
	if recorder.state != RideRecorder.State.RECORDING:
		_fail("pedalling did not start the ride once loaded")
	world._hud._do_action("fast")
	if world._fast:
		_fail("the fast move works without the debug view")
	world._hud._do_action("debug")
	world._hud._do_action("fast")
	var before: float = world.distance
	world._process(1.0)
	if world.distance - before < 99.0 or recorder.latest.speed > 25.0 or world._climb_timed:
		_fail("fast move: %.0f m in 1 s, %.1f m/s recorded, climb timed %s" % [world.distance - before, recorder.latest.speed, world._climb_timed])
	recorder.finish()
	recorder.discard_current()
	trainer.trainer.effort = 0
	trainer.trainer._update()
	world.queue_free()
	await process_frame


func _check_freed_mid_load() -> void:
	var world = load("res://scenes/free_ride.tscn").instantiate()
	var steps := [0]
	world.load_progress.connect(func(_f, _l): steps[0] += 1)
	world.loaded.connect(func(): _fail("a world freed mid-load still emitted loaded"))
	root.add_child(world)
	while steps[0] < 2:
		await process_frame
	world.queue_free()
	for i in 10:
		await process_frame


## With "Reduce motion" on, the bar jumps straight to each value.
func _check_reduced_motion() -> void:
	var profile: Node = root.get_node("Profile")
	var was: bool = profile.data.reduce_motion
	profile.data.reduce_motion = true  # this run only, never saved
	UI._cover_for(self)
	UI._show_progress(0.5, "x")
	if UI._loading_bar.value != 0.5:
		_fail("with reduce motion the bar did not jump to 0.5")
	profile.data.reduce_motion = was


## UI.go keeps its cover, with the route name, up until the world has loaded; a menu screen uncovers at once.
func _check_cover() -> void:
	UI.go(self, "free_ride")
	var cover: ColorRect = UI._cover
	var world = null
	var named := false  # seen while loading: a slow frame can end the fade before the loop below does
	for i in 600:
		await process_frame
		named = named or (cover.visible and UI._loading.visible and not UI._loading_title.text.is_empty())
		world = current_scene if current_scene and current_scene.has_signal("loaded") else null
		if world and world.is_loaded:
			break
		if world and not cover.visible:
			_fail("the cover lifted before the world loaded")
			return
	if world == null or not world.is_loaded:
		_fail("the ride never loaded through UI.go")
		return
	if not named:
		_fail("no route name on the loading cover")
	if await _frames_until_uncovered(cover) > 60:
		_fail("the cover stayed up after the world loaded")
	UI.go(self, "history_screen")
	await process_frame
	if UI._loading.visible:
		_fail("loading content shown for a menu screen")
	if await _frames_until_uncovered(cover) > 120:
		_fail("a menu screen did not uncover at once")


func _frames_until_uncovered(cover: ColorRect) -> int:
	for i in 300:
		if not cover.visible:
			return i
		await process_frame
	return 300


func _fail(message: String) -> void:
	failures += 1
	printerr("FAIL: " + message)


## Records what a Bluetooth trainer would receive.
class FakeBackend extends BleBackend:
	var writes := []

	func is_available() -> bool:
		return true

	func _write(_id: String, _service: String, _characteristic: String, bytes: PackedByteArray) -> void:
		writes.append(bytes)


## A Bluetooth trainer on a climb gets simulation grades only, flat while paused and once the ride is left.
func _check_trainer_road(recorder: RideRecorder, trainer: TrainerService) -> void:
	RouteLibrary.selected = RouteLibrary.load_route(Demo.CLIMB)  # the freed worlds cleared it
	RouteLibrary.selected_id = Demo.CLIMB
	var backend := FakeBackend.new()
	var bike := BleDevice.new(backend, "1", "KICKR", PackedStringArray([BleProtocol.FTMS]))
	bike.on_notified(BleProtocol.CONTROL_POINT, PackedByteArray([0x80, 0x00, 0x01]))
	trainer.disconnect_kind("trainer")
	trainer.trainer = bike
	trainer.virtual_shifting = false  # the variable, not the setter: nothing is saved
	trainer.grade_difficulty = 1.0
	trainer.trainer_mass_kg = 0.0
	trainer.max_grade = 20.0
	bike.values = {"power": 250, "cadence": 90.0}
	bike._seen = {"power": INF, "cadence": INF}  # never goes quiet
	var world = load("res://scenes/free_ride.tscn").instantiate()
	root.add_child(world)
	await world.loaded
	world.distance = 2000.0
	backend.writes.clear()
	await create_timer(3.5).timeout
	var road: float = world.route.grade_at(world.distance)
	if road < 3.0 or absf(_last_grade(backend) - road) > 2.0:
		_fail("on a %.1f %% climb the trainer got %.2f %%" % [road, _last_grade(backend)])
	trainer.virtual_shifting = true
	trainer.gear = 22
	await create_timer(1.2).timeout
	if _last_grade(backend) < road + 2.0:
		_fail("a hard gear on %.1f %% sent %.2f %%" % [road, _last_grade(backend)])
	trainer.virtual_shifting = false
	recorder.pause()
	await create_timer(1.2).timeout
	if recorder.state != RideRecorder.State.PAUSED or _last_grade(backend) != 0.0:
		_fail("paused on a climb sent %.2f %%" % _last_grade(backend))
	recorder.resume()
	await create_timer(1.2).timeout
	if _last_grade(backend) < 3.0:
		_fail("resumed on a climb sent %.2f %%" % _last_grade(backend))
	recorder.finish()
	recorder.discard_current()
	world.queue_free()
	await create_timer(1.2).timeout
	if _last_grade(backend) != 0.0:
		_fail("left the trainer on %.2f %%" % _last_grade(backend))
	if backend.writes.any(func(b): return b[0] != BleProtocol.OP_SIMULATION):
		_fail("a free ride sent something other than a grade")
	trainer.trainer = null
	backend.free()


func _last_grade(backend: FakeBackend) -> float:
	return backend.writes.back().decode_s16(3) / 100.0 if backend.writes else NAN
