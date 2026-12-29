extends RefCounted

const DIR := "user://tests/route_ghost"


func _save(id: int, route_id: String, seconds: int, speed: float) -> void:
	var ride := RideRecorder.new_ride(id, 200)
	for t in seconds:
		RideRecorder.append_sample(ride, {"t": t, "speed": speed, "cadence": 80})
	ride.elapsed = seconds
	ride.route = "A route"
	ride.route_id = route_id
	RideMetrics.finalize(ride)
	RideHistory.save(ride)


func test_best_ride(t) -> void:
	var saved := RideHistory.dir
	t.clean(DIR)
	RideHistory.dir = DIR
	t.check(RouteGhost.best("a", 6000.0).is_empty(), "no best in an empty history")
	_save(1, "a", 600, 10.0)
	_save(2, "a", 500, 12.0)
	_save(3, "a", 750, 8.0)
	_save(4, "b", 400, 15.0)  # another route of the same length
	_save(5, "a", 300, 12.0)  # stopped half way
	var file := FileAccess.open(DIR + "/6.json", FileAccess.WRITE)
	file.store_string("broken")
	file.close()
	DirAccess.remove_absolute(DIR + "/index.json")  # rebuilt with an entry for the broken file
	t.check(RouteGhost.best("a", 6000.0).get("id") == "2", "the fastest complete ride of this route")
	t.check(RouteGhost.best("a", 6090.0).get("id") == "2", "90 m off still counts")
	t.check(RouteGhost.best("a", 11000.0).is_empty(), "a route now 5 km longer has no best")
	t.check(RouteGhost.best("c", 6000.0).is_empty(), "a route never ridden has no best")
	RideHistory.delete("2")
	t.check(RouteGhost.best("a", 6000.0).get("id") == "1", "the next best once it is deleted")
	RideHistory.dir = saved


func test_trace(t) -> void:
	var ghost := RouteGhost.trace({"samples": {"distance": [5.0, 15.0, 15.0, 15.0, 30.0]}}, 60.0)
	t.check(ghost == PackedFloat64Array([0.0, 10.0, 30.0, 30.0, 30.0, 60.0]), "from 0 to the route's length, got %s" % ghost)
	t.check(is_equal_approx(RouteGhost.distance_at(ghost, 1.5), 20.0), "between two samples")
	t.check(RouteGhost.distance_at(ghost, 0.0) == 0.0 and RouteGhost.distance_at(ghost, 99.0) == 60.0, "stays at both ends")
	for seconds in [0.0, 0.5, 1.5, 4.25, 5.0]:
		var back := RouteGhost.time_at(ghost, RouteGhost.distance_at(ghost, seconds))
		t.check(is_equal_approx(back, seconds), "time_at undoes distance_at at %.2f, got %.2f" % [seconds, back])
	t.check(RouteGhost.time_at(ghost, 30.0) == 2.0, "standing still: when it first got there")
	t.check(RouteGhost.time_at(ghost, 61.0) == 5.0, "past the end")
