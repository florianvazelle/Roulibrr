class_name WorkoutsScreen
extends Control
## Workout library: a filterable list next to a detail panel with stats, chart, parameters and blocks.

const LENGTHS := [["Any length", 0, INF], ["Up to 30 min", 0, 30], ["Up to 45 min", 0, 45], ["30-60 min", 30, 60],
	["60-90 min", 60, 90], ["Over 90 min", 90, INF]]
const MAX_TSS := [["Any TSS", INF], ["TSS up to 50", 50], ["TSS up to 75", 75], ["TSS up to 100", 100], ["TSS up to 150", 150]]

var _search: LineEdit
var _tab := "Library"
var _tabs: Control  # their text carries each tab's count
var _goals := ["All goals"]
var _goal: OptionButton
var _length: OptionButton
var _race: OptionButton
var _effort: OptionButton
var _tss: OptionButton
var _sort: OptionButton
var _more: Button  # shows the rarer filters, and how many of them are set
var _more_box: Control
var _count: Label
var _list: VBoxContainer
var _details: VBoxContainer
var _entry := {}
var _params := {}
var _stats: Array = []
var _graph: WorkoutGraph
var _blocks: VBoxContainer
var _start: Button
var _page_scroll: ScrollContainer  # small windows: one scroll for the list and the details under it

## Set by the workout editor on its way back: the workout to open, in My workouts.
static var open_id := ""


func _ready() -> void:
	var compact := UI.is_compact(get_viewport().get_visible_rect().size)
	var box := UI.screen(self, "Workouts", true, 1200.0)  # a list beside a detail panel needs the room
	var band: HBoxContainer = box.get_child(0).get_child(0)
	var top := UI.row(band if compact else box)
	var subtitle := UI.label(top, tr("Targets at %d W FTP. Every number below follows your FTP.") % Profile.data.ftp_w, "MutedLabel")
	subtitle.size_flags_horizontal = SIZE_EXPAND_FILL
	subtitle.size_flags_vertical = SIZE_SHRINK_CENTER
	subtitle.visible = not compact
	UI.button(top, "New workout", _edit.bind({"name": tr("My workout"), "segments": []}))
	UI.button(top, "Import workout", func(): FilePicker.open_bytes(self, WorkoutImport.EXTENSIONS, _preview))
	var split := UI.split(box, compact)  # the filters scroll with the list, Save as mine with the details
	_details = split.details
	_page_scroll = split.page_scroll
	_build_filters(split.left, band, compact)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	split.left.add_child(_list)
	_start = UI.footer(box, UI.go.bind(get_tree(), "main_menu"), "Start workout", _ride).get_node("Main")
	var back_to := WorkoutLibrary.entries().filter(func(e): return e.id == open_id)
	open_id = ""
	if back_to.is_empty():
		_open_first()
	else:
		_pick_tab("My workouts")
		_open(back_to[0])


## Opens the first workout of the current tab, or leaves the detail panel empty.
func _open_first() -> void:
	var first := WorkoutLibrary.sort(WorkoutLibrary.in_tab(WorkoutLibrary.entries(), _tab), "default")
	if first.is_empty():
		_entry = {}
		_start.disabled = true
		for child in _details.get_children():
			child.queue_free()
		_refresh_list()
	else:
		_open(first[0])


## The tabs (in the band, or a dropdown in small windows), the search, goal and length, then More filters,
## which holds race, effort, TSS and sort so the list stays near the top.
func _build_filters(parent: Control, band: HBoxContainer, compact: bool) -> void:
	_tabs = UI.library_tabs(band, parent, compact, WorkoutLibrary.TABS, _tab, _pick_tab)
	_search = LineEdit.new()
	_search.placeholder_text = "Search by name or goal"
	_search.right_icon = load("res://assets/ui/icons/search.svg")
	_search.custom_minimum_size.y = UI.MIN_TOUCH
	_search.text_changed.connect(func(_t): _refresh_list())
	parent.add_child(_search)
	for t in WorkoutLibrary.templates():
		if t.goal not in _goals:
			_goals.append(t.goal)
	var main := HFlowContainer.new()  # wraps on narrow windows instead of widening the page
	main.add_theme_constant_override("h_separation", 8)
	main.add_theme_constant_override("v_separation", 8)
	parent.add_child(main)
	_goal = _options(main, _goals)
	_length = _options(main, LENGTHS.map(func(d): return d[0]))
	_more = UI.button(main, "More filters", func():
		_more_box.visible = not _more_box.visible
		_refresh_list())
	_more_box = HFlowContainer.new()
	_more_box.add_theme_constant_override("h_separation", 8)
	_more_box.add_theme_constant_override("v_separation", 8)
	_more_box.visible = false
	parent.add_child(_more_box)
	_race = _options(_more_box, ["Any race"] + WorkoutLibrary.RACES)
	_effort = _options(_more_box, ["Any effort"] + WorkoutLibrary.EFFORTS)
	_tss = _options(_more_box, MAX_TSS.map(func(d): return d[0]))
	_sort = _options(_more_box, WorkoutLibrary.SORTS.map(func(s): return tr("Sort: %s") % tr(s)))
	var status := UI.row(parent, 8)
	_count = UI.label(status, "", "MutedLabel")
	_count.size_flags_horizontal = SIZE_EXPAND_FILL
	_count.size_flags_vertical = SIZE_SHRINK_CENTER
	UI.button(status, "Reset filters", _reset)


func _options(parent: Control, items: Array) -> OptionButton:
	var node := OptionButton.new()
	for item in items:
		node.add_item(item)
	node.focus_mode = FOCUS_NONE
	node.item_selected.connect(func(_i): _refresh_list())
	parent.add_child(node)
	UI._menu_focus(node)  # the filters are reachable with the keyboard too
	return node


func _pick_tab(tab: String) -> void:
	_tab = tab
	UI.show_tab(_tabs, WorkoutLibrary.TABS, tab)
	_refresh_list()


func _reset() -> void:
	_search.text = ""
	for filter in [_goal, _length, _race, _effort, _tss, _sort]:
		filter.selected = 0
	_refresh_list()


func _refresh_list() -> void:
	var kept := UI.kept_row(_list)
	for child in _list.get_children():
		child.queue_free()
	var f := {"search": _search.text, "min_minutes": LENGTHS[_length.selected][1], "max_minutes": LENGTHS[_length.selected][2],
		"max_tss": MAX_TSS[_tss.selected][1]}
	if _goal.selected > 0:
		f.goal = _goals[_goal.selected]
	if _race.selected > 0:
		f.race = WorkoutLibrary.RACES[_race.selected - 1]
	if _effort.selected > 0:
		f.effort = WorkoutLibrary.EFFORTS[_effort.selected - 1]
	var all := WorkoutLibrary.entries()
	UI.tab_counts(_tabs, WorkoutLibrary.TABS, WorkoutLibrary.TABS.map(func(t): return WorkoutLibrary.in_tab(all, t).size()))  # without the filters
	var hidden := [_race, _effort, _tss, _sort].filter(func(o): return o.selected > 0).size()
	UI.caps(_more, (tr("More filters") if _more_box.visible or hidden == 0 else tr("More filters (%d)") % hidden))
	var in_tab := WorkoutLibrary.in_tab(all, _tab)
	var list := WorkoutLibrary.sort(WorkoutLibrary.filter(in_tab, f), WorkoutLibrary.SORTS[_sort.selected])
	_count.text = (tr("%d workout") if list.size() == 1 else tr("%d workouts")) % list.size()
	if in_tab.is_empty():
		var empty := UI.label(_list, "Build one with New workout, import a .zwo, .erg, .mrc or .fit file, or save your own version of a workout.", "MutedLabel")
		if _tab == "Favourites":
			empty.text = "Star a workout to keep it here."
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	elif list.is_empty():
		UI.label(_list, "No workout matches these filters.", "MutedLabel")
	for e in list:
		_row(e)
	UI.refocus_row(_list, kept)


## Name, goal · length · TSS, a mini chart, and the favourite star.
func _row(e: Dictionary) -> void:
	var line := UI.library_row(_list, e.id, e.name, "%s · %s · %d TSS" % [tr(e.goal), _minutes(e.duration), e.tss],
		e.id == _entry.get("id"), e.favorite, func():
			_open(e)
			if _page_scroll:  # small windows: the details sit under the list, so go down to them
				(func(): _page_scroll.scroll_vertical = int(_details.get_parent().position.y)).call_deferred(),
		func(on):
			WorkoutLibrary.set_favorite(e.id, on)
			_refresh_list())
	if not UI.is_compact(get_viewport().get_visible_rect().size):
		var mini := WorkoutGraph.new()
		mini.labels = false
		mini.custom_minimum_size = Vector2(96, 30)
		mini.size_flags_vertical = SIZE_SHRINK_CENTER
		mini.segments = WorkoutLibrary.segments(e)
		mini.mouse_filter = MOUSE_FILTER_IGNORE
		line.add_child(mini)
		line.move_child(mini, -2)


func _open(entry: Dictionary) -> void:
	_entry = entry
	_params = entry.params.duplicate()
	for child in _details.get_children():
		child.queue_free()
	var compact := UI.is_compact(get_viewport().get_visible_rect().size)
	UI.label(_details, "%s · %s" % [tr(entry.goal), tr(entry.effort)], "MutedLabel").visible = not compact
	UI.label(_details, entry.name, "SectionLabel").autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stats = _stat_grid(_details, compact)
	_graph = _chart(_details, compact)
	var body := _details
	var template := WorkoutLibrary.template(entry.template)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	if entry.source != "import":  # imported blocks are not editable
		UI.label(body, "Adjust", "MutedLabel")
		body.add_child(grid)
	for name in template.get("params", {}):
		var spec: Dictionary = template.params[name]
		UI.label(grid, spec.label)
		var spin := SpinBox.new()
		spin.min_value = spec.min
		spin.max_value = spec.max
		spin.step = spec.get("step", 1)
		spin.value = _params[name]
		spin.custom_minimum_size = Vector2(110, UI.MIN_TOUCH)
		spin.value_changed.connect(func(v): _params[name] = v; _update())
		grid.add_child(spin)
	UI.label(body, "Blocks", "MutedLabel")
	_blocks = VBoxContainer.new()
	body.add_child(_blocks)
	var own := UI.row(body, 8)
	if entry.source == "import":  # the rider's own: edited in place
		UI.button(own, "Edit", func(): _edit({"id": entry.id, "name": entry.name, "segments": entry.segments,
			"layout": entry.get("layout", [])}))
		UI.button(own, "Delete", func(): UI.confirm(self, tr("Delete %s?") % entry.name, "Delete", func():
			WorkoutLibrary.delete_import(entry.id)
			_open_first()))
	else:  # library and variants: the blocks at the parameters shown, saved as a new workout
		UI.button(own, "Edit a copy", func(): _edit({"name": tr("%s (copy)") % tr(entry.name),
			"segments": WorkoutLibrary.segments(entry, _params)}))
	var variant := BoxContainer.new()  # an HBoxContainer can't turn vertical
	variant.add_theme_constant_override("separation", 8)
	body.add_child(variant)
	variant.vertical = compact  # the name field above the button when the panel is narrow
	variant.visible = entry.source != "import"
	var variant_name := LineEdit.new()
	variant_name.placeholder_text = "Name for your version"
	variant_name.size_flags_horizontal = SIZE_EXPAND_FILL
	variant.add_child(variant_name)
	UI.button(variant, "Save as mine", func():
		var name := variant_name.text.strip_edges()
		WorkoutLibrary.save_variant(entry.template, name if name else tr("%s (mine)") % tr(entry.name), _params)
		_refresh_list())
	_start.disabled = false
	_update()
	_refresh_list()


func _stat_grid(parent: Control, compact: bool) -> Array:
	var stats := GridContainer.new()
	stats.columns = 2 if compact else 4
	stats.add_theme_constant_override("h_separation", 18)
	parent.add_child(stats)
	var size := "SectionLabel" if compact else "MetricLabel"
	var captions := ["Time", "Load", "Intensity", "Peak"] if compact else ["Total time", "Training load", "Intensity", "Peak target"]
	return [UI.metric(stats, captions[0], "", size), UI.metric(stats, captions[1], "TSS", size),
		UI.metric(stats, captions[2], "IF", size), UI.metric(stats, captions[3], "W", size)]


func _chart(parent: Control, compact: bool) -> WorkoutGraph:
	var graph := WorkoutGraph.new()
	graph.ftp = Profile.data.ftp_w
	graph.custom_minimum_size.y = 48 if compact else 110
	parent.add_child(graph)
	return graph


## Shows the 4 stats and the chart of segments.
static func _fill(stats: Array, graph: WorkoutGraph, segments: Array) -> void:
	var m := WorkoutLibrary.metrics(segments)
	var peak := 0.0
	for s in segments.filter(func(s): return not s.get("free", false)):  # a free ride block has no target
		peak = maxf(peak, maxf(s.from, s.to))
	stats[0].set_value(RiderProfile.format_duration(m.duration))
	stats[1].set_value(str(roundi(m.tss)))
	stats[2].set_value("%.2f" % m.if)
	stats[3].set_value(str(roundi(peak / 100.0 * graph.ftp)) if peak > 0.0 else "–")
	graph.segments = segments


func _update() -> void:
	var segments := WorkoutLibrary.segments(_entry, _params)
	var ftp: int = Profile.data.ftp_w
	_fill(_stats, _graph, segments)
	for child in _blocks.get_children():
		child.queue_free()
	for entry in HudFormat.block_lines(segments, ftp):
		var line := UI.row(_blocks, 8)
		var dots := UI.row(line, 2)
		dots.size_flags_vertical = SIZE_SHRINK_CENTER
		for colour in entry.segments.map(WorkoutGraph.block_colour):
			var dot := ColorRect.new()
			dot.color = colour
			dot.custom_minimum_size = Vector2(10, 10)
			dots.add_child(dot)
		var words := UI.label(line, entry.text)
		words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.size_flags_horizontal = SIZE_EXPAND_FILL  # a wrapping label needs the row's width, or it wraps per letter


static func _minutes(seconds: int) -> String:
	return "%d min" % roundi(seconds / 60.0)


## Preview card over the screen (a card, not a system dialog): nothing is stored until Save.
func _preview(file_name: String, bytes: PackedByteArray) -> void:
	var r := WorkoutImport.parse(file_name, bytes, Profile.data.ftp_w)
	if not r.ok:
		Notify.result(r)
		return
	var compact := UI.is_compact(get_viewport().get_visible_rect().size)
	var m := UI.modal(self, "Import workout")
	var card := m.body
	var name_edit := LineEdit.new()
	name_edit.text = r.name
	name_edit.custom_minimum_size.y = UI.MIN_TOUCH
	card.add_child(name_edit)
	_fill(_stat_grid(card, compact), _chart(card, compact), r.segments)
	UI.label(card, (tr("%d block") if r.segments.size() == 1 else tr("%d blocks")) % r.segments.size(), "MutedLabel")
	for note in r.notes:
		UI.status(card, note, "warn").autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UI.label(card, "Nothing is saved until you press Save.", "MutedLabel")
	card.move_child(m.buttons, -1)  # buttons last, under the preview
	m.add_button("Cancel", "normal", Callable())
	m.add_button("Save workout", "primary", func():
		var id := WorkoutLibrary.save_import(name_edit.text.strip_edges() if name_edit.text.strip_edges() else r.name, r.segments)
		_pick_tab("My workouts")
		_open(WorkoutLibrary.entries().filter(func(e): return e.id == id)[0]))


func _edit(pending: Dictionary) -> void:
	WorkoutEditor.pending = pending
	UI.go(get_tree(), "workout_editor")


func _ride() -> void:
	WorkoutLibrary.selected = {"name": _entry.name, "template": _entry.template, "segments": WorkoutLibrary.segments(_entry, _params)}
	UI.go(get_tree(), "free_ride")
