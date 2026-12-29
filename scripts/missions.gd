class_name Missions
## Monthly missions: three stage goals picked from the calendar alone, so every rider and device gets the same month.
## Stage k opens on OPENS[k] and stays open to the month's end; from CATCH_UP_DAY on it is the catch-up week.

const OPENS := [1, 8, 15]
const CATCH_UP_DAY := 22
## id -> [text, amount]. Measured in measure().
const GOALS := {
	"distance": ["Ride 100 km", 100000.0],
	"climb": ["Climb 1,000 m", 1000.0],
	"hours": ["Ride 3 hours", 3.0 * 3600.0],
	"days": ["Ride on 3 different days", 3.0],
	"sweet_spot": ["Complete a Sweet Spot workout", 1.0],
	"hard_workout": ["Complete a Threshold or VO2max workout", 1.0],
	"route": ["Finish any route", 1.0],
	"summits": ["Reach 2 summits from their foot", 2.0],
}


## The three goal ids of a month. A fixed integer mix of year and month (not hash(), which could change between
## Godot versions and with it past missions).
static func pick(year: int, month: int) -> Array:
	var ids := GOALS.keys()
	var x := (year * 12 + month - 1) % 2147483648
	var picked := []
	while picked.size() < 3:
		x = (x * 1103515245 + 12345) % 2147483648
		var id: String = ids[(x >> 16) % ids.size()]
		if id not in picked:
			picked.append(id)
	return picked


## {year, month, stages: [{id, text, amount, value, opens, done}], done} from counted ride facts.
static func month(year: int, month_no: int, counted: Array, bias: int) -> Dictionary:
	var in_month := counted.filter(func(f):
		var d := Progress.local(f.start, bias)
		return d.year == year and d.month == month_no)
	var stages := []
	var ids := pick(year, month_no)
	for k in 3:
		var opens: int = OPENS[k]
		var open := in_month.filter(func(f): return Progress.local(f.start, bias).day >= opens)
		var value := measure(ids[k], open, bias)
		stages.append({"id": ids[k], "text": GOALS[ids[k]][0], "amount": GOALS[ids[k]][1], "value": value,
			"opens": opens, "done": value >= GOALS[ids[k]][1]})
	return {"year": year, "month": month_no, "stages": stages, "done": stages.all(func(s): return s.done)}


static func measure(id: String, facts: Array, bias: int) -> float:
	var total := func(key: String) -> float: return facts.reduce(func(sum, f): return sum + f[key], 0.0)
	var count := func(check: Callable) -> float: return float(facts.filter(check).size())
	match id:
		"distance": return total.call("distance")
		"climb": return total.call("climbed_m")
		"hours": return total.call("moving_time")
		"days":
			var days := {}
			for f in facts:
				days[Progress.day(f.start, bias)] = true
			return float(days.size())
		"sweet_spot": return count.call(func(f): return f.workout_completed == true and f.workout_goal == "Sweet Spot")
		"hard_workout": return count.call(func(f): return f.workout_completed == true and f.workout_goal in ["Threshold", "VO2max"])
		"route": return count.call(func(f): return f.route_finished)
		"summits": return facts.reduce(func(sum, f): return sum + (f.summits if f.summits != null else 0), 0.0)
	return 0.0


## [year, month] of every completed mission, oldest first, up to and including today's month.
static func completed(counted: Array, bias: int, today: Dictionary) -> Array:
	var months := {}
	for f in counted:
		var d := Progress.local(f.start, bias)
		months[[d.year, d.month]] = true
	var keys := months.keys()
	keys.sort()
	return keys.filter(func(ym): return ym[0] * 12 + ym[1] <= today.year * 12 + today.month and month(ym[0], ym[1], counted, bias).done)


## The jerseys those missions unlock, by month number -> the first year it was completed.
static func jerseys(done: Array) -> Dictionary:
	var first := {}
	for ym in done:
		if not first.has(ym[1]):
			first[ym[1]] = ym[0]
	return first


## How far a stage is, such as "42 / 100 km" or "1 / 3".
static func progress_text(stage: Dictionary) -> String:
	match stage.id:
		"distance": return "%d / %d km" % [floori(stage.value / 1000.0), roundi(stage.amount / 1000.0)]
		"climb": return "%d / %d m" % [floori(stage.value), roundi(stage.amount)]
		"hours": return "%.1f / %d h" % [stage.value / 3600.0, roundi(stage.amount / 3600.0)]
	return "%d / %d" % [floori(stage.value), roundi(stage.amount)]
