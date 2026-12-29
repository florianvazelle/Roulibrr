class_name RouteGhost
## The rider's best saved ride of a route, and where it was at any moment, for the ghost that replays it.

## A ride counts as complete when its recorded distance is this close to the route's length (m).
const TOLERANCE := 100.0


## The saved ride of the route with the shortest moving time, among the complete ones, or {}.
static func best(route_id: String, length: float) -> Dictionary:
	var complete := RideHistory.list().filter(func(e):
		return e.get("distance", 0.0) > 0.0 and absf(e.distance - length) <= TOLERANCE)
	complete.sort_custom(func(a, b): return a.moving_time < b.moving_time)
	for entry in complete:  # the index has no route id, so files are read until one is of this route
		var ride = RideHistory.load_ride(entry.id)
		if ride and ride.get("route_id") == route_id:
			return ride
	return {}


## Metres from the start after each second of the ride (one sample a second, none while paused), stretched to end
## exactly at the route's length.
static func trace(ride: Dictionary, length: float) -> PackedFloat64Array:
	var result := PackedFloat64Array([0.0])
	for d in ride.samples.distance:
		result.append(d * length / ride.samples.distance.back())
	return result


static func distance_at(ghost: PackedFloat64Array, seconds: float) -> float:
	var i := clampi(int(seconds), 0, ghost.size() - 1)
	return lerpf(ghost[i], ghost[mini(i + 1, ghost.size() - 1)], clampf(seconds - i, 0.0, 1.0))


## Seconds the ride took to first reach a distance.
static func time_at(ghost: PackedFloat64Array, distance: float) -> float:
	var i := ghost.bsearch(distance)
	if i == 0 or i == ghost.size():
		return maxf(i - 1, 0.0)
	return i - 1 + inverse_lerp(ghost[i - 1], ghost[i], distance)
