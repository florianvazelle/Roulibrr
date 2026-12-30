class_name RoutesScreen
extends Control
## Bundled, imported and drawn routes beside a preview of the selected one, GPX import, the route editor, map packs
## (real terrain), and the start of a free ride. Laid out like the workouts screen.

const CLIMBING := [["Any climbing", 0, INF], ["Up to 300 m climbing", 0, 300], ["300-1000 m climbing", 300, 1000],
	["Over 1000 m climbing", 1000, INF]]

## The route to select when the screen opens, set by the route editor; "" for the first.
static var open_id := ""
## The map pack's big roads and towns for the preview's map: 0.6 s to load, so kept until a ride or a pack change.
static var _roads: RouteDraft

var _tab := "Library"
var _tabs: Control  # their text carries each tab's count
var _search: LineEdit
var _distances := []  # [text, from, to] in metres: round numbers in the rider's unit
var _distance: OptionButton
var _climbing: OptionButton
var _sort: OptionButton
var _count: Label
var _list: VBoxContainer
var _details: VBoxContainer
var _page_scroll: ScrollContainer  # small windows: one scroll for the list and the preview under it
var _draw: Button  # New route: enabled once a pack with roads is installed
var _start: Button
var _entry := {}  # the selected route, as RouteLibrary.list() gives it
var _route: Route  # the same one loaded, or null when it can't be read
var _map_box: MarginContainer  # holds the preview's map


func _ready() -> void:
	var compact := UI.is_compact(get_viewport().get_visible_rect().size)
	var box := UI.screen(self, "Routes", true, 1200.0)  # a list beside a preview needs the room
	var band: HBoxContainer = box.get_child(0).get_child(0)
	var top := UI.row(box)
	var intro := UI.label(top, "Real roads with their real gradient. Bring your own as a GPX file.", "MutedLabel")
	intro.size_flags_horizontal = SIZE_EXPAND_FILL
	intro.size_flags_vertical = SIZE_SHRINK_CENTER
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.visible = not compact
	if not OS.has_feature("web"):  # packs are hundreds of MB: not in browser storage for now
		_draw = UI.button(top, "New route", func(): _edit(""))
	UI.button(top, "Import GPX", func(): FilePicker.open_text(self, "gpx", _on_file))
	if not OS.has_feature("web"):
		UI.button(top, "Import map pack", func(): FilePicker.open_path(self, "ridepack", _on_pack))
	var split := UI.split(box, compact)
	_details = split.details
	_page_scroll = split.page_scroll
	_tabs = UI.library_tabs(band, split.left, compact, RouteLibrary.TABS, _tab, _pick_tab)
	_build_filters(split.left)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	split.left.add_child(_list)
	_start = UI.footer(box, UI.go.bind(get_tree(), "main_menu"), "Ride", _ride).get_node("Main")
	var back_to := open_id
	open_id = ""
	if RouteLibrary.list().any(func(e): return e.id == back_to):
		_tab = "My routes"
		UI.show_tab(_tabs, RouteLibrary.TABS, _tab)
	_open_id(back_to)


func _build_filters(parent: Control) -> void:
	var miles: bool = Profile.imperial()
	var unit := "mi" if miles else "km"
	var metres := RiderProfile.M_PER_MI if miles else 1000.0
	var near := 12 if miles else 20
	var far := 25 if miles else 40
	_distances = [[tr("Any distance"), 0.0, INF], [tr("Up to %s") % ("%d %s" % [near, unit]), 0.0, near * metres],
		["%d-%d %s" % [near, far, unit], near * metres, far * metres], [tr("Over %s") % ("%d %s" % [far, unit]), far * metres, INF]]
	_search = UI.search_field(parent, "Search by name", _refresh_list)
	var filters := UI.filter_row(parent)
	_distance = UI.filter_menu(filters, _distances.map(func(d): return d[0]), _refresh_list)
	_climbing = UI.filter_menu(filters, CLIMBING.map(func(c): return c[0]), _refresh_list)
	_sort = UI.filter_menu(filters, RouteLibrary.SORTS.map(func(s): return tr("Sort: %s") % tr(s)), _refresh_list)
	_count = UI.filter_count(parent, func():
		_clear_filters()
		_refresh_list())


func _clear_filters() -> void:
	_search.text = ""
	for menu in [_distance, _climbing, _sort]:
		menu.selected = 0


## The routes of the open tab that match the filters, sorted.
func _shown(all: Array) -> Array:
	var distance: Array = _distances[_distance.selected]
	var climbing: Array = CLIMBING[_climbing.selected]
	return RouteLibrary.sort(RouteLibrary.filter(RouteLibrary.in_tab(all, _tab), {"search": _search.text,
		"min_distance": distance[1], "max_distance": distance[2], "min_ascent": climbing[1], "max_ascent": climbing[2]}),
		RouteLibrary.SORTS[_sort.selected])


func _pick_tab(tab: String) -> void:
	_tab = tab
	UI.show_tab(_tabs, RouteLibrary.TABS, tab)
	_refresh_list()


## Opens a route by id, read again from the library; the first one listed when it is gone.
func _open_id(id: String) -> void:
	var all := RouteLibrary.list()
	var found := all.filter(func(e): return e.id == id) + _shown(all)
	_open(found[0] if found else {})


func _refresh_list() -> void:
	var kept := UI.kept_row(_list)
	for child in _list.get_children():
		child.queue_free()
	if _draw:  # a pack was imported or deleted
		_draw.disabled = not RouteDraft.available()
		_draw.tooltip_text = tr("Install a map pack with roads to draw routes. Older packs must be rebuilt.") \
			if _draw.disabled else ""
	var all := RouteLibrary.list()
	UI.tab_counts(_tabs, RouteLibrary.TABS, RouteLibrary.TABS.map(func(t): return RouteLibrary.in_tab(all, t).size()))  # without the filters
	var routes := _shown(all)
	_count.text = (tr("%d route") if routes.size() == 1 else tr("%d routes")) % routes.size()
	if RouteLibrary.in_tab(all, _tab).is_empty():
		var empty := UI.label(_list, "Routes you import or draw are kept here.", "MutedLabel")
		if _tab == "Favourites":
			empty.text = "Star a route to keep it here."
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	elif routes.is_empty():
		UI.label(_list, "No route matches these filters.", "MutedLabel")
	for e in routes:
		_row(e)
	if _tab == "My routes":
		_pack_rows()
	UI.refocus_row(_list, kept)


## Name, distance · climbing, and the favourite star.
func _row(e: Dictionary) -> void:
	var on: bool = e.id == _entry.get("id")
	UI.library_row(_list, e.id, e.name, tr("%s · %d m climbing") % [Profile.format_distance(e.distance), roundi(e.ascent)],
		on, e.favorite, func():
			_open(e)
			if _page_scroll:  # small windows: the preview sits under the list, so go down to it
				(func(): _page_scroll.scroll_vertical = int(_details.get_parent().position.y)).call_deferred(),
		func(starred):
			RouteLibrary.set_favorite(e.id, starred)
			_refresh_list())


func _pack_rows() -> void:
	var packs := RidePacks.list()
	if packs:
		UI.section(_list, "Map packs")
	for p in packs:
		var detail := String.humanize_size(p.size)
		if p.format < 2:
			detail += " · " + tr("rebuild it to draw routes")
		var line: HBoxContainer = UI.list_row(_list, p.name, detail, func(): pass, false).get_child(0)
		var delete := UI.button(line, "Delete", func(): UI.confirm(self, tr("Delete %s?") % p.name, "Delete", func():
			RidePacks.delete(p.id)
			_roads = null
			_open_id(_entry.get("id", ""))))  # its elevation may have come from the pack
		delete.mouse_filter = MOUSE_FILTER_STOP  # inside the row, it takes its own clicks


## Shows a route in the preview and makes it the one Ride starts; {} empties the preview.
func _open(entry: Dictionary) -> void:
	_entry = entry
	_route = RouteLibrary.load_route(entry.id) if entry else null
	_start.disabled = _route == null
	for child in _details.get_children():
		child.queue_free()
	_refresh_list()
	if entry.is_empty():
		return
	var head := UI.row(_details, 8)  # the name beside its buttons, so the preview fits without scrolling
	var title := UI.label(head, entry.name, "SectionLabel")
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.size_flags_vertical = SIZE_SHRINK_CENTER
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.clip_text = true
	title.tooltip_text = entry.name
	title.mouse_filter = MOUSE_FILTER_PASS
	if entry.has("drawn") and RouteDraft.available():
		UI.button(head, "Edit", _edit.bind(entry.id))
	if not entry.bundled:
		UI.button(head, "Delete", func(): UI.confirm(self, tr("Delete %s?") % entry.name, "Delete", func():
			RouteLibrary.delete(entry.id)
			_open_id("")))
	if _route == null:
		UI.status(_details, "This route can't be read.", "error").autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		return
	if not _route.has_elevation:
		UI.status(_details, "No elevation data: ridden flat", "warn").autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var stats := UI.row(_details, 32)
	UI.metric(stats, "Distance", "").set_value(Profile.format_distance(_route.distance))
	UI.metric(stats, "Climbing", "m").set_value(str(roundi(_route.ascent)))
	_map_box = MarginContainer.new()
	_map_box.custom_minimum_size.y = 180 if _page_scroll else 60
	_map_box.size_flags_vertical = SIZE_EXPAND_FILL  # the height the rest leaves
	_details.add_child(_map_box)
	if _route.has_elevation:
		var profile := ElevationProfile.new()
		profile.custom_minimum_size.y = 100
		profile.show_scale = true
		profile.miles = Profile.data.units == "imperial"
		profile.route = _route
		_details.add_child(profile)
	_fill_map()
	if _roads == null and _on_road_pack():  # after the screen is shown, with the plain shape meanwhile
		get_tree().create_timer(UI.SLOW).timeout.connect(_load_roads)


## Whether the pack with roads covers the start of the open route.
func _on_road_pack() -> bool:
	return _entry.has("start") and RouteDraft.available() \
		and RidePacks.tile_name(_entry.start[0], _entry.start[1]) in RidePacks.road_pack().tiles


func _load_roads() -> void:
	if _roads == null and _on_road_pack():
		_roads = RouteDraft.new()
		_roads.open()
		_fill_map()


## The route on the map pack's relief, big roads and towns, or its shape alone without a pack there.
func _fill_map() -> void:
	if _route == null:
		return
	for child in _map_box.get_children():
		child.queue_free()
	if _roads and _on_road_pack():
		var map := RouteDrawMap.new()
		map.custom_minimum_size = Vector2.ZERO
		_map_box.add_child(map)
		map.show_route(_roads, _route)
	else:
		var shape := RouteMap.new()
		shape.custom_minimum_size = Vector2.ZERO
		shape.route = _route
		_map_box.add_child(shape)


func _edit(id: String) -> void:
	RouteEditor.pending = {"id": id}
	UI.go(get_tree(), "route_editor")


func _on_pack(file_name: String, path: String) -> void:
	var result := RidePacks.import(path, file_name)
	Notify.result(result)
	if result.ok:
		_roads = null
		_pick_tab("My routes")  # the packs are listed there
		_open_id(_entry.get("id", ""))  # the pack may give the open route its elevation


func _on_file(file_name: String, text: String) -> void:
	var result := RouteLibrary.import_gpx(text, file_name)
	Notify.result(result)
	if result.ok:
		_clear_filters()  # they could hide the new route
		_pick_tab("My routes")
		_open_id(result.id)


func _ride() -> void:
	_roads = null  # memory the ride can use
	RouteLibrary.selected = _route
	RouteLibrary.selected_id = _entry.id
	UI.go(get_tree(), "free_ride")
