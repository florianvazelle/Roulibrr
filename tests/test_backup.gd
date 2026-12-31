extends RefCounted
## Backup: the .zip made, checked and put back, interrupted imports, deleting data, and the auto backup.

const ROOT := "user://test/backup"
const GPX := '<gpx><trk><name>Flat</name><trkseg><trkpt lat="45.5" lon="6.2"/><trkpt lat="45.5" lon="6.3"/></trkseg></trk></gpx>'


## A profile whose whole root, routes, packs and auto backup setting included, is a clean test folder.
func _with_root(t, body: Callable) -> void:
	var saved := [RideHistory.dir, ClimbBests.dir, WorkoutLibrary.store_path, RouteLibrary.favorites_path, RiderLook.path,
		RouteLibrary.import_dir, RidePacks.dir, Backup.settings_path]
	RiderProfile._remove_tree(ROOT)
	t.clean(ROOT)
	RouteLibrary.import_dir = ROOT + "/routes"
	RidePacks.dir = ROOT + "/packs"
	Backup.settings_path = ROOT + "/auto_backup.json"
	var p := RiderProfile.new()
	p.root = ROOT
	p.load_profiles()
	p.use_profile("")
	TranslationServer.set_locale("en")  # use_profile applies the machine's language
	body.call(p)
	p.free()
	RideHistory.dir = saved[0]
	ClimbBests.dir = saved[1]
	WorkoutLibrary.store_path = saved[2]
	RouteLibrary.favorites_path = saved[3]
	RiderLook.path = saved[4]
	RouteLibrary.import_dir = saved[5]
	RidePacks.dir = saved[6]
	RidePacks._changed()
	Backup.settings_path = saved[7]
	Progress.clear()
	TranslationServer.set_locale("en")


func _save_ride(start: int) -> void:
	var ride := RideRecorder.new_ride(start, 200)
	for i in 60:
		RideRecorder.append_sample(ride, {"t": i, "power": 150, "speed": 8.0})
	RideMetrics.finalize(ride)
	RideHistory.save(ride)


## Rider "Rider" with a ride, bests and an unfinished ride, then "Ben" (active) with two rides; a route and a pack.
func _fill(p: RiderProfile) -> void:
	p.set_value("ftp_w", 280)
	_save_ride(1796119200)
	ClimbBests.record("Alpe@1", 3000)
	ClimbBests.record("Prologue@1", 20, "sprints.json")
	JsonFile.write(ROOT + "/rides/current.jsonl", {"start": 1})
	RouteLibrary.import_gpx(GPX, "flat.gpx")
	JsonFile.write(ROOT + "/packs/pack-1.ridepack", {})
	JsonFile.write(ROOT + "/devices.json", {"trainer": {"id": "a", "name": "Kickr"}})
	p.add_profile("Ben", 2, {"ftp_w": 230})
	WorkoutLibrary.save_import("Mine", [{"duration": 60, "from": 50.0, "to": 50.0}])
	_save_ride(1796122800)
	_save_ride(1796126400)
	TranslationServer.set_locale("en")


func _zip(files: Dictionary) -> PackedByteArray:
	var path := ROOT + "/made.zip"
	var zip := ZIPPacker.new()
	zip.open(path)
	for name in files:
		zip.start_file(name)
		zip.write_file(files[name] if files[name] is PackedByteArray else JSON.stringify(files[name]).to_utf8_buffer())
		zip.close_file()
	zip.close()
	var bytes := FileAccess.get_file_as_bytes(path)
	DirAccess.remove_absolute(path)
	return bytes


## Every file under dir with its content, to see whether anything changed.
func _snapshot(dir: String) -> Dictionary:
	var out := {}
	for file in DirAccess.get_files_at(dir):
		out[dir.path_join(file)] = FileAccess.get_file_as_string(dir.path_join(file))
	for sub in DirAccess.get_directories_at(dir):
		out.merge(_snapshot(dir.path_join(sub)))
	return out


func test_round_trip(t) -> void:
	_with_root(t, func(p: RiderProfile):
		_fill(p)
		var ben := p.active_id
		var made := Backup.build(p)
		t.check(made.ok and made.message == "" and made.name.begins_with("roulibrr-backup-2") and made.name.ends_with(".zip"), "made: %s %s" % [made.name, made.message])
		var checked := Backup.check(made.bytes, made.name)
		t.check(checked.ok and [checked.riders, checked.rides, checked.routes] == [2, 3, 1], "its own backup is accepted: %s" % checked.message)
		t.check(not checked.files.keys().any(func(n): return "pack" in n or "current" in n or "devices" in n or n.ends_with("rides/index.json")),
			"no packs, devices, unfinished ride or ride index: %s" % [checked.files.keys()])
		Backup.delete_all(p)
		p.set_value("ftp_w", 111)
		_save_ride(1796200000)
		JsonFile.write(ROOT + "/packs/pack-2.ridepack", {})
		var said := Backup.restore(p, checked)
		t.check(said == "", "restored: %s" % said)
		t.check(p.active_id == ben and p.active_name() == "Ben" and p.data.ftp_w == 230 and p.colour_of(1) == 2, "Ben active, with his values")
		t.check(RideHistory.list().size() == 2 and WorkoutLibrary.in_tab(WorkoutLibrary.entries(), "My workouts").size() == 1, "his rides and workout")
		p.use_profile("")
		t.check(p.data.ftp_w == 280 and RideHistory.list().map(func(e): return e.id) == ["1796119200"], "the first rider's data only")
		t.check(ClimbBests.best("Alpe@1") == 3000 and ClimbBests.best("Prologue@1", "sprints.json") == 20, "bests")
		t.check(RouteLibrary._index().size() == 1 and RouteLibrary.load_route(RouteLibrary._index()[0].id) != null, "the route loads")
		t.check(FileAccess.file_exists(ROOT + "/packs/pack-2.ridepack"), "map packs stay")
		t.check(Array(DirAccess.get_directories_at(ROOT)).all(func(d): return not d.begins_with("restore-")), "no leftovers"))


func test_unreadable_ride_left_out(t) -> void:
	_with_root(t, func(p: RiderProfile):
		_fill(p)
		FileAccess.open(ROOT + "/rides/99.json", FileAccess.WRITE).store_string("{broken")
		var made := Backup.build(p)
		t.check(made.ok and made.message.begins_with("1 files could not be read"), "counted: %s" % made.message)
		var checked := Backup.check(made.bytes, "b.zip")
		t.check(checked.ok and checked.rides == 3, "and the backup is usable"))


func test_check_refuses(t) -> void:
	_with_root(t, func(p: RiderProfile):
		_fill(p)
		var good: Dictionary = Backup.check(Backup.build(p).bytes, "b.zip").files
		var before := _snapshot(ROOT)
		t.check(Backup.check(_zip(good), "b.zip").ok, "the unchanged files pass")
		var refused := func(what: String, changes: Dictionary, message := "b.zip is not a usable backup.") -> void:
			var files := good.duplicate()
			files.merge(changes, true)
			var checked := Backup.check(_zip(files), "b.zip")
			t.check(not checked.ok and checked.message == message, "%s: %s" % [what, checked.message])
		t.check(not Backup.check("hello".to_utf8_buffer(), "b.zip").ok, "not a zip")
		t.check(not Backup.check(PackedByteArray(), "b.zip").ok, "empty")
		t.check(not Backup.check(_zip({"profiles.json": good["profiles.json"]}), "b.zip").ok, "no manifest")
		refused.call("newer", {"manifest.json": {"app": "roulibrr", "format": 2}}, "b.zip needs a newer version of Roulibrr.")
		refused.call("another app", {"manifest.json": {"app": "gymmane", "format": 1}})
		for name in ["../evil.json", "/evil.json", "evil.json", "profile.json/x", "rides/../../evil.json", "profiles/p9/profile.json",
				"profiles/../profile.json", "routes/import-1.gpx", "rides/index.json", "rides"]:
			refused.call(name, {name: {}})
		refused.call("broken JSON", {"profile.json": "{broken".to_utf8_buffer()})
		refused.call("a list for a profile", {"profile.json": []})
		refused.call("a ride under another name", {"rides/5.json": good["rides/1796119200.json"]})
		refused.call("a route without its file", {"routes/index.json": [{"id": "import-7-7", "name": "X", "distance": 1.0, "ascent": 0.0, "bundled": false, "has_elevation": false}]})
		refused.call("a route id with a path", {"routes/index.json": [{"id": "../import-7", "name": "X"}]})
		var one := {"id": "", "name": "A"}
		for riders in [[], [one, one], [one, {"id": "../x", "name": "B"}], [one, {"id": "p1"}], [{"id": "p1", "name": "B"}],
				range(6).map(func(i): return {"id": "p%d" % i, "name": "R%d" % i})]:
			refused.call("riders %s" % [riders], {"profiles.json": {"active": "", "profiles": riders}})
		t.check(_snapshot(ROOT) == before, "checking changes nothing"))


func test_failed_import_puts_the_old_data_back(t) -> void:
	_with_root(t, func(p: RiderProfile):
		_fill(p)
		var checked := Backup.check(Backup.build(p).bytes, "b.zip")
		var before := _snapshot(ROOT)
		RouteLibrary.import_dir = ROOT + "/missing/routes"  # the last thing moved in has nowhere to go
		var said := Backup.restore(p, checked)
		t.check(said.begins_with("Could not import the backup: ") and said.ends_with("Your data is unchanged."), said)
		t.check(_snapshot(ROOT) == before, "all as before"))


## The app closed after each step of the swap, or of the recovery itself: the old data is back, or the import is complete.
func test_recover_from_each_phase(t) -> void:
	_with_root(t, func(p: RiderProfile):
		_fill(p)
		var before := _snapshot(ROOT)
		var move := func(from: String, to: String): DirAccess.rename_absolute(ROOT.path_join(from), ROOT.path_join(to))
		var same := func(phase: String):
			Backup.recover(ROOT)
			t.check(_snapshot(ROOT) == before and not DirAccess.dir_exists_absolute(ROOT + "/restore-old"), phase)
		same.call("nothing to undo")
		JsonFile.write(ROOT + "/restore-new/profile.json", {})
		same.call("while writing the new files")
		DirAccess.make_dir_absolute(ROOT + "/restore-old")
		move.call("rides", "restore-old/rides")
		move.call("profile.json", "restore-old/profile.json")
		same.call("while moving the old data out")
		var all := func():
			DirAccess.make_dir_absolute(ROOT + "/restore-old")
			for name in Backup._places(ROOT):
				move.call(name, "restore-old/" + name)
		all.call()
		JsonFile.write(ROOT + "/restore-old/moved", 1)
		JsonFile.write(ROOT + "/rides/7.json", {})
		JsonFile.write(ROOT + "/profile.json", {"ftp_w": 1})
		JsonFile.write(ROOT + "/restore-new/profiles.json", {})
		same.call("while moving the new data in")
		all.call()
		move.call("restore-old/rides", "rides")
		same.call("during the recovery, once the marker is gone")
		JsonFile.write(ROOT + "/restore-done/rides/1.json", {})
		same.call("after the import, while clearing up"))


func test_delete_history(t) -> void:
	_with_root(t, func(p: RiderProfile):
		_fill(p)
		var ben := p.active_id
		p.use_profile("")
		t.check(Backup.delete_history(p) == "", "deleted")
		t.check(RideHistory.list().is_empty() and ClimbBests.best("Alpe@1") == -1 and ClimbBests.best("Prologue@1", "sprints.json") == -1, "rides and bests gone")
		t.check(p.data.ftp_w == 280 and FileAccess.file_exists(ROOT + "/rides/current.jsonl") and RouteLibrary._index().size() == 1, "profile, unfinished ride and route stay")
		p.use_profile(ben)
		t.check(RideHistory.list().size() == 2, "Ben keeps his"))


func test_delete_all(t) -> void:
	_with_root(t, func(p: RiderProfile):
		_fill(p)
		JsonFile.write(ROOT + "/graphics.json", {})
		Backup.set_auto_folder(ROOT)
		t.check(Backup.delete_all(p) == "", "deleted")
		t.check(_snapshot(ROOT).keys() == [ROOT + "/profiles.json"], "nothing left: %s" % [_snapshot(ROOT).keys()])
		t.check(p.profiles.size() == 1 and p.active_name() == "Rider" and not p.toured and p.data.ftp_w == 200, "as on first launch")
		t.check(Backup.auto_settings().folder == "" and RidePacks.list().is_empty(), "auto backup off, no pack"))


func test_auto_backup(t) -> void:
	_with_root(t, func(p: RiderProfile):
		_save_ride(1796119200)
		var folder := ROOT + "/copies"
		DirAccess.make_dir_absolute(folder)
		t.check(Backup.auto_run(p) == "" and not FileAccess.file_exists(Backup.settings_path), "off: nothing happens")
		Backup.set_auto_folder(folder)
		Demo.active = true
		t.check(Backup.auto_run(p) == "" and DirAccess.get_files_at(folder).is_empty(), "nothing in a demo")
		Demo.active = false
		t.check(Backup.auto_run(p) == "" and Backup.auto_settings().last > 0, "written, and when")
		_save_ride(1796122800)
		Backup.auto_run(p)
		var files := DirAccess.get_files_at(folder)
		t.check(files.size() == 1 and RegEx.create_from_string("^roulibrr-auto-backup-[1-7]\\.zip$").search(files[0]) != null, "one file a day: %s" % [files])
		t.check(Backup.check(FileAccess.get_file_as_bytes(folder.path_join(files[0])), "a.zip").rides == 2, "with both rides")
		var last: int = Backup.auto_settings().last
		RiderProfile._remove_tree(folder)
		var said := Backup.auto_run(p)
		t.check(said.begins_with("Auto backup failed: ") and Backup.auto_settings() == {"folder": folder, "last": last, "error": said}, "folder gone: %s" % said)
		Backup.set_auto_folder("")
		t.check(Backup.auto_run(p) == "" and Backup.auto_settings() == {"folder": "", "last": 0, "error": ""}, "turned off"))
