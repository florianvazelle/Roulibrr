extends SceneTree
## Headless check that the ride world builds in stages: godot --headless -s tests/world_load_check.gd
## The world reports rising progress, rides nothing before it is loaded, and can be freed mid-load.

const SENTINEL_GRADE := 99.0

var failures := 0


func _initialize() -> void:
	await process_frame
	RiderDefaults.use(root)
	var recorder: RideRecorder = root.get_node("Recorder")
	recorder.current_path = "user://tests/world_load/current.jsonl"  # never touch the rider's own ride files
	ClimbBests.dir = "user://tests/world_load"
	RideHistory.dir = "user://tests/world_load/rides"  # progress (the rider's look) reads rides from here
	DirAccess.make_dir_recursive_absolute(ClimbBests.dir)
	RideHistory.dir = "user://tests/world_load/rides"
	var trainer: TrainerService = root.get_node("Trainer")
	Demo.prepare("climb", trainer)
	Demo.active = false  # a demo ride starts recording by itself
	await _check_stages(recorder, trainer)
	await _check_freed_mid_load()
	await _check_trainer_road(recorder, trainer)
	await _check_cover()
	_check_reduced_motion()
	await _check_camera()
	await _check_ghost(recorder, trainer)
	await _check_ghost_race(recorder, trainer)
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


## Every view but first person has the rider in the middle from side to side: before, in and after a sharp corner, and
## at both ends, where there is no road for the camera to stand on.
func _check_camera() -> void:
	load("res://scripts/route_library.gd").selected = Route.from_points(
		[[45.0, 6.0, 0.0], [45.0018, 6.0, 0.0], [45.0018, 6.00254, 0.0]], "Corner")
	var world = load("res://scenes/free_ride.tscn").instantiate()
	root.add_child(world)
	if not world.is_loaded:
		await world.loaded
	world.set_process(false)
	var middle: Vector2 = world._camera.get_viewport().get_visible_rect().size / 2.0
	for view in world.VIEWS.size():
		if view == world.FIRST_PERSON:
			continue
		world.show_view(view)
		for d in [0.0, 150.0, 195.0, 200.0, 210.0, world.route.distance]:
			world.distance = d
			world._place(true)
			var rider: Vector3 = world._rider.global_position + Vector3.UP
			var at: Vector2 = world._camera.unproject_position(rider)
			if world._camera.is_position_behind(rider) or absf(at.x - middle.x) > 2.0 or absf(at.y - middle.y) > middle.y * 0.6:
				_fail("%s does not look at the rider at %.0f m: %s" % [world.VIEWS[view][0], d, at])
	world.queue_free()
	await process_frame


func _open_world(route: Route, id: String) -> Node:
	RouteLibrary.selected = route
	RouteLibrary.selected_id = id
	var world = load("res://scenes/free_ride.tscn").instantiate()
	root.add_child(world)
	if not world.is_loaded:
		await world.loaded
	return world


func _pedal(trainer: TrainerService, rpm: int) -> void:
	trainer.trainer.effort = rpm
	trainer.trainer._update()


## The best saved ride is replayed beside the rider: at the start line, on the clock, still while paused, away for a
## sprint, only over road that is built, in place when a ride is continued, and never in the demo.
func _check_ghost(recorder: RideRecorder, trainer: TrainerService) -> void:
	Demo.prepare("climb", trainer)
	Demo.active = false
	_pedal(trainer, 0)
	var route := RouteLibrary.selected
	var best := RideRecorder.new_ride(1000, 200)
	for t in int(route.distance / 10.0):
		RideRecorder.append_sample(best, {"t": t, "speed": 10.0, "cadence": 80, "power": 200})
	best.route = route.name
	best.route_id = Demo.CLIMB
	RideMetrics.finalize(best)
	RideHistory.save(best)
	var world = await _open_world(route, Demo.CLIMB)
	await process_frame
	await process_frame
	if not world._rival.visible or world._rival_distance != 0.0 or not world._hud._ghost_gap.is_visible_in_tree():
		_fail("no ghost waiting at the start line")
	if absf(world._rival.global_position.distance_to(world._rider.global_position) - 1.0) > 0.1:
		_fail("the ghost is not beside the rider at the start")
	if world._rival.body.get_active_material(0).vertex_color_use_as_albedo:
		_fail("the baked vertex alpha (0) makes the ghost invisible")
	_pedal(trainer, 85)
	await create_timer(3.0).timeout
	if world._ghost_clock < 1.0 or absf(world._rival_distance - world._ghost_clock * 10.0) > 1.0:
		_fail("after %.1f s the ghost is at %.0f m, not on its 10 m/s" % [world._ghost_clock, world._rival_distance])
	recorder.pause()
	await process_frame
	var at: float = world._rival_distance
	await create_timer(0.5).timeout
	if world._rival_distance != at or world._rival_speed != 0.0:
		_fail("the ghost moved while paused")
	recorder.resume()
	world._start_sprint({"start": world.distance, "end": world.distance + 300.0, "length": 300})
	world._update_ghost(0.0)
	if world._rival_distance != world.distance or not world._hud._ghost_gap.visible:
		_fail("a sprint does not take the ghost's place, or hides the gap")
	world._end_sprint()
	world._update_ghost(0.0)
	if not world._rival.visible or absf(world._rival_distance - world._ghost_clock * 10.0) > 1.0:
		_fail("the ghost did not come back after the sprint")
	world._ghost_clock = 900.0
	world._update_ghost(0.0)
	if world._rival.visible:
		_fail("a ghost 9 km up the road is drawn over missing ground")
	_pedal(trainer, 0)
	recorder.pause()
	world.queue_free()
	await process_frame
	while recorder.ride.samples.t.size() < 120:  # as recovered 2 minutes in
		RideRecorder.append_sample(recorder.ride, {"t": 0, "speed": 5.0})
	world = await _open_world(route, Demo.CLIMB)
	await process_frame
	if absf(world._rival_distance - 1200.0) > 1.0:
		_fail("continued after 120 s, the ghost is at %.0f m" % world._rival_distance)
	world.queue_free()
	recorder.finish()
	recorder.discard_current()
	await process_frame
	Demo.active = true
	world = await _open_world(route, Demo.CLIMB)
	await process_frame
	if world._rival.visible or world._hud._ghost_gap.visible:
		_fail("the demo has a ghost")
	world.queue_free()
	await process_frame
	if recorder.state != RideRecorder.State.IDLE:
		recorder.finish()
	recorder.discard_current()
	RideHistory.delete("1000")


## Two whole rides of a 1.5 km route: the first has no ghost and is close enough to the route's length to count, the
## second, harder, finishes ahead of it.
func _check_ghost_race(recorder: RideRecorder, trainer: TrainerService) -> void:
	var route := Route.from_points([[45.0, 6.0, 0.0], [45.0135, 6.0, 0.0]], "Short")
	var report = load("res://scenes/ride_report.gd")  # by path: it names autoloads
	Engine.time_scale = 10.0
	for rpm in [50, 80]:
		trainer.use_simulated()
		_pedal(trainer, 0)
		var world = await _open_world(route, "short")
		if world._ghost.is_empty() != (rpm == 50):
			_fail("%d rpm: ghost %s" % [rpm, "missing" if world._ghost.is_empty() else "on a first ride"])
		report.pending = {}
		_pedal(trainer, rpm)
		for i in 60:
			await create_timer(10.0).timeout
			if report.pending:
				break
		_pedal(trainer, 0)
		world.queue_free()
		if report.pending.is_empty():
			_fail("%d rpm: the ride never finished" % rpm)
			break
		var ride: Dictionary = report.pending.ride
		print("route ghost: %d rpm, %d s, recorded %.1f of %.1f m, \"%s\"" % [rpm, ride.summary.moving_time, ride.summary.distance,
			route.distance, report.pending.note])
		if absf(ride.summary.distance - route.distance) > RouteGhost.TOLERANCE / 2.0:
			_fail("a complete ride recorded %.0f of %.0f m" % [ride.summary.distance, route.distance])
		if report.pending.note.contains(tr("%s ahead of your best").replace("%s", "")) != (rpm == 80):
			_fail("%d rpm: finished with \"%s\"" % [rpm, report.pending.note])
		RideHistory.save(ride)
		recorder.discard_current()
		await process_frame
	Engine.time_scale = 1.0
	for entry in RideHistory.list():
		RideHistory.delete(entry.id)
