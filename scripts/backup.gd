class_name Backup
## One .zip with every rider's data and the imported routes: made, checked, put back; and deleting data.
## The .zip mirrors the root folder: manifest.json, profiles.json, each rider's files, routes/.

const FORMAT := 1
## Folders in the root while an import replaces the data; see restore() and recover().
const NEW := "restore-new"
const OLD := "restore-old"
const DONE := "restore-done"

static var settings_path := "user://auto_backup.json"  # per device: {folder, last, error}


## {ok: bool, message: String, bytes: PackedByteArray, name: String}. message: the failure, or how many files were
## left out (ok is true), or "". name: roulibrr-backup-YYYY-MM-DD-HHMM.zip.
## shortcut: the whole backup is in memory and holds every ride each time; stream it to the file if it passes ~100 MB.
static func build(profile: Node) -> Dictionary:
	var files := {"manifest.json": _json({"app": "roulibrr", "format": FORMAT,
			"version": str(ProjectSettings.get_setting("application/config/version", "")), "created": int(Time.get_unix_time_from_system())}),
		"profiles.json": _json({"active": profile.active_id, "profiles": profile.profiles, "toured": profile.toured})}
	var skipped := 0
	for p in profile.profiles:
		var dir: String = profile.profile_dir(p.id)
		for file in RiderProfile.PROFILE_FILES:
			if file != "rides" and FileAccess.file_exists(dir.path_join(file)):
				skipped += _add(files, _prefix(p.id), file, dir)
		var rides := dir.path_join("rides")
		for file in _files_in(rides):
			if file.ends_with(".json") and file != "index.json":  # the index is rebuilt from the rides
				skipped += _add(files, _prefix(p.id), "rides/" + file, dir)
	var routes := []
	for entry in RouteLibrary._index():
		if _route_ok(entry) and _add(files, "routes/", entry.id + ".gpx", RouteLibrary.import_dir) == 0:
			routes.append(entry)
		else:
			skipped += 1
	files["routes/index.json"] = _json(routes)
	var tmp := _temp_zip()
	DirAccess.make_dir_recursive_absolute(tmp.get_base_dir())
	var zip := ZIPPacker.new()
	var err := zip.open(tmp)
	if err == OK:
		for name in files:
			for step in [zip.start_file.bind(name), zip.write_file.bind(files[name]), zip.close_file]:
				if err == OK:
					err = step.call()
		var closed := zip.close()
		err = closed if err == OK else err
	var bytes := FileAccess.get_file_as_bytes(tmp) if err == OK else PackedByteArray()
	if err == OK and bytes.is_empty():
		err = FileAccess.get_open_error() if FileAccess.get_open_error() != OK else ERR_FILE_CANT_READ
	DirAccess.remove_absolute(tmp)
	var now := int(Time.get_unix_time_from_system())
	var message := ""
	if err != OK:
		message = TranslationServer.translate("Could not make the backup: %s") % error_string(err)
	elif skipped:
		message = TranslationServer.translate("%d files could not be read and are not in the backup.") % skipped
	return {"ok": err == OK, "message": message, "bytes": bytes,
		"name": ActivityExport.file_name(now, Time.get_time_zone_from_system().bias, "zip", "roulibrr-backup")}


## Changes nothing. {ok, message, riders: int, rides: int, routes: int, files: {entry name: PackedByteArray}}.
static func check(bytes: PackedByteArray, file_name: String) -> Dictionary:
	var out := {"ok": false, "message": TranslationServer.translate("%s is not a usable backup.") % file_name,
		"riders": 0, "rides": 0, "routes": 0, "files": {}}
	var files := _unzip(bytes)
	var manifest = _parsed(files, "manifest.json")
	if not (manifest is Dictionary and manifest.get("app") is String and manifest.app == "roulibrr" and manifest.get("format") is float):
		return out
	if manifest.format > FORMAT:
		out.message = TranslationServer.translate("%s needs a newer version of Roulibrr.") % file_name
		return out
	var prefixes := _rider_prefixes(_parsed(files, "profiles.json"))
	if prefixes.is_empty():
		return out
	var routes = _parsed(files, "routes/index.json") if files.has("routes/index.json") else []
	if not routes is Array or not routes.all(_route_ok):
		return out
	var allowed := ["manifest.json", "profiles.json", "routes/index.json"]
	for entry in routes:
		if not files.has("routes/%s.gpx" % entry.id):
			return out
		allowed.append("routes/%s.gpx" % entry.id)
	var rides := 0
	for name: String in files:
		if name in allowed:
			continue
		var prefix := name.substr(0, name.find("/", len("profiles/")) + 1) if name.begins_with("profiles/") else ""
		if prefix not in prefixes or not _rider_file_ok(name.trim_prefix(prefix), files[name]):
			return out
		rides += int(name.trim_prefix(prefix).begins_with("rides/"))
	return {"ok": true, "message": "", "riders": prefixes.size(), "rides": rides, "routes": routes.size(), "files": files}


## Puts a checked backup in place and activates its rider. "" when done, else the message (old data is back).
static func restore(profile: Node, checked: Dictionary) -> String:
	var root: String = profile.root
	recover(root)
	var err := _swap(root, checked.files)
	if err != OK:
		recover(root)
		return TranslationServer.translate("Could not import the backup: %s Your data is unchanged.") % (error_string(err) + ".")
	_reload(profile)
	return ""


## Undoes an import the app closed in the middle of; does nothing otherwise. Called by RiderProfile._ready() first.
static func recover(root: String) -> void:
	var old := root.path_join(OLD)
	if DirAccess.dir_exists_absolute(old):
		var places := _places(root)
		var marker := old.path_join("moved")
		if FileAccess.file_exists(marker):  # all the old data is in OLD, so what is in place came from the backup
			for name in places:
				RiderProfile._remove_tree(places[name])
			if DirAccess.remove_absolute(marker) != OK:
				return  # with the marker still there, the next start would delete what is moved back below
		for name in places:
			if _exists(old.path_join(name)):
				DirAccess.rename_absolute(old.path_join(name), places[name])
		DirAccess.remove_absolute(old)  # only when empty: a file that could not move back waits for the next start
	RiderProfile._remove_tree(root.path_join(NEW))
	RiderProfile._remove_tree(root.path_join(DONE))


## The active rider's rides and bests. "" when done, else the message.
static func delete_history(profile: Node) -> String:
	var dir: String = profile.profile_dir(profile.active_id)
	var rides := dir.path_join("rides")
	var targets := Array(_files_in(rides)).filter(func(f): return f != "current.jsonl").map(func(f): return rides.path_join(f))
	var err := _remove(targets + [dir.path_join("climbs.json"), dir.path_join("sprints.json")])
	Progress.clear()
	return "" if err == OK else TranslationServer.translate("Could not delete the history: %s") % error_string(err)


## Everything. "" when done, else the message. The caller then starts the tour.
static func delete_all(profile: Node) -> String:
	var root: String = profile.root
	var trainer := _autoload(profile, "Trainer")
	var graphics := _autoload(profile, "Graphics")
	if trainer:
		for kind in TrainerService.SLOTS:
			trainer.disconnect_kind(kind)  # a connected one would be remembered again
	set_auto_folder("")  # gives back the folder's permission
	var err := _remove(_places(root).values() + [root.path_join(NEW), root.path_join(OLD), root.path_join(DONE), RidePacks.dir,
		trainer.devices_path if trainer else root.path_join("devices.json"),
		graphics.settings_path if graphics else root.path_join("graphics.json"), settings_path])
	RidePacks._changed()
	_reload(profile)
	if graphics:
		var fullscreen: bool = graphics.settings.fullscreen
		graphics.load_settings()
		if fullscreen:
			graphics.set_fullscreen(false)
	return "" if err == OK else TranslationServer.translate("Some data could not be deleted: %s") % error_string(err)


## False on the web.
static func auto_supported() -> bool:
	return not OS.has_feature("web")


## {folder: String ("" is off), last: int (unix time of the last success, 0 for none), error: String ("" when the last one worked)}
static func auto_settings() -> Dictionary:
	var stored = JsonFile.read(settings_path)
	if not (stored is Dictionary and stored.get("folder") is String and stored.get("last") is float and stored.get("error") is String):
		return {"folder": "", "last": 0, "error": ""}
	return {"folder": stored.folder, "last": int(stored.last), "error": stored.error}


## "" turns it off. Resets last and error, and on Android keeps (or gives back) the permission to the folder.
static func set_auto_folder(folder: String) -> void:
	var before: String = auto_settings().folder
	if before != folder:
		_keep_permission(before, false)
	_keep_permission(folder, true)
	_save_auto({"folder": folder, "last": 0, "error": ""})


## Writes today's file and records the result. "" when written, off or in a demo; else the message.
static func auto_run(profile: Node) -> String:
	var auto := auto_settings()
	if auto.folder == "" or Demo.active or not auto_supported():
		return ""
	var built := build(profile)
	var error: String = "" if built.ok else built.message
	if built.ok:
		# One fixed name per weekday, 1 for Monday: nothing to list or delete, which Android folder URIs may not allow.
		var weekday: int = Time.get_datetime_dict_from_system().weekday
		var name := "roulibrr-auto-backup-%d.zip" % (7 if weekday == Time.WEEKDAY_SUNDAY else weekday)
		var file := FileAccess.open(auto.folder + "#" + name if _is_uri(auto.folder) else auto.folder.path_join(name), FileAccess.WRITE)
		if file == null:
			error = error_string(FileAccess.get_open_error())
		elif not file.store_buffer(built.bytes):
			error = error_string(file.get_error())
		else:
			file.close()
			auto.last = int(Time.get_unix_time_from_system())
	auto.error = TranslationServer.translate("Auto backup failed: %s") % error if error else ""
	_save_auto(auto)
	return auto.error


static func _save_auto(auto: Dictionary) -> void:
	var err := JsonFile.write(settings_path, auto)
	if err != OK:
		push_error("Cannot save the auto backup setting: %s" % error_string(err))


static func _is_uri(folder: String) -> bool:
	return folder.begins_with("content://")


static func _keep_permission(folder: String, keep: bool) -> void:
	if _is_uri(folder) and Engine.has_singleton("AndroidRuntime"):
		Engine.get_singleton("AndroidRuntime").updatePersistableUriPermission(folder, keep)


## Replaces the data with files. After an error, recover() puts the old data back.
static func _swap(root: String, files: Dictionary) -> Error:
	var staged := root.path_join(NEW)
	for name in files:
		var path := staged.path_join(name)
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		var err := _write(path, files[name])
		if err != OK:
			return err
	var places := _places(root)
	var old := root.path_join(OLD)
	var err := DirAccess.make_dir_recursive_absolute(old)
	if err == OK:
		err = _move(places.keys(), func(n): return places[n], func(n): return old.path_join(n))
	if err == OK:
		err = _write(old.path_join("moved"), "1".to_utf8_buffer())
	if err == OK:
		err = _move(places.keys(), func(n): return staged.path_join(n), func(n): return places[n])
	if err == OK:
		err = DirAccess.rename_absolute(old, root.path_join(DONE))  # from here on the import stands
	if err == OK:
		recover(root)  # clears what is left
	return err


## Moves each name that exists.
static func _move(names: Array, from: Callable, to: Callable) -> Error:
	for name in names:
		if _exists(from.call(name)):
			var err := DirAccess.rename_absolute(from.call(name), to.call(name))
			if err != OK:
				return err
	return OK


static func _write(path: String, bytes: PackedByteArray) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	return OK if file.store_buffer(bytes) else file.get_error()


## What an import replaces: {name in the backup: where it lives}.
static func _places(root: String) -> Dictionary:
	var places := {"routes": RouteLibrary.import_dir}
	for name in ["profiles.json", "profiles"] + RiderProfile.PROFILE_FILES:
		places[name] = root.path_join(name)
	return places


static func _reload(profile: Node) -> void:
	RouteLibrary.selected = null
	RouteLibrary.selected_id = ""
	RouteLibrary._outlines.clear()
	profile.load_profiles()
	profile.use_profile(profile.active_id)


static func _autoload(profile: Node, name: String) -> Node:
	return profile.get_node_or_null("/root/" + name) if profile.is_inside_tree() else null


static func _exists(path: String) -> bool:
	return FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path)


static func _files_in(dir: String) -> PackedStringArray:
	return DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray()


## Removes files and folders. Goes on after a failure, and returns the first one.
static func _remove(paths: Array) -> Error:
	var first := OK
	for path in paths:
		RiderProfile._remove_tree(path)
		if _exists(path) and first == OK:
			first = DirAccess.remove_absolute(path)
			if first == OK and _exists(path):
				first = FAILED
	return first


## Next to the setting, so tests move it too.
static func _temp_zip() -> String:
	return settings_path.get_base_dir().path_join("backup.tmp.zip")


static func _json(data: Variant) -> PackedByteArray:
	return JSON.stringify(data).to_utf8_buffer()


## "" for the first rider, whose files are in the root.
static func _prefix(id: String) -> String:
	return "" if id == "" else "profiles/%s/" % id


## Adds dir/name to files as prefix + name when check() would accept it. Returns how many were left out: 0 or 1.
static func _add(files: Dictionary, prefix: String, name: String, dir: String) -> int:
	var bytes := FileAccess.get_file_as_bytes(dir.path_join(name))
	if bytes.is_empty() or not (prefix == "routes/" or _rider_file_ok(name, bytes)):
		return 1
	files[prefix + name] = bytes
	return 0


## Every file of the .zip, or {} when it can't be read. ZIPReader only reads from a path.
static func _unzip(bytes: PackedByteArray) -> Dictionary:
	var tmp := _temp_zip()
	DirAccess.make_dir_recursive_absolute(tmp.get_base_dir())
	var files := {}
	var zip := ZIPReader.new()
	if _write(tmp, bytes) == OK and zip.open(tmp) == OK:
		for name in zip.get_files():
			if not name.ends_with("/"):  # folders, added by other .zip tools
				files[name] = zip.read_file(name)
		zip.close()
	DirAccess.remove_absolute(tmp)
	return files


static func _parsed(files: Dictionary, name: String) -> Variant:
	return JSON.parse_string(files[name].get_string_from_utf8()) if files.has(name) else null


## Where each rider's files are in the .zip, or [] when profiles.json is not one the app would write.
static func _rider_prefixes(stored: Variant) -> Array:
	if not (stored is Dictionary and stored.get("profiles") is Array and stored.get("active") is String):
		return []
	if stored.profiles.is_empty() or stored.profiles.size() > RiderProfile.MAX_PROFILES:
		return []
	var id_re := RegEx.create_from_string("\\A(p\\d+x*)?\\z")  # it names a folder
	var prefixes := []
	for p in stored.profiles:
		if not (p is Dictionary and p.get("id") is String and id_re.search(p.id) and p.get("name") is String and p.name.strip_edges()):
			return []
		if p.name.length() > RiderProfile.NAME_MAX or not (p.get("colour", 0.0) is float and p.get("colour", 0.0) >= 0.0):
			return []
		if _prefix(p.id) in prefixes:
			return []
		prefixes.append(_prefix(p.id))
	return prefixes if _prefix(stored.active) in prefixes else []


## name is one of a rider's own files, or rides/<id>.json, and holds what its reader expects.
static func _rider_file_ok(name: String, bytes: PackedByteArray) -> bool:
	var ride_id := name.trim_prefix("rides/").trim_suffix(".json") if name.begins_with("rides/") and name.ends_with(".json") else ""
	if ride_id == "index" or not (ride_id.is_valid_filename() if ride_id else name in RiderProfile.PROFILE_FILES and name != "rides"):
		return false
	var data = JSON.parse_string(bytes.get_string_from_utf8())
	if ride_id == "":
		return data is Array if name == "route_favorites.json" else data is Dictionary
	return data is Dictionary and data.get("id") is String and data.id == ride_id and data.get("start") is float \
		and data.get("samples") is Dictionary and data.get("summary") is Dictionary \
		and ["moving_time", "distance", "avg_power", "tss"].all(func(key): return data.summary.has(key))


## An entry of routes/index.json the library can list; its id names a file.
static func _route_ok(entry: Variant) -> bool:
	if not (entry is Dictionary and entry.get("id") is String and RegEx.create_from_string("\\A(import|drawn)-[\\d-]+\\z").search(entry.id)):
		return false
	var start = entry.get("start", [0.0, 0.0])
	return entry.get("name") is String and entry.get("distance") is float and entry.get("ascent") is float \
		and entry.get("bundled") is bool and not entry.bundled and entry.get("has_elevation") is bool \
		and start is Array and start.size() == 2 and start.all(func(v): return v is float)
