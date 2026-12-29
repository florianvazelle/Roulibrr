class_name RideFacts
## What a saved ride did, in a few fields, kept in the ride index so progress (Progress) never opens the ride files.
## Fields that only newer rides record (night, summits, sprints, workout_completed) are null on older rides.

## Bump when a field is added or worked out differently: RideHistory.list() then rebuilds older entries once.
const VERSION := 1
## A route counts as finished within this many metres of its end.
const FINISH_MARGIN := 50.0

static var _routes := {}


## debug: a debug build counts simulated-trainer rides too, so progress can be tested without a trainer.
static func of(ride: Dictionary, debug := OS.is_debug_build()) -> Dictionary:
	var s: Dictionary = ride.get("summary", {})
	var distance: float = s.get("distance", 0.0)
	var recorded := ride.has("time_of_day")  # rides saved before progress notes have none of them
	var workout: Dictionary = ride.get("workout", {})
	var template: String = workout.get("template", "")
	var facts := {
		"counted": ride.get("trainer") != "simulated" or debug,  # no trainer note: older than simulated tracking
		"start": int(ride.start), "end": int(ride.start) + int(ride.get("elapsed", 0)),
		"moving_time": int(s.get("moving_time", 0)), "distance": distance,
		"climbed_m": climbed(ride.get("samples", {}).get("alt", [])),
		"route_id": ride.get("route_id", ""), "route_name": ride.get("route", ""), "route_finished": false, "areas": [],
		"workout_template": template, "workout_goal": WorkoutLibrary.template(template).get("goal", "") if template else "",
		"workout_completed": ride.get("workout_completed", false) if recorded else null,
		"ftp_test": RideMetrics.ramp_ftp(ride) > 0 if ride.has("samples") else false,
		"night": ride.time_of_day == "night" if recorded else null,
		"summits": int(ride.get("summits", 0)) if recorded else null,
		"sprints_won": int(ride.get("sprints", {}).get("won", 0)) if recorded else null,
		"sprints_total": int(ride.get("sprints", {}).get("total", 0)) if recorded else null,
	}
	var route = _route(facts.route_id)
	if route:  # kept in the facts, so a route deleted later still has its badge
		facts.route_finished = distance >= route.distance - FINISH_MARGIN
		var along: Array[String] = route.get_meta("areas")
		var last := mini(int(distance / Route.STEP) / Areas.CHUNK_SAMPLES, along.size() - 1)
		for c in last + 1:
			if along[c] not in facts.areas:
				facts.areas.append(along[c])
	return facts


## Loaded routes with their areas, by id: an index rebuild meets the same few routes over and over.
static func _route(id: String) -> Route:
	if id == "":
		return null
	if not _routes.has(id):
		var route := RouteLibrary.load_route(id)
		if route:
			route.set_meta("areas", Areas.along(route))
		_routes[id] = route
	return _routes[id]


## Metres climbed: the rises between recorded altitudes (already the route's smoothed elevation).
static func climbed(alt: Array) -> float:
	var total := 0.0
	var previous = null
	for a in alt:
		if a == null:
			continue
		if previous != null and a > previous:
			total += a - previous
		previous = a
	return total
