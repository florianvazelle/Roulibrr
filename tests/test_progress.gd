extends RefCounted

const DIR := "user://test/progress"


## A finished synthetic ride: seconds at a steady speed (m/s), with altitude rising by climb_per_s each second.
static func ride(start: int, seconds: int, speed: float, notes := {}, climb_per_s := 0.0) -> Dictionary:
	var r := RideRecorder.new_ride(start, 200)
	for i in seconds:
		RideRecorder.append_sample(r, {"t": i, "speed": speed, "power": 200, "cadence": 90, "alt": 100.0 + climb_per_s * i})
	r.elapsed = seconds
	r.merge(notes, true)
	RideMetrics.finalize(r)
	return r


func test_facts_route_finished_and_short(t) -> void:
	var length := RouteLibrary.load_route("alpe-dhuez").distance
	var done := RideFacts.of(ride(1000, ceili(length / 20.0), 20.0, {"route_id": "alpe-dhuez", "route": "Alpe d'Huez", "trainer": "kickr"}))
	t.check(done.route_finished and done.route_name == "Alpe d'Huez" and "mountain" in done.areas, "Alpe ridden to the end, got %s" % done)
	var short := RideFacts.of(ride(1000, ceili((length - 2000.0) / 20.0), 20.0, {"route_id": "alpe-dhuez", "trainer": "kickr"}))
	t.check(not short.route_finished, "2 km short is not finished")


func test_facts_climbed_from_altitude(t) -> void:
	var facts := RideFacts.of(ride(1000, 600, 8.0, {}, 0.5))
	t.check(absf(facts.climbed_m - 299.5) < 0.01, "0.5 m a second for 600 s, got %s" % facts.climbed_m)
	var generated := ride(1000, 600, 8.0)
	for i in generated.samples.alt.size():
		generated.samples.alt[i] = null  # generated rides record no altitude
	t.check(RideFacts.of(generated).climbed_m == 0.0 and RideFacts.of(generated).areas.is_empty(), "no altitude, no climbing")


func test_facts_counted(t) -> void:
	var simulated := ride(1000, 60, 8.0, {"trainer": "simulated"})
	t.check(not RideFacts.of(simulated, false).counted, "simulated trainer doesn't count in a release build")
	t.check(RideFacts.of(simulated, true).counted, "it counts in a debug build")
	t.check(RideFacts.of(ride(1000, 60, 8.0, {"trainer": "kickr"}), false).counted, "a real trainer counts")
	t.check(RideFacts.of(ride(1000, 60, 8.0), false).counted, "an old ride without a trainer note counts")


func test_facts_old_ride_has_no_new_details(t) -> void:
	var old := RideFacts.of(ride(1000, 60, 8.0))
	t.check(old.night == null and old.summits == null and old.sprints_won == null and old.workout_completed == null,
		"old rides leave recorded-only facts unknown, got %s" % old)
	var fresh := RideFacts.of(ride(1000, 60, 8.0, {"time_of_day": "night", "summits": 2, "sprints": {"won": 3, "total": 3},
		"workout_completed": true}))
	t.check(fresh.night == true and fresh.summits == 2 and fresh.sprints_won == 3 and fresh.sprints_total == 3 and fresh.workout_completed == true,
		"new notes become facts, got %s" % fresh)


func test_old_index_gets_facts_once(t) -> void:
	t.clean(DIR)
	RideHistory.dir = DIR
	for start in [1000, 2000]:
		RideHistory.save(ride(start, 600, 8.0))
	var old: Array = JsonFile.read(DIR + "/index.json")
	for entry in old:
		entry.erase("facts")
		entry.erase("facts_v")
	JsonFile.write(DIR + "/index.json", old)  # an index from before ride facts
	var upgraded := RideHistory.list()
	t.check(upgraded.all(func(e): return e.facts.distance == 4800.0), "facts filled in from the ride files")
	DirAccess.remove_absolute(DIR + "/1000.json")  # a second list() must not reread the files
	t.check(RideHistory.list().all(func(e): return e.has("facts") and not e.get("unreadable", false)), "upgrade written once")


## Ride facts with defaults: a counted 10 km, 30 min ride on day (UTC) with no route.
static func fact(date: Dictionary, more := {}) -> Dictionary:
	var start := Time.get_unix_time_from_datetime_dict({"year": date.get("year", 2027), "month": date.get("month", 3),
		"day": date.get("day", 1), "hour": date.get("hour", 9), "minute": 0, "second": 0})
	var f := {"counted": true, "start": start, "end": start + 1800, "moving_time": 1800, "distance": 10000.0, "climbed_m": 0.0,
		"route_id": "", "route_name": "", "route_finished": false, "areas": [], "workout_template": "", "workout_goal": "",
		"workout_completed": null, "ftp_test": false, "night": null, "summits": null, "sprints_won": null, "sprints_total": null}
	f.merge(more, true)
	return f


static func at(year: int, month: int, day: int, hour := 12) -> int:
	return Time.get_unix_time_from_datetime_dict({"year": year, "month": month, "day": day, "hour": hour, "minute": 0, "second": 0})


func test_level_from_xp(t) -> void:
	var p := Progress.of([fact({}, {"distance": 50000.0})], at(2027, 3, 2))
	t.check(p.xp == 1000 and p.level == 2, "50 km is level 2, got %d XP level %d" % [p.xp, p.level])
	p = Progress.of([fact({}, {"distance": 10000.0, "summits": 2, "workout_completed": true})], at(2027, 3, 2))
	t.check(p.xp == 200 + 100 + 100, "20/km + 50/summit + 100/workout, got %d" % p.xp)
	p = Progress.of([fact({}, {"distance": 9600000.0})], at(2027, 3, 2))
	t.check(p.level == 20 and p.next_xp == -1, "level 20 is the top, got %d" % p.level)
	t.check(Progress.level_of(Progress.xp_for(20) - 1) == 19 and Progress.xp_for(20) == 190000, "190,000 XP for level 20")
	p = Progress.of([fact({}, {"distance": 60000.0, "counted": false})], at(2027, 3, 2))
	t.check(p.xp == 0 and p.level == 1, "uncounted rides earn nothing")


func test_streak(t) -> void:
	# Mondays 2027-02-01 .. 2027-03-01 (5 weeks), then today Tuesday 2027-03-09 with no ride yet this week.
	var weeks := []
	for d in [[2, 1], [2, 8], [2, 15], [2, 22], [3, 1]]:
		weeks.append(fact({"month": d[0], "day": d[1]}))
	var p := Progress.of(weeks, at(2027, 3, 9))
	t.check(p.streak == 5 and p.best_streak == 5 and not p.week_done, "alive on Tuesday, got %d" % p.streak)
	var short := [fact({"day": 8}, {"moving_time": 720}), fact({"day": 9}, {"moving_time": 600})]
	t.check(Progress.of(short, at(2027, 3, 10)).week_done, "12 + 10 minutes make a week")
	t.check(not Progress.of([fact({"day": 8}, {"moving_time": 600})], at(2027, 3, 10)).week_done, "10 minutes don't")
	p = Progress.of(weeks, at(2027, 3, 16))  # the week of 8 March passed with no ride
	t.check(p.streak == 0 and p.best_streak == 5, "a missed week resets the streak, keeps the best, got %d/%d" % [p.streak, p.best_streak])


func test_progress_cache_follows_history(t) -> void:
	t.clean(DIR)
	RideHistory.dir = DIR
	Progress.clear()
	t.check(Progress.current().level == 1, "no rides, level 1")
	RideHistory.save(ride(at(2027, 3, 1), 6250, 8.0, {"trainer": "kickr"}))  # 50 km
	t.check(Progress.current().level == 2, "saving a 50 km ride gives level 2")
	RideHistory.delete(str(at(2027, 3, 1)))
	t.check(Progress.current().level == 1, "deleting it takes the level back")


func test_route_badges(t) -> void:
	var length := RouteLibrary.load_route("alpe-dhuez").distance
	var alpe := RideFacts.of(ride(at(2027, 3, 1), ceili(length / 20.0), 20.0, {"route_id": "alpe-dhuez", "route": "Alpe d'Huez"}))
	var short := RideFacts.of(ride(at(2027, 3, 2), 100, 20.0, {"route_id": "chianti", "route": "Chianti"}))
	var p := Progress.of([alpe, short], at(2027, 3, 3))
	t.check(p.badges == {"alpe-dhuez": "Alpe d'Huez"}, "Alpe finished, Chianti short, got %s" % p.badges)
	var gone := fact({}, {"route_id": "import-1-2", "route_name": "Col de Test", "route_finished": true})  # file deleted since
	t.check(Progress.of([gone], at(2027, 3, 3)).badges == {"import-1-2": "Col de Test"}, "badge kept from the facts")


func _earns(id: String, facts: Array, now := at(2027, 3, 20)) -> bool:
	return id in Progress.of(facts, now).achievements


func test_ride_achievements(t) -> void:
	t.check(_earns("first_ride", [fact({})]) and not _earns("first_ride", []), "first ride")
	t.check(_earns("century", [fact({}, {"distance": 100000.0})]) and not _earns("century", [fact({}, {"distance": 99000.0})]), "century")
	t.check(_earns("mountain_goat", [fact({}, {"climbed_m": 1000.0})]), "mountain goat")
	t.check(_earns("grand_tour", [fact({}, {"areas": ["fields", "forest", "vineyard", "mountain"]})])
		and not _earns("grand_tour", [fact({}, {"areas": ["fields", "forest", "vineyard"]})]), "grand tour")
	t.check(_earns("night_owl", [fact({}, {"night": true, "route_id": "chianti"})])
		and not _earns("night_owl", [fact({}, {"night": true})]), "night owl needs a route")
	t.check(_earns("know_your_numbers", [fact({}, {"ftp_test": true})]), "FTP test")
	t.check(_earns("sprinter", [fact({}, {"sprints_won": 3, "sprints_total": 3})])
		and not _earns("sprinter", [fact({}, {"sprints_won": 2, "sprints_total": 2})])
		and not _earns("sprinter", [fact({}, {"sprints_won": 3, "sprints_total": 4})]), "sprinter")


func test_long_term_achievements(t) -> void:
	var workouts := []
	for d in 10:
		workouts.append(fact({"day": d + 1}, {"workout_completed": true}))
	t.check(_earns("structured", workouts) and not _earns("structured", workouts.slice(1)), "10 workouts")
	var weeks := []
	for w in 12:
		weeks.append(fact({}, {"start": at(2027, 1, 4) + w * 7 * 86400}))
	t.check(_earns("regular", weeks.slice(0, 4)) and not _earns("regular", weeks.slice(0, 3)), "4-week streak")
	t.check(_earns("seasoned", weeks) and not _earns("seasoned", weeks.slice(1)), "12 weeks")
	t.check(_earns("km_1000", [fact({}, {"distance": 600000.0}), fact({"day": 2}, {"distance": 400000.0})]), "1,000 km in total")
	t.check(_earns("halfway", [fact({}, {"distance": 2250000.0})]) and not _earns("halfway", [fact({}, {"distance": 2000000.0})]), "level 10")


func test_secret_achievements(t) -> void:
	t.check(_earns("christmas", [fact({"month": 12, "day": 25})], at(2027, 12, 26)), "Christmas Day")
	t.check(_earns("midnight", [fact({"hour": 23}, {"end": at(2027, 3, 2, 0) + 600})]), "through midnight")
	var ventoux := fact({}, {"route_id": "mont-ventoux", "route_finished": true, "night": true})
	t.check(_earns("ventoux_moon", [ventoux]) and _earns("night_owl", [ventoux]), "Ventoux at night earns both")
	t.check(Progress.ACHIEVEMENTS.values().filter(func(a): return a[2]).size() == 3, "three secret achievements")
	for id in Progress.ACHIEVEMENTS:
		var a: Array = Progress.ACHIEVEMENTS[id]
		t.check(UI.TROPHY.has(a[3]) and ResourceLoader.exists("res://assets/ui/icons/%s.svg" % a[4]), "%s has a trophy" % id)


func test_old_night_ride_counts_but_not_for_night_owl(t) -> void:
	var old := RideFacts.of(ride(at(2027, 3, 1), 600, 10.0, {"route_id": "chianti", "route": "Chianti"}))  # no time_of_day note
	var p := Progress.of([old], at(2027, 3, 2))
	t.check(p.xp == 120 and "night_owl" not in p.achievements, "distance counts, Night owl needs the note, got %s" % p)


func test_mission_pick(t) -> void:
	var march := Missions.pick(2027, 3)
	t.check(march == Missions.pick(2027, 3), "the same month gives the same goals")
	t.check(march.size() == 3 and march[0] != march[1] and march[1] != march[2] and march[0] != march[2], "three different goals, got %s" % [march])
	var seen := {}
	for m in range(1, 13):
		for id in Missions.pick(2027, m):
			seen[id] = true
	t.check(seen.size() >= 6, "a year uses most of the pool, got %d" % seen.size())


## Facts in March 2027 that complete whatever goal id is, on the given day.
static func completing(id: String, day: int) -> Array:
	match id:
		"distance": return [fact({"day": day}, {"distance": 100000.0})]
		"climb": return [fact({"day": day}, {"climbed_m": 1000.0})]
		"hours": return [fact({"day": day}, {"moving_time": 3 * 3600})]
		"days": return [fact({"day": day}), fact({"day": day + 1}), fact({"day": day + 2})]
		"sweet_spot": return [fact({"day": day}, {"workout_completed": true, "workout_goal": "Sweet Spot"})]
		"hard_workout": return [fact({"day": day}, {"workout_completed": true, "workout_goal": "VO2max"})]
		"route": return [fact({"day": day}, {"route_finished": true, "route_id": "chianti"})]
		"summits": return [fact({"day": day}, {"summits": 2})]
	return []


func test_stage_opens_on_its_day(t) -> void:
	var stage2: String = Missions.pick(2027, 3)[1]
	var early := Missions.month(2027, 3, completing(stage2, 2), 0)
	t.check(not early.stages[1].done, "a ride before stage 2 opened doesn't count for it")
	t.check(Missions.month(2027, 3, completing(stage2, 8), 0).stages[1].done, "from day 8 it does")


func test_catch_up_week_and_jersey(t) -> void:
	var facts := []
	for id in Missions.pick(2027, 3):
		facts += completing(id, 23)  # nothing until the catch-up week
	var p := Progress.of(facts, at(2027, 3, 28))
	t.check(p.mission.done and p.mission.catch_up, "finished in the catch-up week, got %s" % p.mission)
	t.check(p.missions == [[2027, 3]], "one medal, for March 2027, got %s" % [p.missions])
	t.check(p.jerseys == {3: 2027}, "the March jersey, first earned in 2027, got %s" % p.jerseys)
	var before := Progress.of(facts.slice(0, facts.size() - 1), at(2027, 3, 28))
	var gain := Progress.gained(before, p)
	t.check(gain.mission_done and gain.jersey == 3, "the ride that finishes it gets the jersey")
	var next_year := []
	for id in Missions.pick(2028, 3):
		next_year += completing(id, 23).map(func(f): return f.merged({"start": f.start + 366 * 86400}, true))
	p = Progress.of(facts + next_year, at(2028, 4, 2))
	t.check(p.missions == [[2027, 3], [2028, 3]] and p.jerseys == {3: 2027}, "a medal each year, one jersey, got %s" % [p.missions])


func test_route_outline(t) -> void:
	var shape := RouteLibrary.outline("alpe-dhuez")
	var box := Rect2(shape[0], Vector2.ZERO)
	for p in shape:
		box = box.expand(p)
	t.check(shape.size() == RouteLibrary.OUTLINE_POINTS and absf(maxf(box.size.x, box.size.y) - 1.0) < 0.01
		and box.get_center().length() < 0.01, "the shape fills a unit square around 0, got %s" % box)
	t.check(RouteLibrary.outline("import-gone").is_empty(), "no shape for a deleted route")


func test_unfinished_month_stays_unfinished(t) -> void:
	var ids := Missions.pick(2027, 3)
	var facts: Array = completing(ids[0], 2) + completing(ids[1], 9)
	var april := Progress.of(facts, at(2027, 4, 2))
	var march := Missions.month(2027, 3, facts, 0)
	t.check(march.stages.filter(func(s): return s.done).size() == 2 and not march.done, "March stays at 2 of 3")
	t.check(april.mission.month == 4 and april.jerseys.is_empty(), "April begins, no March jersey")
