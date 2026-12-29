extends SceneTree
## Headless check of the progress notes a route ride records: godot --headless -s tests/ride_notes_check.gd
## Rides Chianti's first climb from its foot and one sprint by moving the rider, then reads the notes.

const STEP := 20.0  # metres per frame

var failures := 0


func _initialize() -> void:
	await process_frame
	RiderDefaults.use(root)
	var recorder: RideRecorder = root.get_node("Recorder")
	recorder.current_path = "user://tests/ride_notes/current.jsonl"  # never touch the rider's own ride files
	ClimbBests.dir = "user://tests/ride_notes"
	RideHistory.dir = "user://tests/ride_notes/rides"  # progress (the rider's look) reads rides from here
	DirAccess.make_dir_recursive_absolute(ClimbBests.dir)
	var trainer: TrainerService = root.get_node("Trainer")
	Demo.prepare("free", trainer)
	Demo.active = false  # a demo ride ends by itself
	RouteLibrary.selected = RouteLibrary.load_route("chianti")  # climbs that end mid-route, and sprints
	RouteLibrary.selected_id = "chianti"
	trainer.trainer.effort = 150  # pedalling starts the ride, which notes the trainer and time of day
	trainer.trainer._update()
	var world = load("res://scenes/free_ride.tscn").instantiate()  # untyped: FreeRideWorld names autoloads
	root.add_child(world)
	await world.loaded
	for i in 10:
		await process_frame
	if recorder.state != RideRecorder.State.RECORDING:
		_fail("the ride did not start")
	elif recorder.ride.get("time_of_day") != root.get_node("Profile").data.time_of_day:
		_fail("time_of_day not noted, got %s" % recorder.ride.get("time_of_day"))
	var climb: Dictionary = world.route.climbs()[0]
	await _ride(world, climb.start - 10.0, climb.end + 10.0)
	if recorder.ride.get("summits") != 1:
		_fail("one summit expected, got %s" % recorder.ride.get("summits"))
	var sprints: Array = world._sprints if world._sprints != null else []
	var after := sprints.filter(func(s): return s.start > world.distance)
	if after.is_empty():
		_fail("no sprint after the climb to ride")
	else:
		await _ride(world, after[0].start - 10.0, after[0].end + 10.0)
		var noted: Dictionary = recorder.ride.get("sprints", {})
		if noted.get("total") != sprints.size() or not noted.get("won") in [0, 1]:
			_fail("sprints note wrong: %s for %d sprints" % [noted, sprints.size()])
	recorder.finish()
	recorder.discard_current()
	Demo.active = false
	print("%d failure(s)" % failures)
	quit(1 if failures else 0)


## Moves the rider from a to b, a step per frame, like riding (the world's own physics only adds a little).
func _ride(world, a: float, b: float) -> void:
	world.distance = a
	await process_frame
	var d := a
	while d < b:
		d += STEP
		world.distance = d
		await process_frame


func _fail(message: String) -> void:
	failures += 1
	printerr("FAIL: " + message)
