class_name RouteLibrary
## Bundled routes (res://data/routes) and imported routes (user://routes, summarised in index.json).

const BUNDLED_DIR := "res://data/routes"
const OUTLINE_POINTS := 40
const TABS := ["Favourites", "My routes", "Library"]
const SORTS := ["default", "shortest first", "longest first", "most climbing"]
const CREDIT := "Bundled routes © OpenStreetMap contributors (ODbL), routed with BRouter, elevation from SRTM."

static var import_dir := "user://routes"
## The active rider's favourite route ids; the routes themselves are shared by every profile.
static var favorites_path := "user://route_favorites.json"
## The route for the next free ride, or null.
static var selected: Route = null
## Its id, remembered so an interrupted ride can continue on it; "" for a generated road.
static var selected_id := ""
static var _bundled := []
static var _outlines := {}


## Each entry says whether a map pack covers its start (real_terrain), checked now so packs added later count.
static func list() -> Array:
	if _bundled.is_empty():
		for file in DirAccess.get_files_at(BUNDLED_DIR):
			if file.ends_with(".gpx"):
				var route := Route.from_gpx(FileAccess.get_file_as_string(BUNDLED_DIR.path_join(file)))
				if route:
					_bundled.append(_summary(file.get_basename(), route, true))
	var all := _bundled + _index()
	var starred := _favorites()
	for e in all:
		e.favorite = e.id in starred
		e.real_terrain = e.has("start") and RidePacks.covers(e.start[0], e.start[1])
	return all


## As many as list() gives, without reading every bundled GPX: the main menu shows it at startup.
static func count() -> int:
	return Array(DirAccess.get_files_at(BUNDLED_DIR)).filter(func(f): return f.ends_with(".gpx")).size() + _index().size()


## tab is one of TABS; My routes holds the imported and drawn ones. Favourites come first, the rest keep their order.
static func in_tab(routes: Array, tab: String) -> Array:
	var starred := routes.filter(func(e): return e.favorite)
	if tab == "Favourites":
		return starred
	return (starred + routes.filter(func(e): return not e.favorite)).filter(func(e): return e.bundled == (tab == "Library"))


## filters: search, min_distance and max_distance in metres, min_ascent and max_ascent (each optional). The search
## ignores case, accents and punctuation.
static func filter(routes: Array, filters: Dictionary) -> Array:
	var search := PlaceSearch.plain(filters.get("search", "")).strip_edges()
	return routes.filter(func(e):
		return (search == "" or PlaceSearch.plain(e.name).contains(search)) \
			and e.distance >= filters.get("min_distance", 0.0) and e.distance <= filters.get("max_distance", INF) \
			and e.ascent >= filters.get("min_ascent", 0.0) and e.ascent <= filters.get("max_ascent", INF))


## by is one of SORTS; default keeps the order of in_tab().
static func sort(routes: Array, by: String) -> Array:
	var sorted := routes.duplicate()
	match by:
		"shortest first": sorted.sort_custom(func(a, b): return a.distance < b.distance)
		"longest first": sorted.sort_custom(func(a, b): return a.distance > b.distance)
		"most climbing": sorted.sort_custom(func(a, b): return a.ascent > b.ascent)
	return sorted


static func set_favorite(id: String, favorite: bool) -> void:
	var ids := _favorites()
	ids.erase(id)
	if favorite:
		ids.append(id)
	JsonFile.write(favorites_path, ids)


static func _favorites() -> Array:
	var ids = JsonFile.read(favorites_path)
	return ids if ids is Array else []


## Elevation missing from the GPX comes from the map packs, and their tiles along the route are read now.
static func load_route(id: String) -> Route:
	return load_file(_path(id))


## The route's shape for a small drawing: OUTLINE_POINTS points around (0, 0), its longer side 1 long. Empty when the
## file is gone. Kept once read: a long route takes about 50 ms.
static func outline(id: String) -> PackedVector2Array:
	if _outlines.has(id):
		return _outlines[id]
	var path := _path(id)
	var route: Route = Route.from_gpx(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	var points := PackedVector2Array()
	if route:
		for i in OUTLINE_POINTS:
			var p := route.pos[roundi(i * (route.pos.size() - 1.0) / (OUTLINE_POINTS - 1))]
			points.append(Vector2(p.x, p.z))  # x east, z south: screen y grows south too
		var box := Rect2(points[0], Vector2.ZERO)
		for p in points:
			box = box.expand(p)
		points = Transform2D(0.0, -box.get_center()) * points
		points = Transform2D.IDENTITY.scaled(Vector2.ONE / maxf(maxf(box.size.x, box.size.y), 1.0)) * points
	_outlines[id] = points
	return points


static func _path(id: String) -> String:
	return (import_dir if id.begins_with("import-") or id.begins_with("drawn-") else BUNDLED_DIR).path_join(id + ".gpx")


static func load_file(path: String) -> Route:
	var route := Route.from_gpx(FileAccess.get_file_as_string(path), path.get_file().get_basename(), RidePacks.height_at)
	if route:
		RidePacks.preload_route(route)
	return route


## Returns {ok, message, id}. The GPX text is kept as-is so it can be re-processed later.
static func import_gpx(text: String, file_name: String) -> Dictionary:
	var route := Route.from_gpx(text, file_name.get_basename(), RidePacks.height_at)
	if route == null:
		return {"ok": false, "message": TranslationServer.translate("%s has no usable track or route points.") % file_name}
	var id := "import-%d-%d" % [Time.get_unix_time_from_system(), randi() % 10000]
	DirAccess.make_dir_recursive_absolute(import_dir)
	var file := FileAccess.open(import_dir.path_join(id + ".gpx"), FileAccess.WRITE)
	if file == null or not file.store_string(text):
		return {"ok": false, "message": TranslationServer.translate("Could not save the route: %s") % error_string(FileAccess.get_open_error())}
	file.close()
	var index := _index()
	index.append(_summary(id, route, false))
	JsonFile.write(import_dir.path_join("index.json"), index)
	var warning := ""
	if route.elevation_source == "pack":
		warning = " " + TranslationServer.translate("Its elevation comes from the map pack.")
	elif not route.has_elevation:
		warning = " " + TranslationServer.translate("It has no elevation data, so it will be ridden flat.")
	return {"ok": true, "message": TranslationServer.translate("Imported %s.%s") % [route.name, warning], "id": id}


## Saves a route drawn in the route editor, over id when it is one, as a GPX with no elevation (it comes from the
## map pack each time the route loads) and its points in the index. Returns {ok, message, id}.
static func save_drawn(id: String, route_name: String, draft: RouteDraft) -> Dictionary:
	var route := draft.to_route(route_name)
	if route == null:
		return {"ok": false, "message": TranslationServer.translate("A route needs at least two points."), "id": id}
	if id == "":
		id = "drawn-%d-%d" % [Time.get_unix_time_from_system(), randi() % 10000]
	var body := PackedStringArray()
	for p in draft.track():
		body.append('<trkpt lat="%.7f" lon="%.7f"/>' % [p[0], p[1]])
	var text := '<?xml version="1.0" encoding="UTF-8"?>\n<gpx version="1.1" creator="Roulibrr"><trk><name>%s</name><trkseg>\n%s\n</trkseg></trk></gpx>\n' % [
		route_name.xml_escape(), "\n".join(body)]
	DirAccess.make_dir_recursive_absolute(import_dir)
	var file := FileAccess.open(import_dir.path_join(id + ".gpx"), FileAccess.WRITE)
	if file == null or not file.store_string(text):
		return {"ok": false, "message": TranslationServer.translate("Could not save the route: %s") % error_string(FileAccess.get_open_error()), "id": id}
	file.close()
	_outlines.erase(id)
	var entry := _summary(id, route, false)
	entry.drawn = draft.layout()
	var index := _index().filter(func(e): return e.id != id)
	index.append(entry)
	JsonFile.write(import_dir.path_join("index.json"), index)
	return {"ok": true, "message": "", "id": id}


## A drawn route as the editor opens it: {id, name, track: [[lat, lon]...], layout}, or {} when id is not one.
static func drawn(id: String) -> Dictionary:
	var found := _index().filter(func(e): return e.id == id and e.has("drawn"))
	if found.is_empty():
		return {}
	var track := []
	var parser := XMLParser.new()
	if parser.open(import_dir.path_join(id + ".gpx")) == OK:
		while parser.read() == OK:
			if parser.get_node_type() == XMLParser.NODE_ELEMENT and parser.get_node_name() == "trkpt":
				track.append([parser.get_named_attribute_value_safe("lat").to_float(), parser.get_named_attribute_value_safe("lon").to_float()])
	return {"id": id, "name": found[0].name, "track": track, "layout": found[0].drawn}


static func delete(id: String) -> void:
	_outlines.erase(id)
	DirAccess.remove_absolute(import_dir.path_join(id + ".gpx"))
	JsonFile.write(import_dir.path_join("index.json"), _index().filter(func(e): return e.id != id))
	if id in _favorites():
		set_favorite(id, false)


static func _index() -> Array:
	var index = JsonFile.read(import_dir.path_join("index.json"))
	return index if index is Array else []


static func _summary(id: String, route: Route, bundled: bool) -> Dictionary:
	return {"id": id, "name": route.name, "distance": route.distance, "ascent": route.ascent,
		"has_elevation": route.has_elevation, "bundled": bundled, "start": [route.lat[0], route.lon[0]]}
