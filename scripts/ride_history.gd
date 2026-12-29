class_name RideHistory
## Saved rides on the device: one JSON file per ride plus an index for the history list.

static var dir := "user://rides"


## Index entries, newest first. Rebuilt from the ride files if the index is missing or broken; entries
## with older ride facts (RideFacts.VERSION) are brought up to date from their files once.
static func list() -> Array:
	var index = JsonFile.read(dir.path_join("index.json"))
	if not index is Array:
		return _rebuild_index()
	var stale := false
	for k in index.size():
		if not index[k].get("unreadable", false) and index[k].get("facts_v") != RideFacts.VERSION:
			var ride = load_ride(index[k].id)
			index[k] = _entry(ride) if ride and ride.has("summary") else {"id": index[k].id, "start": index[k].start, "unreadable": true}
			stale = true
	if stale:
		_write_index(index)
	return index


static func save(ride: Dictionary) -> Error:
	Progress.clear()
	var err := JsonFile.write(_path(ride.id), ride)
	if err != OK:
		return err
	var index := list().filter(func(e): return e.id != ride.id)
	index.append(_entry(ride))
	return _write_index(index)


## Returns the ride, or null when its file can't be read.
static func load_ride(id: String) -> Variant:
	var ride = JsonFile.read(_path(id))
	return ride if ride is Dictionary and ride.has("samples") else null


static func delete(id: String) -> Error:
	Progress.clear()
	if FileAccess.file_exists(_path(id)):
		var err := DirAccess.remove_absolute(_path(id))
		if err != OK:
			return err
	return _write_index(list().filter(func(e): return e.id != id))


static func _path(id: String) -> String:
	return dir.path_join(id + ".json")


## The workout or route name, or "Free ride".
static func title(ride: Dictionary) -> String:
	return ride.workout.name if ride.has("workout") else ride.get("route", "Free ride")


static func _entry(ride: Dictionary) -> Dictionary:
	var s: Dictionary = ride.summary
	return {"id": ride.id, "start": ride.start, "title": title(ride), "moving_time": s.moving_time, "distance": s.distance,
		"avg_power": s.avg_power, "tss": s.tss, "has_positions": GpxWriter.has_positions(ride),
		"facts": RideFacts.of(ride), "facts_v": RideFacts.VERSION}


static func _write_index(index: Array) -> Error:
	index.sort_custom(func(a, b): return float(a.start) > float(b.start))  # float(): one odd entry must not stop the save
	return JsonFile.write(dir.path_join("index.json"), index)


static func _rebuild_index() -> Array:
	var index := []
	if not DirAccess.dir_exists_absolute(dir):
		return index
	for file in DirAccess.get_files_at(dir):
		if not file.ends_with(".json") or file == "index.json":
			continue
		var id := file.get_basename()
		var ride = load_ride(id)
		if ride and ride.has("summary"):
			index.append(_entry(ride))
		else:
			index.append({"id": id, "start": int(id) if id.is_valid_int() else 0, "unreadable": true})
	_write_index(index)
	return index
