class_name Progress
## Level, week streak, route badges, achievements and monthly missions, all worked out from ride facts (RideFacts)
## each time, never stored: old rides count at once and a deleted ride takes back what it earned.

const XP_PER_KM := 20
const XP_PER_SUMMIT := 50
const XP_PER_WORKOUT := 100
const MAX_LEVEL := 20
const WEEK_SECONDS := 20 * 60  # moving time that makes a week count for the streak
const AREAS := ["fields", "forest", "vineyard", "mountain"]
const MONTHS := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October",
	"November", "December"]
## id -> [name, how to earn it, secret, trophy metal, icon on the trophy]. Checked in _earned().
const ACHIEVEMENTS := {
	"first_ride": ["First pedal strokes", "Save a first ride", false, "bronze", "trainer"],
	"century": ["Century", "Ride 100 km in one ride", false, "gold", "distance"],
	"mountain_goat": ["Mountain goat", "Climb 1,000 m in one ride", false, "silver", "mountain"],
	"grand_tour": ["Grand tour", "Cross fields, forest, vineyard and mountain in one ride", false, "silver", "flag"],
	"night_owl": ["Night owl", "Ride a route at night", false, "bronze", "moon"],
	"know_your_numbers": ["Know your numbers", "Finish an FTP test", false, "bronze", "bolt"],
	"sprinter": ["Sprinter", "Win every sprint of a ride with at least 3 sprints", false, "silver", "speed"],
	"structured": ["Structured", "Complete 10 workouts", false, "silver", "list"],
	"regular": ["Regular", "Reach a 4-week streak", false, "bronze", "flame"],
	"seasoned": ["Seasoned", "Ride 12 weeks in a row", false, "gold", "flame"],
	"km_1000": ["1,000 km", "Ride 1,000 km in total", false, "gold", "distance"],
	"halfway": ["Halfway there", "Reach level 10", false, "gold", "award"],
	"christmas": ["Christmas spirit", "Ride on 25 December", true, "bronze", "heart"],
	"midnight": ["Midnight rider", "Ride through midnight", true, "silver", "clock"],
	"ventoux_moon": ["Ventoux by moonlight", "Finish Mont Ventoux at night", true, "gold", "mountain"],
}

static var _cache = null


## Total XP needed to reach a level.
static func xp_for(level: int) -> int:
	return 500 * level * (level - 1)


static func level_of(xp: int) -> int:
	var level := 1
	while level < MAX_LEVEL and xp >= xp_for(level + 1):
		level += 1
	return level


## Everything progress shows, from index facts. now: unix seconds; bias: local time offset in minutes.
## {xp, level, level_xp, next_xp, streak, best_streak, week_done, badges: {route_id: name}, achievements: [ids],
##  mission: Missions.month(...), missions: [[year, month] completed], jerseys: {month: first year completed}}
static func of(facts: Array, now: int, bias := 0) -> Dictionary:
	var counted := facts.filter(func(f): return f.counted)
	var xp := 0.0
	for f in counted:
		xp += f.distance / 1000.0 * XP_PER_KM + int(f.summits if f.summits != null else 0) * XP_PER_SUMMIT \
			+ (XP_PER_WORKOUT if f.workout_completed == true else 0)
	var level := level_of(int(xp))
	var result := {"xp": int(xp), "level": level, "level_xp": xp_for(level),
		"next_xp": xp_for(level + 1) if level < MAX_LEVEL else -1, "badges": {}}
	result.merge(_streaks(counted, now, bias))
	for f in counted:
		if f.route_finished and not result.badges.has(f.route_id):
			result.badges[f.route_id] = f.route_name
	var today := local(now, bias)
	result.mission = Missions.month(today.year, today.month, counted, bias)
	result.mission.catch_up = today.day >= Missions.CATCH_UP_DAY
	result.missions = Missions.completed(counted, bias, today)
	result.jerseys = Missions.jerseys(result.missions)
	result.achievements = ACHIEVEMENTS.keys().filter(func(id): return _earned(id, counted, result, bias))
	return result


## The active profile's progress now, cached until a ride is saved or deleted or the profile changes (clear()).
static func current() -> Dictionary:
	if _cache == null:
		_cache = of(_facts(RideHistory.list()), int(Time.get_unix_time_from_system()), Time.get_time_zone_from_system().bias)
	return _cache


## Another profile's progress (the profile picker), from that profile's rides folder.
static func of_profile(rides_dir: String) -> Dictionary:
	var active := RideHistory.dir
	RideHistory.dir = rides_dir  # shortcut: borrows RideHistory's folder for one read; give list() a folder if this spreads
	var facts := _facts(RideHistory.list())
	RideHistory.dir = active
	return of(facts, int(Time.get_unix_time_from_system()), Time.get_time_zone_from_system().bias)


static func _facts(index: Array) -> Array:
	return index.filter(func(e): return e.has("facts")).map(func(e): return e.facts)


static func clear() -> void:
	_cache = null


## Local calendar date and time of a unix time.
static func local(unix: int, bias: int) -> Dictionary:
	return Time.get_datetime_dict_from_unix_time(unix + bias * 60)


## Days since 1970-01-01 in local time.
static func day(unix: int, bias: int) -> int:
	return floori((unix + bias * 60) / 86400.0)


## Weeks run Monday to Sunday; 1970-01-01 was a Thursday.
static func week(unix: int, bias: int) -> int:
	return floori((day(unix, bias) + 3) / 7.0)


static func _streaks(counted: Array, now: int, bias: int) -> Dictionary:
	var seconds := {}  # week -> moving seconds
	for f in counted:
		var w := week(f.start, bias)
		seconds[w] = seconds.get(w, 0) + f.moving_time
	var done := func(w: int) -> bool: return seconds.get(w, 0) >= WEEK_SECONDS
	var this_week := week(now, bias)
	var w := this_week if done.call(this_week) else this_week - 1  # an unfinished week doesn't break the streak
	var streak := 0
	while done.call(w):
		streak += 1
		w -= 1
	var best := 0
	var keys := seconds.keys().filter(func(k): return done.call(k))
	keys.sort()
	var run := 0
	for k in keys.size():
		run = run + 1 if k > 0 and keys[k] == keys[k - 1] + 1 else 1
		best = maxi(best, run)
	return {"streak": streak, "best_streak": best, "week_done": done.call(this_week)}


static func _earned(id: String, counted: Array, p: Dictionary, bias: int) -> bool:
	var any := func(check: Callable) -> bool: return counted.any(check)
	match id:
		"first_ride": return not counted.is_empty()
		"century": return any.call(func(f): return f.distance >= 100000.0)
		"mountain_goat": return any.call(func(f): return f.climbed_m >= 1000.0)
		"grand_tour": return any.call(func(f): return AREAS.all(func(a): return a in f.areas))
		"night_owl": return any.call(func(f): return f.night == true and f.route_id != "")
		"know_your_numbers": return any.call(func(f): return f.ftp_test)
		"sprinter": return any.call(func(f): return f.sprints_total != null and f.sprints_total >= 3 and f.sprints_won == f.sprints_total)
		"structured": return counted.filter(func(f): return f.workout_completed == true).size() >= 10
		"regular": return p.best_streak >= 4
		"seasoned": return p.best_streak >= 12
		"km_1000": return counted.reduce(func(sum, f): return sum + f.distance, 0.0) >= 1000000.0
		"halfway": return p.level >= 10
		"christmas": return any.call(func(f):
			var d := local(f.start, bias)
			return d.month == 12 and d.day == 25)
		"midnight": return any.call(func(f): return day(f.start, bias) != day(f.end, bias))
		"ventoux_moon": return any.call(func(f): return f.route_id == "mont-ventoux" and f.route_finished and f.night == true)
	return false


## What a new ride adds: progress after minus before. {xp, level (0 if unchanged), streak (0 if unchanged),
## badges: [route ids], achievements: [ids], stages: [indexes newly done], mission_done, jersey (month or 0)}
static func gained(before: Dictionary, after: Dictionary) -> Dictionary:
	var stages := []
	for k in after.mission.stages.size():
		if after.mission.stages[k].done and not before.mission.stages[k].done:
			stages.append(k)
	return {"xp": after.xp - before.xp, "level": after.level if after.level > before.level else 0,
		"streak": after.streak if after.week_done and not before.week_done else 0,
		"badges": after.badges.keys().filter(func(id): return not before.badges.has(id)),
		"achievements": after.achievements.filter(func(id): return id not in before.achievements),
		"stages": stages, "mission_done": after.mission.done and not before.mission.done,
		"jersey": after.mission.month if after.mission.done and not before.mission.done else 0}


## The streak in words.
static func streak_line(p: Dictionary) -> String:
	if p.streak > 0:
		return _t("1-week streak") if p.streak == 1 else _t("%d-week streak") % p.streak
	if p.best_streak > 0:
		return _t("Best streak: %d weeks") % p.best_streak if p.best_streak > 1 else _t("Best streak: 1 week")
	return _t("Ride 20 minutes this week to start a streak")


## The report's lines for what a ride earns (gained()), with the colours a new level unlocks.
static func gain_lines(g: Dictionary, before: Dictionary, after: Dictionary) -> Array[String]:
	var lines: Array[String] = [_t("+%d XP") % g.xp]
	if g.level:
		lines.append(_t("Level %d") % g.level)
		for field in ["jersey", "bike_color"]:
			for item in RiderLook.items()[field]:
				if item.get("unlock", "").begins_with("level:") and not RiderLook.unlocked(item, before) and RiderLook.unlocked(item, after):
					lines.append(_t("New colour in My rider: %s") % _t(item.name))
	if g.streak:
		lines.append(_t("This week counts: %d-week streak") % g.streak if g.streak > 1 else _t("This week counts: 1-week streak"))
	for id in g.badges:
		lines.append(_t("Route medal: %s") % after.badges[id])
	for id in g.achievements:
		lines.append(_t("Achievement: %s") % _t(ACHIEVEMENTS[id][0]))
	for k in g.stages:
		lines.append(_t("Mission stage %d done: %s") % [k + 1, _t(after.mission.stages[k].text)])
	if g.mission_done:
		lines.append(_t("%s mission complete: a new jersey colour in My rider") % _t(MONTHS[after.mission.month - 1]))
	return lines


static func _t(text: String) -> String:
	return TranslationServer.translate(text)
