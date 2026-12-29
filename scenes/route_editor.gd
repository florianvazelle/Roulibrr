class_name RouteEditor
extends Control
## Draws the rider's own route on the road pack's map (RouteDraft, RouteDrawMap): a name, distance and climbing,
## the elevation profile, a place search, undo and clear, then Save or Ride. Opened from the routes screen.

## Set before opening: {id} of a drawn route to edit, or {} for a new one.
static var pending := {}

var _id := ""
var _dirty := false
var _draft := RouteDraft.new()
var _name: LineEdit
var _search: LineEdit
var _results: PanelContainer  # the places found, over the map
var _rows: VBoxContainer
var _footer: Control
var _distance: UI.Metric
var _climbing: UI.Metric
var _map: RouteDrawMap
var _level: Label
var _hint := ""  # the editor's own notification, cleared once a tap is accepted
var _profile: ElevationProfile
var _opened := false


func _ready() -> void:
	var p := pending
	pending = {}
	_id = p.get("id", "")
	var compact := UI.is_compact(get_viewport().get_visible_rect().size)
	var box := UI.screen(self, "Edit route" if _id else "New route", true, UI.WIDE_WIDTH)
	var top := UI.row(box, 16)
	_name = UI.field(top, "Name", tr("My route"))
	_name.text = tr("My route")
	_name.text_changed.connect(func(_t): _dirty = true)
	_search = UI.field(top, "Find a place", "")
	_search.right_icon = load("res://assets/ui/icons/search.svg")
	_search.select_all_on_focus = true
	_search.text_changed.connect(_find)
	_search.text_submitted.connect(_on_search_enter)
	var stats := UI.row(top, 18)
	var size := "SectionLabel" if compact else "MetricLabel"
	_distance = UI.metric(stats, "Distance", "", size)
	_climbing = UI.metric(stats, "Climbing", "m", size)
	_map = RouteDrawMap.new()
	_map.size_flags_vertical = SIZE_EXPAND_FILL
	if compact:
		_map.custom_minimum_size.y = 60  # whatever the name, totals, profile and buttons leave
	box.add_child(_map)
	_level = UI.label(_map, "", "MutedLabel")
	_level.position = Vector2(10, 6)
	_level.add_theme_color_override("font_outline_color", UI.C.bg)
	_level.add_theme_constant_override("outline_size", 6)
	_level.mouse_filter = MOUSE_FILTER_IGNORE
	_map.add_to_group("notify_anchor")  # hints sit at the bottom of the map
	_map.set_meta("notify_side", "bottom")
	_profile = ElevationProfile.new()
	_profile.custom_minimum_size = Vector2(0, 30 if compact else 64)
	box.add_child(_profile)
	var bar := UI.footer(box, _back, "Ride", _ride)
	var main := bar.get_node("Main")
	for b in [UI.button(bar, "Undo", _undo), UI.button(bar, "Clear", _clear), UI.button(bar, "Save", _save)]:
		bar.move_child(b, main.get_index())
	_footer = bar
	_results = PanelContainer.new()
	_results.add_theme_stylebox_override("panel", UI.box(UI.C.panel, UI.C.border, UI.RADIUS, 6, 0.0, true))
	_results.hide()
	add_child(_results)
	_rows = UI.scroll(_results, 4)
	resized.connect(_results.hide)
	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	if not _draft.open():
		_search.editable = false
		_say(tr("Install a map pack with roads to draw routes. Older packs must be rebuilt."))
		return
	if _id:
		var saved := RouteLibrary.drawn(_id)
		if saved.is_empty() or not _draft.restore(saved.track, saved.layout):
			_say(tr("This route can't be read."), "error")
		else:
			_name.text = saved.name
	_map.tapped.connect(_on_tap)
	_map.view_settled.connect(_on_view)
	_map.resized.connect(_first_view, CONNECT_ONE_SHOT)
	_refresh()


## Once the map has its size: the whole pack, or the route being edited.
func _first_view() -> void:
	_map.open(_draft)
	var t := _draft.track()
	if t.size() >= 2:
		var area := [90.0, 180.0, -90.0, -180.0]
		for q in t:
			area = [minf(area[0], q[0]), minf(area[1], q[1]), maxf(area[2], q[0]), maxf(area[3], q[1])]
		_map.fit(area)
	_opened = true


func _on_view() -> void:
	_map.fine = _draft.set_view(_map.area())
	_map.refresh_roads()
	_level.text = tr("Every road") if _map.fine else tr("Big roads only: zoom in for every road")


## Lists the places matching text from under the field to above the footer, so Save and Ride stay in view.
func _find(text: String) -> void:
	for row in _rows.get_children():
		_rows.remove_child(row)
		row.queue_free()
	_results.visible = text.strip_edges() != ""
	if not _results.visible:
		return
	for town in _map.places(text):
		var city := _map.nearest_city(town)  # tells places of the same name apart
		var detail := ""
		if city:
			detail = "%s %d %s" % [city.name, roundi(city.metres / (Profile.M_PER_MI if Profile.imperial() else 1000.0)),
				"mi" if Profile.imperial() else "km"]
		var row := UI.list_row(_rows, town.name, detail, _pick.bind(town))
		row.custom_minimum_size.y = UI.MIN_TOUCH
	if _rows.get_child_count() == 0:
		UI.label(_rows, "No places found", "MutedLabel")
	else:
		var first: Control = _rows.get_child(0)
		var last: Control = _rows.get_child(-1)
		first.focus_neighbor_top = first.get_path_to(_search)
		last.focus_neighbor_bottom = ^"."
	var field := _search.get_global_rect()
	var column := _map.get_global_rect()
	var top := field.end.y + 4.0
	_results.size.x = minf(maxf(field.size.x, 380.0), column.size.x)
	_results.position = Vector2(minf(field.position.x, column.end.x - _results.size.x), top)
	var frame := _results.get_theme_stylebox("panel").get_minimum_size().y
	_results.size.y = minf(_rows.get_combined_minimum_size().y + frame, _footer.global_position.y - 8.0 - top)


func _on_search_enter(text: String) -> void:
	if not _results.visible:
		_find(text)
	elif _rows.get_child(0) is Button:
		_rows.get_child(0).pressed.emit()


func _pick(town: Dictionary) -> void:
	_results.hide()
	_search.text = town.name
	_map.show_place(town)
	_map.grab_focus()  # ready to zoom, or to add a point with Enter


func _input(event: InputEvent) -> void:
	if not _results.visible:
		return
	if event.is_action_pressed("ui_cancel"):
		_search.grab_focus()
		_results.hide()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_down") and _search.has_focus() and _rows.get_child(0) is Button:
		_rows.get_child(0).grab_focus()
		get_viewport().set_input_as_handled()


## Leaving the search closes its list, except for the map: there the tap itself closes it, see _on_tap().
func _on_focus_changed(to: Control) -> void:
	if to != _search and to != _map and not _results.is_ancestor_of(to):
		_results.hide()


func _on_tap(lat: float, lon: float) -> void:
	if _results.visible:
		_results.hide()
		return
	var reason := _draft.add(lat, lon, _map.fine)
	_say(tr(reason) if reason else "")
	if not reason:
		_dirty = true
		_refresh()


## Shows a hint or failure as a notification; "" takes back the editor's own one, never another screen's message.
func _say(text: String, kind := "warn") -> void:
	if text:
		Notify.say(text, kind)
	elif _hint and Notify.text == _hint:
		Notify.clear()
	_hint = text


func _undo() -> void:
	_draft.undo()
	_say("")
	_dirty = true
	_refresh()


func _clear() -> void:
	if _draft.points.is_empty():
		return
	UI.confirm(self, "Clear every point of this route?", "Clear", func():
		_draft.clear()
		_dirty = true
		_refresh())


func _refresh() -> void:
	var route := _draft.to_route(_name.text)
	_distance.set_value(Profile.format_distance(route.distance if route else 0.0))
	_climbing.set_value("%d" % roundi(route.ascent if route else 0.0))
	_profile.route = route
	_map.queue_redraw()


## Saves; returns whether it did, with the reason shown when not.
func _store() -> bool:
	var name := _name.text.strip_edges()
	if name == "":
		_say(tr("Give the route a name."))
		return false
	if _draft.legs.is_empty():
		_say(tr("A route needs at least two points."))
		return false
	var result := RouteLibrary.save_drawn(_id, name, _draft)
	if not result.ok:
		_say(result.message, "error")
		return false
	_id = result.id
	_dirty = false
	return true


func _save() -> void:
	if _store():
		_leave()


func _ride() -> void:
	if not _store():
		return
	RouteLibrary.selected = RouteLibrary.load_route(_id)
	RouteLibrary.selected_id = _id
	if RouteLibrary.selected == null:
		_say(tr("This route can't be read."), "error")
		return
	UI.go(get_tree(), "free_ride")


func _back() -> void:
	if not _dirty:
		_leave()
		return
	UI.confirm(self, "Discard your changes to this route?", "Discard", _leave)


func _leave() -> void:
	RoutesScreen.open_id = _id
	UI.go(get_tree(), "routes_screen")
