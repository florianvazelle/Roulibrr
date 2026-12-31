extends SceneTree
## Headless checks of menu behaviour that needs frames and input: godot --headless -s tests/ui_check.gd
## Separate from run_tests.gd for the same reason as hud_fit_check.gd: tests in _init get no tree or input.

var failures := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ui_check: " + what)


func _initialize() -> void:
	await process_frame
	RiderDefaults.use(root)
	await _esc_closes_the_modal_first()
	await _modal_keeps_the_keys()
	await _arrows_and_enter()
	await _click_keeps_no_focus_look()
	await _one_lit_button()
	await _recovery_modal()
	await _report_progress()
	await _ride_modes()
	await _free_ride_erg()
	await _workout_editor_keys()
	await _route_editor_keys()
	await _workout_star_keeps_focus()
	await _routes_library()
	await _screens_fit()
	await _controller_buttons()
	await _open_buttons_ride()
	await _controller_tile()
	await _bluetooth_log()
	await _calibrate_button()
	await _power_meter_alone()  # late: its notifications would take an Esc from the checks above
	await _title_motion()
	await _home_card()  # late for the same reason
	await _controller_holds()  # late: it changes scene too
	await _open_buttons_menus()  # late: it changes scene too
	await _rider_button()  # late: it changes scene
	await _data_help()  # last: it deletes all data
	print("%d failure(s)" % failures)
	quit(1 if failures else 0)


func _press_esc() -> void:
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	Input.parse_input_event(esc)
	await process_frame
	await process_frame


## A screen with a footer and an open modal: Esc closes only the modal, a second Esc goes back.
func _esc_closes_the_modal_first() -> void:
	var screen := Control.new()
	screen.size = Vector2(1280, 720)
	root.add_child(screen)
	var counts := {"back": 0, "cancel": 0}
	var page := UI.screen(screen, "Check")
	UI.footer(page, func(): counts.back += 1)
	var m := UI.modal(screen, "Delete", "Delete this ride?")
	m.add_button("Cancel", "normal", Callable())
	m.on_cancel = func():
		counts.cancel += 1
		m.close()
	await process_frame
	await _press_esc()
	check(counts.cancel == 1 and counts.back == 0, "Esc runs the modal's cancel once, not Back: %s" % counts)
	await create_timer(0.4).timeout
	check(not is_instance_valid(m), "the modal is gone after closing")
	await _press_esc()
	check(counts.back == 1, "with the modal gone, Esc goes back: %s" % counts)
	screen.free()


## Arrows never leave a modal for the screen behind it, whose focused button would lift over the modal.
func _modal_keeps_the_keys() -> void:
	var screen := Control.new()
	screen.size = Vector2(1280, 720)
	root.add_child(screen)
	var page := UI.screen(screen, "Check")
	var behind := UI.button(page, "Behind", func(): pass)
	behind.grab_focus()
	await process_frame
	var m := UI.modal(screen, "Delete", "Delete this ride?")
	m.add_button("Cancel", "normal", Callable())
	m.add_button("Delete", "danger", Callable())
	await process_frame
	for action in ["ui_up", "ui_left", "ui_down", "ui_right", "ui_up", "ui_down"]:
		await _key(action)
		var owner := screen.get_viewport().gui_get_focus_owner()
		check(owner != null and m.is_ancestor_of(owner), "%s keeps the focus in the modal, got %s" % [action, owner])
	check(behind.z_index == 0, "the button behind is not lifted over the modal")
	m.close()
	await create_timer(0.4).timeout
	check(behind.has_focus(), "closing the modal gives the focus back")
	screen.free()


func _key(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	var up := event.duplicate()
	up.pressed = false
	Input.parse_input_event(up)
	await process_frame


## Keys alone build a workout in the editor: arrows reach "Add steady", Tab reaches every control, Enter saves.
func _workout_editor_keys() -> void:
	WorkoutLibrary.store_path = DIR + "/workouts.json"  # never the rider's own workouts
	DirAccess.make_dir_recursive_absolute(DIR)
	JsonFile.write(WorkoutLibrary.store_path, {})
	load("res://scenes/workout_editor.gd").pending = {"name": "Keys", "segments": []}  # untyped: it names autoloads
	var editor = load("res://scenes/workout_editor.tscn").instantiate()
	editor.size = Vector2(1280, 720)
	root.add_child(editor)
	for i in 3:
		await process_frame
	editor._slots["add/steady"].grab_focus()
	await process_frame
	for n in 3:  # add a block, then arrow back down to the add button
		await _key("ui_accept")
		for step in 40:
			if editor._slots["add/steady"].has_focus():
				break
			await _key("ui_down")
	check(editor._items.size() == 3, "3 blocks added with arrows and Enter: %d" % editor._items.size())
	editor._slots["0/-1/min"].value = 7
	check(editor._items[0].duration == 420, "the minutes field changes the block: %d s" % editor._items[0].duration)
	var seen := {}
	for step in 120:  # one Tab cycle visits every control
		var focus: Control = editor.get_viewport().gui_get_focus_owner()
		if focus:
			seen[focus] = true
		await _key("ui_focus_next")
	var missed: Array = editor._slots.keys().filter(func(k):
		var c: Control = editor._slots[k]
		return not seen.has(c) and not (c is SpinBox and seen.has(c.get_line_edit())))
	check(missed.is_empty(), "Tab reaches every editor control, missed %s" % [missed])
	for step in 120:
		if editor._slots.has("0/-1/group") and editor._slots["0/-1/group"].has_focus():
			break
		await _key("ui_focus_next")
	await _key("ui_accept")
	check(editor._items.size() == 2 and editor._items[0].get("times", 0) == 2, "the first two blocks repeat together")
	var save: Button = editor.find_children("Main", "Button", true, false)[0]
	for step in 120:
		if save.has_focus():
			break
		await _key("ui_focus_next")
	await _key("ui_accept")
	await create_timer(0.6).timeout
	var built: Array = WorkoutLibrary.entries().filter(func(e): return e.get("built", false))
	check(built.size() == 1 and built[0].layout == [{"start": 0, "count": 2, "times": 2}] and built[0].segments.size() == 5,
		"saved with its group: %s" % [built])
	await create_timer(1.0).timeout  # UI.go back to the workouts screen
	if is_instance_valid(editor):
		editor.free()


## On a menu screen the first button has focus, Down moves it and Enter presses it. Outside one (the ride HUD)
## buttons never take focus.
func _arrows_and_enter() -> void:
	var screen := Control.new()
	screen.size = Vector2(1280, 720)
	root.add_child(screen)
	var page := UI.screen(screen, "Check")
	var rows := UI.scroll(page)
	var pressed := []
	for name in ["Workouts", "Routes", "History"]:
		UI.button(rows, name, func(): pressed.append(name))
	await process_frame
	await process_frame
	var first: Button = rows.get_child(0)
	check(first.has_focus(), "the first button is focused when the screen opens")
	await _key("ui_down")
	check(rows.get_child(1).has_focus(), "Down moves focus to the next button")
	await _key("ui_accept")
	check(pressed == ["Routes"], "Enter presses the focused button: %s" % [pressed])
	screen.free()
	var hud := Control.new()
	root.add_child(hud)
	check(UI.button(hud, "Pause", func(): pass).focus_mode == Control.FOCUS_NONE, "buttons outside menu screens take no focus")
	hud.free()


## A click leaves Godot's focus on the button but hidden: the button must not stay lifted once the pointer
## leaves, and Enter must show the focus rather than press the clicked button again. Down still moves on.
## In a SubViewport, because the headless window is too small to click in.
func _click_keeps_no_focus_look() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(1280, 720)
	root.add_child(view)
	var screen := Control.new()
	screen.size = Vector2(1280, 720)
	view.add_child(screen)
	var rows := UI.scroll(UI.screen(screen, "Check"))
	var pressed := []
	for name in ["Workouts", "Routes", "History"]:
		UI.menu_button(rows, name, func(): pressed.append(name))
	for i in 20:
		await process_frame
	var last: Button = rows.get_child(2)
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = last.get_global_rect().get_center()
		view.push_input(click)
		await process_frame
	var away := InputEventMouseMotion.new()
	away.position = Vector2(4, 4)
	view.push_input(away)
	await create_timer(0.4).timeout
	check(pressed == ["History"] and last.has_focus() and not last.has_focus(true), "a click focuses the button, hidden: %s" % [pressed])
	check(last.scale == Vector2.ONE and last.self_modulate == Color.WHITE, "a clicked button doesn't stay lit once the pointer leaves")
	for action in ["ui_accept", "ui_up"]:
		var key := InputEventAction.new()
		key.action = action
		key.pressed = true
		view.push_input(key)
		await process_frame
		check(pressed == ["History"], "%s after a click doesn't press the button again: %s" % [action, pressed])
	check(rows.get_child(1).has_focus(true), "Enter showed the focus, then Up moved it")
	view.gui_release_focus()
	await process_frame  # the lift runs deferred on focus loss
	view.free()


## Mouse and keys take turns: only one button is ever lit, none when the mouse is over nothing, and the next key
## shows the last focused button again instead of moving on.
func _one_lit_button() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(1280, 720)
	root.add_child(view)
	var screen := Control.new()
	screen.size = Vector2(1280, 720)
	view.add_child(screen)
	UI.pointing = false
	var rows := UI.scroll(UI.screen(screen, "Check"))
	for name in ["Workouts", "Routes", "History"]:
		UI.menu_button(rows, name, func(): pass)
	await create_timer(0.6).timeout
	var last: Control = rows.get_child(2)
	var over := InputEventMouseMotion.new()
	over.position = last.get_global_rect().get_center()
	var away := InputEventMouseMotion.new()
	away.position = Vector2(4, 4)
	var down := InputEventAction.new()
	down.action = "ui_down"
	down.pressed = true
	for step in [[null, [0], "opening"], [over, [2], "hovering"], [away, [], "the mouse over nothing"],
			[down, [0], "a key after the mouse"], [over, [2], "hovering again"], [down, [0], "a key with the mouse on a button"],
			[down, [1], "the next key"]]:
		if step[0]:
			view.push_input(step[0])
		await create_timer(0.4).timeout
		var lit := range(3).filter(func(i): return rows.get_child(i).scale != Vector2.ONE)
		var glowing := range(3).filter(func(i): return rows.get_child(i).self_modulate != Color.WHITE)
		check(lit == step[1] and glowing == step[1], "%s lights %s, got %s and %s" % [step[2], step[1], lit, glowing])
	view.free()


## The route editor on the test pack: the wheel zooms around the pointer, Enter takes the map, Enter adds points,
## arrows pan between them, Esc gives the arrows back.
func _route_editor_keys() -> void:
	if not ClassDB.class_exists("RoadRouter"):
		check(false, "the RoadRouter extension is loaded")
		return
	var packs := DIR + "/packs"
	DirAccess.make_dir_recursive_absolute(packs)
	for f in DirAccess.get_files_at(packs):
		DirAccess.remove_absolute(packs.path_join(f))
	RidePacks.dir = packs  # never the rider's own packs or routes
	RidePacks._changed()
	RouteLibrary.import_dir = DIR + "/routes"
	check(RidePacks.import(ProjectSettings.globalize_path("res://tests/fixtures/tiny.ridepack"), "tiny.ridepack").ok, "test pack in")
	var editor = load("res://scenes/route_editor.tscn").instantiate()  # untyped: it names autoloads
	editor.size = Vector2(1280, 720)
	root.add_child(editor)
	for i in 5:
		await process_frame
	var map: RouteDrawMap = editor._map
	check(map.draft != null and map.draft.pack.name == "Test pack", "the map opens on the road pack")
	var before := map.scale_px
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	wheel.position = map.size / 2.0 + Vector2(100, 0)
	var under := map.to_lat_lon(wheel.position)
	map._gui_input(wheel)  # headless windows are tiny: a pushed event would land outside them
	var still := map.to_lat_lon(wheel.position)
	# Vector2 is 32-bit: near 6.6° a degree keeps about 7 digits, so 1e-5° (about 1 m, far under a pixel) is still
	check(map.scale_px > before and under.distance_to(still) < 1e-5, "the wheel zooms around the pointer: %.1f -> %.1f, off by %.8f°"
		% [before, map.scale_px, under.distance_to(still)])
	map.fit([45.45, 6.25, 45.55, 6.75])
	await create_timer(RouteDrawMap.SETTLE + 0.2).timeout  # the view settles: zoomed in, the tile loads
	await process_frame
	check(map.fine and editor._draft.router.loaded_tiles() == PackedStringArray(["N45E006"]), "zoomed in, every road")
	map.grab_focus()
	await _key("ui_accept")  # takes the map
	map.centre = Vector2(45.5, 6.3)
	await _key("ui_accept")
	check(editor._draft.points.size() == 1, "Enter adds a point at the crosshair")
	for i in 3:
		await _key("ui_right")
	check(map.centre.y > 6.5, "Right looks east: %s" % map.centre)
	await _key("ui_accept")
	check(editor._draft.legs.size() == 1 and editor._distance.value.text != "0.00 km", "a second point and its leg: %s, %s, centre %s" % [editor._distance.value.text, root.get_node("Notify").text, map.centre])
	await _key("ui_cancel")
	check(not map._crosshair and map.has_focus(), "Esc gives the arrows back, the map keeps the focus")
	await _key("ui_down")
	check(not map.has_focus(), "then Down leaves the map")
	await _route_editor_search(editor, map)
	editor.free()
	RidePacks.dir = "user://test/no-packs"
	RidePacks._changed()


## Type, pick, the map goes there and the route keeps its points.
func _route_editor_search(editor, map: RouteDrawMap) -> void:
	var points: int = editor._draft.points.size()
	var type := func(text: String) -> void:
		editor._search.grab_focus()
		editor._search.edit()
		editor._search.clear()
		for letter in text:
			var key := InputEventKey.new()
			key.keycode = OS.find_keycode_from_string(letter)
			key.unicode = letter.unicode_at(0)
			key.pressed = true
			Input.parse_input_event(key)
			await process_frame
	map.fit([45.05, 6.05, 45.55, 6.55])  # not centred on Testville
	var scale := map.scale_px
	await type.call("tst+-")
	check(editor._results.visible and editor._search.text == "tst+-" and map.scale_px == scale, "typing + and - never zooms the map")
	await type.call("testvile")
	check(editor._rows.get_child_count() == 1 and editor._rows.get_child(0) is Button, "a typo still finds the village")
	await _key("ui_cancel")
	check(not editor._results.visible and editor._search.has_focus(), "Esc closes the list and stays in the editor")
	await type.call("zzzz")
	check(editor._rows.get_child(0) is Label and editor._rows.get_child(0).text == "No places found", "nothing found is said")
	editor._on_tap(45.5, 6.4)
	check(not editor._results.visible and editor._draft.points.size() == points, "a tap on the map closes the list, no point")
	await type.call("test")
	await _key("ui_down")
	check(editor._rows.get_child(0).has_focus(), "Down moves into the list")
	await _key("ui_up")
	check(editor._search.has_focus() and editor._results.visible, "Up goes back to the field")
	await _key("ui_down")
	await _key("ui_accept")
	check(not editor._results.visible and map.has_focus(), "Enter picks the place and gives the map the focus")
	var held := InputEventKey.new()
	held.keycode = KEY_ENTER
	held.pressed = true
	held.echo = true
	map._gui_input(held)
	check(not map._crosshair, "Enter still held doesn't take the map")
	await create_timer(RouteDrawMap.SETTLE + 0.2).timeout
	check(map.centre.distance_to(Vector2(45.5, 6.5)) < 1e-4 and map.fine and map._picked.name == "Testville", "on Testville, every road: %s" % map.centre)
	var a := map.area()
	check(absf(Route.haversine(45.5, a[1], 45.5, a[3]) - 10000.0) < 200.0, "about 10 km wide")
	map.fit([45.05, 6.05, 45.55, 6.55])  # not centred on Testville
	await type.call("test")
	editor._search.release_focus()
	editor._search.edit(true)  # as after a click: typing, with the focus hidden
	check(editor._search.is_editing() and not editor._search.has_focus(true), "the field's focus is hidden")
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.pressed = true
	Input.parse_input_event(enter)
	await process_frame
	await process_frame
	check(map.centre.distance_to(Vector2(45.5, 6.5)) < 1e-4, "Enter in the field picks the first place: %s" % map.centre)
	check(editor._draft.points.size() == points, "searching never adds a point")


const DIR := "user://tests/ui_check"


## The keyboard is on a workout's star: pressing it rebuilds the list, and the star of the same workout has the focus.
func _workout_star_keeps_focus() -> void:
	WorkoutLibrary.store_path = DIR + "/workouts.json"  # never the rider's own workouts
	JsonFile.write(WorkoutLibrary.store_path, {})
	var screen: Control = await _open_screen("workouts_screen")
	await _star_keeps_focus(screen, "workout")
	screen.free()


func _star_keeps_focus(screen: Control, what: String) -> void:
	var row: Button = _library_rows(screen)[2]
	var id: String = row.get_meta("library_id")
	row.grab_focus()
	await _key("ui_right")
	check(root.gui_get_focus_owner() is StarButton, "%s: Right reaches the star" % what)
	await _key("ui_accept")
	var focused := root.gui_get_focus_owner()
	check(focused is StarButton and focused.button_pressed and focused.get_parent().get_parent().get_meta("library_id") == id,
		"%s: the focus stays on the star just pressed" % what)
	check(_library_rows(screen)[0].get_meta("library_id") == id, "%s: the favourite is now first" % what)


func _open_screen(scene: String) -> Control:
	var screen: Control = load("res://scenes/%s.tscn" % scene).instantiate()
	screen.size = Vector2(1280, 720)
	root.add_child(screen)
	for i in 3:
		await process_frame
	return screen


func _library_rows(screen: Node) -> Array:
	return screen._list.get_children().filter(func(n): return n.has_meta("library_id") and not n.is_queued_for_deletion())


## Tabs and counts, stars, the preview, a route that can't be read, and where imports and the editor land.
func _routes_library() -> void:
	var folder := DIR + "/routes_library"
	DirAccess.make_dir_recursive_absolute(folder)
	for f in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(f))
	RouteLibrary.import_dir = folder  # never the rider's own routes; RiderDefaults moved the favourites already
	var packs := DIR + "/routes_packs"
	DirAccess.make_dir_recursive_absolute(packs)
	for f in DirAccess.get_files_at(packs):
		DirAccess.remove_absolute(packs.path_join(f))
	RidePacks.dir = packs
	RidePacks._changed()
	var texts := func(node: Node) -> Array:
		return node.find_children("*", "Label", true, false).filter(func(l): return not l.is_queued_for_deletion()).map(func(l): return l.text)
	var tabs := func(screen: Control) -> Array:  # a dropdown: the headless window is a small one
		return range(screen._tabs.item_count).map(func(i): return screen._tabs.get_item_text(i))
	var button := func(node: Node, text: String) -> Button:
		var found := node.find_children("*", "Button", true, false).filter(func(b): return b.text == text and not b.is_queued_for_deletion())
		return found[0] if found else null

	var screen: Control = await _open_screen("routes_screen")
	check(tabs.call(screen) == ["Favourites 0", "My routes 0", "Library 14"], "counts: %s" % [tabs.call(screen)])
	check(screen._tab == "Library" and screen._entry.id == _library_rows(screen)[0].get_meta("library_id"), "opens on Library, first route")
	await _star_keeps_focus(screen, "route")
	check(tabs.call(screen)[0] == "Favourites 1", "the star raises the count")
	var starred: String = _library_rows(screen)[0].get_meta("library_id")
	screen._pick_tab("Favourites")
	check(_library_rows(screen).map(func(r): return r.get_meta("library_id")) == [starred], "listed in Favourites")
	_library_rows(screen)[0].pressed.emit()
	await process_frame
	_star_of(_library_rows(screen)[0]).button_pressed = false
	await process_frame
	check(_library_rows(screen).is_empty() and "Star a route to keep it here." in texts.call(screen._list), "unstarred: it leaves the tab")
	check(screen._entry.id == starred and screen._route != null, "its preview stays")

	screen._pick_tab("Library")
	for i in 2:  # the second press is on the row already selected
		_library_rows(screen).filter(func(r): return r.get_meta("library_id") == "alpe-dhuez")[0].pressed.emit()
		await process_frame
	var shown: Array = texts.call(screen._details)
	check("Alpe d'Huez" in shown and "15.21 km" in shown, "the preview names the route: %s" % [shown])
	var profile: Array = screen._details.get_children().filter(func(n): return n is ElevationProfile and not n.is_queued_for_deletion())
	check(profile.size() == 1 and profile[0].badges().any(func(b): return b.category == "HC"), "its profile has the HC climb")
	check(screen._map_box.get_child(-1) is RouteMap and screen._map_box.get_child(-1).route == screen._route, "and its shape, with no pack there")
	check(RouteLibrary.selected == null and not root.has_node("Cover") and screen.is_inside_tree(), "pressing it twice starts no ride")
	check(button.call(screen._details, "DELETE") == null, "a bundled route can't be deleted")

	var listed := func() -> Array: return _library_rows(screen).map(func(r): return r.get_meta("library_id"))
	screen._search.text = "bedoin"
	screen._search.text_changed.emit("bedoin")
	check(listed.call() == ["mont-ventoux"] and screen._count.text == "1 route", "search: %s" % [listed.call()])
	check(tabs.call(screen)[2] == "Library 14" and screen._entry.id == "alpe-dhuez", "the counts and the preview stay")
	button.call(screen, "RESET FILTERS").pressed.emit()
	screen._climbing.select(3)
	screen._climbing.item_selected.emit(3)
	screen._distance.select(3)
	screen._distance.item_selected.emit(3)
	check(listed.call().size() == 2 and "sella-ronda" in listed.call(), "over 40 km and 1000 m: %s" % [listed.call()])
	screen._climbing.select(1)
	screen._climbing.item_selected.emit(1)
	check("No route matches these filters." in texts.call(screen._list), "nothing matches: said")

	check(not texts.call(screen).any(func(l): return "OpenStreetMap" in l), "no map credits on this screen")
	var credits: Control = await _open_screen("credits")
	check(texts.call(credits).any(func(l): return "Bundled routes © OpenStreetMap" in l), "they are on the credits screen")
	credits.free()
	screen._pick_tab("My routes")
	check("Routes you import or draw are kept here." in texts.call(screen._list), "an empty My routes says how to fill it")
	screen._pick_tab("Library")
	screen._on_file("bad.gpx", "<gpx/>")
	check(screen._tab == "Library" and screen._distance.selected == 3, "a refused file changes nothing")
	var gpx := '<gpx><trk><name>Flat one</name><trkseg><trkpt lat="45.5" lon="6.2"/><trkpt lat="45.5" lon="6.3"/></trkseg></trk></gpx>'
	screen._on_file("flat.gpx", gpx)
	await process_frame
	var mine: String = screen._entry.id
	shown = texts.call(screen._details)
	check(screen._tab == "My routes" and "Flat one" in shown, "an import opens in My routes: %s" % [shown])
	check("No elevation data: ridden flat" in shown, "ridden flat is said")
	check(listed.call() == [mine] and screen._distance.selected == 0, "the filters let go of the new route")
	RouteLibrary.set_favorite(mine, true)
	screen._pick_tab("Library")
	screen._on_pack("tiny.ridepack", ProjectSettings.globalize_path("res://tests/fixtures/tiny.ridepack"))
	await process_frame
	check(screen._tab == "My routes" and "Test pack" in texts.call(screen._list), "a pack import opens My routes, which lists it")
	check(screen._entry.id == mine and screen._route.elevation_source == "pack", "the open route takes its elevation from the pack")
	if ClassDB.class_exists("RoadRouter"):
		await create_timer(UI.SLOW + 0.3).timeout
		var map = screen._map_box.get_children().filter(func(n): return not n.is_queued_for_deletion())[0]
		check(map is RouteDrawMap and map.draft.legs.size() == 1 and map.focus_mode == Control.FOCUS_NONE, "the route is shown on the pack's map")
		check(map._lines.any(func(chunks): return not chunks.is_empty()), "with its big roads")
		var a: Array = map.area()
		check(a[1] < 6.2 and a[3] > 6.3 and a[0] < 45.5 and a[2] > 45.5, "the whole route in view: %s" % [a])
	screen.free()

	load("res://scenes/routes_screen.gd").open_id = mine  # as the route editor does
	screen = await _open_screen("routes_screen")
	check(screen._tab == "My routes" and screen._entry.id == mine, "back from the editor: My routes, on the route")
	check(tabs.call(screen) == ["Favourites 1", "My routes 1", "Library 14"], "counts after the import: %s" % [tabs.call(screen)])
	DirAccess.remove_absolute(folder.path_join(mine + ".gpx"))
	_library_rows(screen)[0].pressed.emit()
	await process_frame
	check(screen._start.disabled and "This route can't be read." in texts.call(screen._details), "a missing file: said, and no Ride")
	button.call(screen._details, "DELETE").pressed.emit()
	await process_frame
	await _press(_modal_in(screen), "Delete")
	check(tabs.call(screen) == ["Favourites 0", "My routes 0", "Library 14"], "still deletable, favourite included: %s" % [tabs.call(screen)])
	check(screen._entry.is_empty() and screen._start.disabled, "nothing left to preview in My routes")
	screen.free()
	RouteLibrary.import_dir = DIR + "/routes"
	RidePacks.dir = "user://test/no-packs"
	RidePacks._changed()


## Data & Help from Home: links, Credits and back, a bad file, import, auto backup after a ride, both deletions.
func _data_help() -> void:
	RiderDefaults.use(root)
	var profile := root.get_node("Profile")
	profile.set_value("language", "en")  # switching riders applies it again
	var trainer: TrainerService = root.get_node("Trainer")
	var notify := root.get_node("Notify")
	var safe := [profile.root, RouteLibrary.import_dir, RidePacks.dir, trainer.devices_path, root.get_node("Graphics").settings_path,
		Backup.settings_path, RideHistory.dir].all(func(path): return path.begins_with("user://tests/"))
	check(safe, "every path is a test one")
	if not safe:
		return  # never the rider's own data
	var press := func(node: Node, text: String) -> void:
		node.find_children("*", "Button", true, false).filter(func(b): return b.text == text)[0].pressed.emit()
	var row := func(node: Node, text: String) -> Button:
		return node.find_children("*", "Button", true, false).filter(func(b): return text in b.find_children("*", "Label", true, false).map(func(l): return l.text))[0]

	var menu := await _open_menu()
	var corner: Array = menu._corner_bottom.get_children().filter(func(b): return b is Button).map(func(b): return b.text)
	check(corner == ["TRY THE DEMO", "DATA & HELP"], "one button for both: %s" % [corner])
	press.call(menu, "DATA & HELP")
	check(await _scene_after("DataHelp"), "it opens Data & Help")
	menu.free()
	check(row.call(current_scene, "Report an issue").tooltip_text == "https://github.com/florianvazelle/Roulibrr/issues/new?labels=bug", "the issue link")
	row.call(current_scene, "Credits").pressed.emit()
	check(await _scene_after("Credits"), "Credits opens")
	await _press_esc()
	check(await _scene_after("DataHelp"), "its Back returns to Data & Help")
	var screen: Control = current_scene

	screen._on_backup("notes.zip", "hello".to_utf8_buffer())
	check(notify.text == "notes.zip is not a usable backup." and _modal_in(screen) == null, "a bad file is refused: %s" % notify.text)
	var ride := RideRecorder.new_ride(1764000000, 200)
	for i in 60:
		RideRecorder.append_sample(ride, {"t": i, "speed": 10.0, "power": 200})
	RideMetrics.finalize(ride)
	RideHistory.save(ride)
	var backup := Backup.build(profile)
	profile.add_profile("Ben")
	profile.set_value("language", "en")
	RideHistory.save(ride)
	screen._on_backup("mine.zip", backup.bytes)
	await _press(_modal_in(screen), "Cancel")
	check(profile.profiles.size() == 2, "cancelling an import changes nothing")

	press.call(screen, "DELETE HISTORY")
	await _press(_modal_in(screen), "Cancel")
	check(RideHistory.list().size() == 1, "cancelling keeps the history")
	press.call(screen, "DELETE HISTORY")
	await _press(_modal_in(screen), "Delete history")
	check(RideHistory.list().is_empty() and profile.active_name() == "Ben", "Ben's history is gone")
	check(FileAccess.file_exists(profile.profile_dir("").path_join("rides/1764000000.json")), "the other rider's is not")

	screen._on_backup("mine.zip", backup.bytes)
	await _press(_modal_in(screen), "Replace my data")
	check(await _scene_after("MainMenu"), "an import opens Home")
	check(profile.profiles.size() == 1 and RideHistory.list().size() == 1, "with the backup's riders and rides")

	var folder := ProjectSettings.globalize_path(DIR + "/backups")
	RiderProfile._remove_tree(folder)
	DirAccess.make_dir_recursive_absolute(folder)
	screen = await _open_screen("data_help")
	screen._set_folder(folder)
	check(DirAccess.get_files_at(folder).size() == 1 and screen._turn_off.visible and screen._folder.text == folder, "picking a folder writes a first backup")
	screen._set_folder("")
	check(not screen._turn_off.visible and not screen._folder.visible, "turned off")
	screen.free()
	Backup.set_auto_folder(folder)
	RiderProfile._remove_tree(folder)
	DirAccess.make_dir_recursive_absolute(folder)
	for gone in [false, true]:
		if gone:
			RiderProfile._remove_tree(folder)
		ride.id = str(1764100000 + int(gone))
		var report_script = load("res://scenes/ride_report.gd")
		report_script.pending = {"ride": ride, "mode": "after_ride", "note": ""}
		var report: Control = await _open_screen("ride_report")
		notify.clear()
		report._save()
		check(await _scene_after("HistoryScreen"), "Save opens History")
		report.free()
		check(RideHistory.list().any(func(e): return e.id == ride.id), "the ride is saved")
		if gone:
			check(notify.text.begins_with("Auto backup failed") and notify.kind == "error", "a failed backup is said: %s" % notify.text)
		else:
			check(DirAccess.get_files_at(folder).size() == 1, "and backed up")

	profile.add_profile("Ben")
	profile.set_value("language", "en")
	UI.go(self, "data_help")
	await _scene_after("DataHelp")
	screen = current_scene
	press.call(screen, "DELETE ALL DATA")
	await _press(_modal_in(screen), "Cancel")
	check(profile.profiles.size() == 2, "cancelling keeps everything")
	press.call(screen, "DELETE ALL DATA")
	await _press(_modal_in(screen), "Delete all data")
	check(await _scene_after("ProfilePicker") and FirstRunTour.step == "account", "deleting all data starts the tour")
	check(profile.profiles.map(func(p): return p.name) == ["Rider"] and RideHistory.list().is_empty() and Backup.auto_settings().folder == "",
		"nothing is left")
	FirstRunTour.step = ""


func _star_of(row: Button) -> StarButton:
	return row.get_node(row.focus_neighbor_right)


## The screens whose message labels moved to Notify still fit the smallest window, with no result label left.
func _screens_fit() -> void:
	var size := Vector2i(593, 356)
	for scene in ["devices_screen", "routes_screen", "workouts_screen", "history_screen", "data_help"]:
		var viewport := SubViewport.new()
		viewport.size = size
		root.add_child(viewport)
		var screen: Control = load("res://scenes/%s.tscn" % scene).instantiate()
		viewport.add_child(screen)
		for i in 10:
			await process_frame
		for problem in LayoutCheck.problems(screen, Rect2(Vector2.ZERO, size)):
			check(false, "%s at 593x356: %s" % [scene, problem])
		check(scene == "data_help" or screen.find_children("*", "Label", true, false).filter(func(l): return l.theme_type_variation == "ErrorLabel").is_empty(),
			"%s keeps no red result label" % scene)
		viewport.free()


func _write_unfinished(recorder: RideRecorder) -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var lines := [JSON.stringify({"start": 1764000000, "ftp": 200})]
	for t in 180:
		lines.append(JSON.stringify({"t": t, "power": 150, "cadence": 90, "speed": 30.0, "distance": t * 8.3}))
	var file := FileAccess.open(recorder.current_path, FileAccess.WRITE)
	file.store_string("\n".join(lines) + "\n")
	file.close()


## Home's rider tile shows the rider's initials, and the button around it opens Profile.
func _rider_button() -> void:
	var menu := await _open_menu()
	var profile := root.get_node("Profile")
	var avatar: Button = menu.find_children("*", "Button", true, false).filter(
			func(b): return b.theme_type_variation == "Avatar").front()
	check(avatar != null and avatar.text == UI.initials(profile.active_name()), "the tile shows the initials")
	check(menu._rider.tooltip_text == profile.active_name(), "hovering it shows the full name")
	check(is_equal_approx(avatar.size.x, avatar.size.y), "it is square: %s" % avatar.size)
	var holder := Control.new()
	menu.add_child(holder)
	var small := UI.rider_tile(holder, "F", UI.RIDER_COLOURS[0], "", "", func(): pass, 52)
	check(small.get_combined_minimum_size() == Vector2(52, 52), "Profile's tile is square: %s" % small.get_combined_minimum_size())
	menu._rider.pressed.emit()
	await create_timer(1.0).timeout
	check(current_scene != null and current_scene.name == "ProfileScreen", "pressing it opens Profile")
	menu.free()


## The title rolls in once per launch, BRR shivers while the mouse is over it, and reduce motion keeps it in place.
func _title_motion() -> void:
	var script: GDScript = load("res://scenes/main_menu.gd")
	var profile := root.get_node("Profile")
	var still := func(menu: Control) -> bool:
		return menu._wordmark.get_children().all(func(l): return is_zero_approx(l.offset_transform_position.x) and is_zero_approx(l.offset_transform_rotation))
	script.set("_rolled", false)
	var menu := await _open_menu()
	check(menu._wordmark.get_child(0).offset_transform_position.x < -100.0, "the title starts off the left edge")
	await create_timer(3.0).timeout
	check(still.call(menu) and menu._tagline.modulate.a == 1.0 and not menu.is_processing(), "the title settles and stops")
	menu._wordmark.mouse_entered.emit()
	await create_timer(0.5).timeout
	check(menu._cold == 1.0 and menu.is_processing() and not still.call(menu), "BRR keeps shivering under the mouse")
	check(is_zero_approx(menu._wordmark.get_child(4).offset_transform_position.x), "ROULI stays still")
	menu._wordmark.mouse_exited.emit()
	await create_timer(0.5).timeout
	check(still.call(menu) and not menu.is_processing(), "and stops when the mouse leaves")
	menu.free()
	menu = await _open_menu()
	check(still.call(menu) and menu._tagline.modulate.a == 1.0, "back on Home, the title is in place")
	menu.free()
	script.set("_rolled", false)
	profile.data.reduce_motion = true
	menu = await _open_menu()
	check(still.call(menu) and menu._tagline.modulate.a == 1.0, "reduce motion: the title is in place at once")
	menu._wordmark.mouse_entered.emit()
	await create_timer(0.5).timeout
	check(still.call(menu) and menu._wordmark.get_child(7).self_modulate != Color.WHITE, "reduce motion: BRR turns blue without shaking")
	menu.free()
	profile.data.reduce_motion = false


func _open_menu() -> Control:
	load("res://scenes/main_menu.gd").set("_asked", true)  # skip "who's riding?"
	var menu: Control = load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(menu)
	for i in 3:
		await process_frame
	return menu


func _modal_in(menu: Node) -> Control:
	for node in menu.get_children():
		if node is UI.Modal and not node.has_meta("closing"):
			return node
	return null


func _press(modal: Control, text: String) -> void:
	for b in modal.buttons.get_children():
		if b is Button and b.text == TranslationServer.translate(text).to_upper():
			b.pressed.emit()
	await create_timer(0.4).timeout


## The report lists what saving a new ride earns, says when a simulated ride doesn't count, and shows nothing from History.
func _report_progress() -> void:
	TranslationServer.set_locale("en")
	var saved_dir := RideHistory.dir
	RideHistory.dir = DIR + "/progress"  # an empty history, never the rider's own
	DirAccess.make_dir_recursive_absolute(RideHistory.dir)
	var ride := RideRecorder.new_ride(1000, 200)
	for i in 6000:  # 60 km: level 2
		RideRecorder.append_sample(ride, {"t": i, "speed": 10.0, "power": 200})
	ride.elapsed = 6000
	ride.trainer = "kickr"
	RideMetrics.finalize(ride)
	var texts := func(mode: String) -> Array:
		var report_script = load("res://scenes/ride_report.gd")  # untyped: RideReport names autoloads
		report_script.pending = {"ride": ride, "mode": mode, "note": ""}
		var report: Control = load("res://scenes/ride_report.tscn").instantiate()
		root.add_child(report)
		await process_frame
		var found := report.find_children("*", "Label", true, false).map(func(l): return l.text)
		report.free()
		return found
	var after: Array = await texts.call("after_ride")
	check("Level 2" in after and "+1200 XP" in after, "a new ride lists its XP and level: %s" % [after.filter(func(t): return "XP" in t)])
	check(not (await texts.call("history")).any(func(t): return "XP" in t), "a ride from History lists nothing")
	ride.trainer = "simulated"
	var simulated: Array = await texts.call("after_ride")
	check(OS.is_debug_build() or simulated.any(func(t): return "doesn't count" in t), "a simulated ride doesn't count in a release build")
	RideHistory.dir = saved_dir


## The unfinished ride modal: Esc keeps the file for next launch, Save stores it, Discard drops it.
func _recovery_modal() -> void:
	var recorder: RideRecorder = root.get_node("Recorder")
	var saved_path := recorder.current_path
	var saved_dir := RideHistory.dir
	recorder.current_path = DIR + "/current.jsonl"  # never touch the rider's own ride files
	RideHistory.dir = DIR
	_write_unfinished(recorder)
	var menu := await _open_menu()
	var m := _modal_in(menu)
	check(m != null, "an unfinished ride opens the recovery modal")
	await _press_esc()
	await create_timer(0.4).timeout
	check(_modal_in(menu) == null and FileAccess.file_exists(recorder.current_path), "Esc closes it and keeps the ride file")
	menu.free()
	menu = await _open_menu()
	check(_modal_in(menu) != null, "the ride is offered again on the next launch")
	var before := RideHistory.list().size()
	await _press(_modal_in(menu), "Save")
	check(not FileAccess.file_exists(recorder.current_path) and RideHistory.list().size() == before + 1, "Save stores the ride")
	menu.free()
	_write_unfinished(recorder)
	menu = await _open_menu()
	await _press(_modal_in(menu), "Discard")
	check(not FileAccess.file_exists(recorder.current_path) and RideHistory.list().size() == before + 1, "Discard drops it unsaved")
	menu.free()
	for file in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + "/" + file)
	recorder.current_path = saved_path
	RideHistory.dir = saved_dir


func _ride_hud(choice: String) -> Control:
	var trainer: TrainerService = root.get_node("Trainer")
	Demo.prepare(choice, trainer)
	Demo.active = false  # never start the demo's own recording
	return await _open_hud()


func _open_hud() -> Control:
	var view := SubViewport.new()
	view.size = Vector2i(1280, 720)
	root.add_child(view)
	var hud: Control = load("res://scenes/ride_screen.tscn").instantiate()
	view.add_child(hud)
	for i in 10:
		await process_frame
	return hud


## The ERG switch is off in a free ride and on in a workout, where turning it off brings the gear. F3 opens the debug view.
func _ride_modes() -> void:
	TranslationServer.set_locale("en")  # the rider's saved language would change the texts checked
	var recorder: RideRecorder = root.get_node("Recorder")
	var saved_path := recorder.current_path
	recorder.current_path = DIR + "/current.jsonl"
	var hud := await _ride_hud("free")
	check(hud._erg.is_visible_in_tree() and not hud._erg.button_pressed, "a free ride has an ERG switch, off")
	var debug: Control = hud._debug_label.get_parent()
	check(not debug.visible, "the debug view starts hidden")
	var f3 := InputEventKey.new()
	f3.keycode = KEY_F3
	f3.pressed = true
	hud.get_viewport().push_input(f3)
	await process_frame
	await process_frame
	check(debug.visible and hud._debug_label.text.begins_with("Virtual shifting on · 17/24") and hud._debug_label.text.contains("sent grade"), "F3 shows the gear and the grade sent: %s" % hud._debug_label.text)
	hud.get_viewport().push_input(f3.duplicate())
	await process_frame
	check(not debug.visible, "F3 again hides it")
	var graphics: Node = root.get_node("Graphics")
	var counted: bool = graphics.settings.fps_counter
	for on in [true, false]:  # as Settings does over a ride; not saved, so the rider's own choice stays
		graphics.settings.fps_counter = on
		await process_frame
		await process_frame
		check(hud._fps.is_visible_in_tree() == on, "the FPS counter turns %s during a ride" % ("on" if on else "off"))
	check(hud._fps.text.ends_with(" fps"), "with a value: %s" % hud._fps.text)
	graphics.settings.fps_counter = counted
	hud.get_parent().free()
	hud = await _ride_hud("workout")
	check(hud._erg != null and hud._erg.button_pressed, "a workout has an ERG switch, on")
	hud._erg.button_pressed = false
	await create_timer(1.2).timeout
	check(hud._pair_caption.text == "Gear" and hud._pair_value.text == "17", "ERG off shows Gear 17/24: %s %s" % [hud._pair_caption.text, hud._pair_value.text])
	hud.get_parent().free()
	if recorder.state != RideRecorder.State.IDLE:
		recorder.finish()
	recorder.discard_current()
	recorder.current_path = saved_path


## ERG on a free ride: the target replaces the gear, every + steps it, a pause lets go and so does leaving.
func _free_ride_erg() -> void:
	var trainer: TrainerService = root.get_node("Trainer")
	var recorder: RideRecorder = root.get_node("Recorder")
	var saved_path := recorder.current_path
	recorder.current_path = DIR + "/current.jsonl"
	var hud := await _ride_hud("free")
	var sim = trainer.trainer
	sim.add_effort(80)  # pedalling starts the ride
	await process_frame
	await process_frame
	var backend := FakeBackend.new()
	trainer.trainer = null
	trainer.devices_changed.emit()
	check(not hud._erg.visible, "no trainer, no ERG switch")
	trainer.power_meter = BleDevice.new(backend, "2", "Assioma", PackedStringArray(["1818"]))
	trainer.devices_changed.emit()
	check(not hud._erg.visible, "none with a power meter alone")
	trainer.power_meter = null
	trainer.trainer = sim
	trainer.devices_changed.emit()
	check(hud._erg.visible, "a controllable trainer brings it back")
	check(recorder.state == RideRecorder.State.RECORDING, "the ride records")
	hud._erg.button_pressed = true
	var watts := trainer.erg_watts
	var shows := func(target: int) -> bool:
		return hud._pair_row.visible and hud._pair_caption.text == "Target" and hud._pair_value.text == str(target) \
			and not hud._ladder.visible and hud._power_target.visible and hud._power_target.text == "/ %d W" % target
	await process_frame
	await process_frame
	check(trainer.free_erg and shows.call(watts), "on, the target replaces the gear: %s %s %s" % [hud._pair_caption.text, hud._pair_value.text, hud._power_target.text])
	var effort: int = sim.effort
	var up := InputEventKey.new()
	up.keycode = KEY_UP
	up.pressed = true
	hud.get_viewport().push_input(up)
	check(trainer.erg_watts == watts + 10, "Up adds 10 W")
	trainer.control_pressed.emit("harder")
	check(trainer.erg_watts == watts + 20, "so does a controller")
	hud._pair_row.find_children("*", "Button", true, false)[0].pressed.emit()
	check(trainer.erg_watts == watts + 30 and sim.effort == effort, "and the + button, with the cadence unchanged")
	hud._toggle_pause()
	await create_timer(0.7).timeout
	check(shows.call(watts + 30) and trainer._last_sent == {"sim": 0.0}, "paused: the target shows, the road is flat: %s" % trainer._last_sent)
	hud._toggle_pause()
	hud._erg.button_pressed = false
	await process_frame
	await process_frame
	check(hud._pair_caption.text == "Gear" and hud._pair_value.text == "17" and hud._ladder.visible and not hud._power_target.visible, "off, Gear 17/24 is back: %s %s" % [hud._pair_caption.text, hud._pair_value.text])
	hud._erg.button_pressed = true
	trainer.road_grade = 6.0
	hud.get_parent().free()
	check(trainer.mode == TrainerService.Mode.SIMULATION and not trainer.free_erg and trainer.road_grade == 0.0
		and trainer._last_sent == {"sim": 0.0}, "leaving with ERG on lets go: %s" % trainer._last_sent)
	hud = await _open_hud()
	check(not hud._erg.button_pressed and hud._pair_caption.text == "Gear", "the next ride starts with ERG off")
	hud.get_parent().free()
	backend.free()
	recorder.finish()
	recorder.discard_current()
	recorder.current_path = saved_path


## Records scans and connections; the checks below send its events by hand.
class FakeBackend extends BleBackend:
	var scans := []
	var vibrations := []

	func _write(_id: String, _service: String, characteristic: String, bytes: PackedByteArray) -> void:
		if characteristic == ObcButtons.VIBRATION:
			vibrations.append(bytes[1])

	func is_available() -> bool:
		return true

	func _scan(kind: String, _all: bool) -> void:
		scans.append(kind)


## Controller buttons on a real ride screen follow the same rules as the keys.
func _controller_buttons() -> void:
	var trainer: TrainerService = root.get_node("Trainer")
	var recorder: RideRecorder = root.get_node("Recorder")
	var saved_path := recorder.current_path
	DirAccess.make_dir_recursive_absolute(DIR)
	recorder.current_path = DIR + "/current.jsonl"
	Demo.prepare("free", trainer)
	Demo.active = false
	trainer.trainer.effort = 0  # not pedalling: the ride waits
	trainer.trainer._update()
	var hud := await _open_hud()
	var views := [0]
	hud.camera_pressed.connect(func(): views[0] += 1)
	for action in ["pause", "resume", "lap"]:
		trainer.control_pressed.emit(action)
	check(recorder.state == RideRecorder.State.IDLE, "before the start, pause, resume and lap do nothing")
	trainer.trainer.effort = 80
	trainer.trainer._update()
	for i in 10:
		await process_frame
	check(recorder.state == RideRecorder.State.RECORDING, "pedalling starts the ride")
	trainer.control_pressed.emit("pause")
	check(recorder.state == RideRecorder.State.PAUSED, "pause pauses")
	trainer.control_pressed.emit("pause")
	check(recorder.state == RideRecorder.State.RECORDING, "pause again resumes")
	var before_resume := [trainer.gear, trainer.trainer.effort]
	trainer.control_pressed.emit("resume")
	check(recorder.state == RideRecorder.State.RECORDING and before_resume == [trainer.gear, trainer.trainer.effort], "resume while riding does nothing")
	trainer.control_pressed.emit("pause")
	trainer.control_pressed.emit("resume")
	check(recorder.state == RideRecorder.State.RECORDING, "and resumes a paused ride")
	while recorder.ride.samples.t.is_empty():  # a lap needs a recorded second
		await process_frame
	var laps: int = recorder.ride.laps.size()
	trainer.control_pressed.emit("lap")
	check(recorder.ride.laps.size() == laps + 1, "lap adds a lap")
	hud._set_controls_hidden(true)
	trainer.control_pressed.emit("camera")
	check(views[0] == 1 and not hud._controls_hidden, "camera changes the view once and brings the controls back")
	var before := [trainer.gear, trainer.trainer.effort]
	trainer.control_pressed.emit("harder")
	var by_button := [trainer.gear, trainer.trainer.effort]
	trainer.gear = before[0]
	trainer.trainer.effort = before[1]
	var up := InputEventKey.new()
	up.keycode = KEY_UP
	up.pressed = true
	hud.get_viewport().push_input(up)
	check(by_button != before and by_button == [trainer.gear, trainer.trainer.effort], "harder is the Up key: %s to %s" % [before, by_button])
	var settings: Control = hud.open_settings()
	laps = recorder.ride.laps.size()
	for action in ["pause", "resume", "lap", "camera", "harder"]:
		trainer.control_pressed.emit(action)
	check(recorder.state == RideRecorder.State.PAUSED and recorder.ride.laps.size() == laps and views[0] == 1
		and by_button == [trainer.gear, trainer.trainer.effort], "with Settings open, buttons change nothing")
	settings.close()
	await create_timer(0.4).timeout
	hud.get_parent().free()
	recorder.finish()
	recorder.discard_current()
	recorder.current_path = saved_path


## A Zwift Ride message with these button bits pressed, through a connected controller.
func _hold(zwift: ZwiftController, pressed: int) -> void:
	var out := PackedByteArray([0x23, 0x08])
	var value := 0xFFFFFFFF & ~pressed
	while value >= 0x80:
		out.append(value & 0x7F | 0x80)
		value >>= 7
	out.append(value)
	zwift.on_notified("0002", out)


func _zwift_ride(trainer: TrainerService, backend: BleBackend) -> ZwiftController:
	var zwift := ZwiftController.new(backend, "9", "Zwift Ride", PackedStringArray(["fc82"]))
	zwift.pressed.connect(trainer.control_pressed.emit)
	zwift.released.connect(trainer.control_released.emit)
	trainer.controller = zwift
	return zwift


## ERG, +1 min, Skip and Finish from a Zwift Ride: what can't be undone needs a hold, and anything that breaks the
## hold leaves the ride going.
func _controller_holds() -> void:
	const A := 0x10
	const B := 0x20
	const Y := 0x40
	const RIGHT := 0x4
	TranslationServer.set_locale("en")
	var trainer: TrainerService = root.get_node("Trainer")
	var recorder: RideRecorder = root.get_node("Recorder")
	var saved := [recorder.current_path, RideHistory.dir]
	recorder.current_path = DIR + "/current.jsonl"
	RideHistory.dir = DIR
	var backend := BleBackend.new()
	Demo.prepare("workout", trainer)
	Demo.active = false
	trainer.trainer.effort = 0
	trainer.trainer._update()
	var hud := await _open_hud()
	var zwift := _zwift_ride(trainer, backend)
	for button in [Y, B]:
		_hold(zwift, button)
		_hold(zwift, 0)
	_hold(zwift, A | RIGHT)
	await create_timer(2.3).timeout
	_hold(zwift, 0)
	check(recorder.state == RideRecorder.State.IDLE and hud._erg.button_pressed and hud._player == null, "before the start, the buttons do nothing, held or not")
	trainer.trainer.effort = 80
	trainer.trainer._update()
	for i in 10:
		await process_frame
	check(recorder.state == RideRecorder.State.RECORDING, "pedalling starts the workout")
	var player: WorkoutPlayer = hud._player
	var lasts: int = player.current().duration
	_hold(zwift, B)
	_hold(zwift, 0)
	check(player.current().duration == lasts + 60, "B adds a minute")
	_hold(zwift, Y)
	_hold(zwift, 0)
	check(not hud._erg.button_pressed and not player.erg, "Y turns the workout's ERG off")
	_hold(zwift, Y)
	_hold(zwift, 0)
	check(hud._erg.button_pressed and player.erg, "and on again")
	hud._erg.disabled = true  # as in a free ride block
	_hold(zwift, Y)
	_hold(zwift, 0)
	check(hud._erg.button_pressed and player.erg, "a locked switch stays")
	hud._erg.disabled = false
	_hold(zwift, RIGHT)
	await create_timer(0.3).timeout
	_hold(zwift, 0)
	await create_timer(1.0).timeout
	check(player.index == 0, "a tap on the right arrow skips nothing")
	_hold(zwift, RIGHT)
	await create_timer(2.3).timeout
	_hold(zwift, 0)
	check(player.index == 1, "holding it skips one block: %d" % player.index)
	_hold(zwift, A)
	check(recorder.state == RideRecorder.State.PAUSED, "A pauses at once")
	await create_timer(1.2).timeout
	check(hud._finish_fill.size.x > 1.0, "and fills Finish while held")
	_hold(zwift, 0)
	await create_timer(1.2).timeout
	check(recorder.state == RideRecorder.State.PAUSED and hud._finish_fill.size.x == 0.0, "let go early, the ride is only paused")
	_hold(zwift, A)
	_hold(zwift, 0)
	_hold(zwift, A)
	await create_timer(0.5).timeout
	var settings: Control = hud.open_settings()
	await create_timer(2.0).timeout
	check(recorder.state == RideRecorder.State.PAUSED, "opening Settings breaks the hold")
	settings.close()
	await create_timer(0.4).timeout
	_hold(zwift, 0)
	trainer.control_pressed.emit("pause")
	await create_timer(2.3).timeout
	check(recorder.state != RideRecorder.State.IDLE, "a pause from a device that doesn't tell releases never finishes")
	_hold(zwift, A)
	await create_timer(0.5).timeout
	zwift.on_disconnected()
	await create_timer(2.0).timeout
	check(recorder.state != RideRecorder.State.IDLE, "neither does a controller lost while held")
	zwift = _zwift_ride(trainer, backend)
	trainer.trainer.effort = 0  # this HUD outlives the scene change, and pedalling would start a new ride
	trainer.trainer._update()
	_hold(zwift, A)
	await create_timer(2.8).timeout
	check(recorder.state == RideRecorder.State.IDLE and current_scene != null and current_scene.name == "RideReport", "held for 2 s, A finishes the ride and opens its report: %s" % current_scene)
	trainer.controller = null
	hud.get_parent().free()
	if current_scene:
		current_scene.free()
	backend.free()
	recorder.discard_current()
	recorder.current_path = saved[0]
	RideHistory.dir = saved[1]


## Presses and releases an OpenBikeControl button, through the service's own handling.
func _obc_press(trainer: TrainerService, id: int, value := 1) -> void:
	for state in [value, 0]:
		trainer.backend.notified.emit("obc", "f681", PackedByteArray([0x01, id, state]))


## Connects an OpenBikeControl controller through a fake backend, past the time its buttons are ignored.
## Returns what _obc_drop puts back.
func _obc_connect(trainer: TrainerService) -> Array:
	var saved := [trainer.backend, trainer.devices_path, trainer.remembered]
	DirAccess.make_dir_recursive_absolute(DIR)
	trainer.devices_path = DIR + "/devices.json"  # never the rider's own devices
	trainer.remembered = {}
	trainer.attach_backend(FakeBackend.new())
	trainer.scan("controller")
	trainer.backend.connected.emit("obc", PackedStringArray(["f680"]))
	trainer.controller.connected_at -= 10.0
	return saved


func _obc_drop(trainer: TrainerService, saved: Array) -> void:
	trainer.disconnect_kind("controller")
	trainer.backend.free()
	trainer.backend = saved[0]
	trainer.devices_path = saved[1]
	trainer.remembered = saved[2]


## Every OpenBikeControl ride button on a real ride screen, in a free ride and in a workout.
func _open_buttons_ride() -> void:
	const SKIP := 0x32
	const PREVIOUS := 0x36
	const MODE := 0x38
	const BREAK := 0x39
	const CRUISE := 0x3C
	TranslationServer.set_locale("en")
	var trainer: TrainerService = root.get_node("Trainer")
	var recorder: RideRecorder = root.get_node("Recorder")
	var saved_path := recorder.current_path
	recorder.current_path = DIR + "/current.jsonl"
	var saved := _obc_connect(trainer)
	var hud := await _ride_hud("free")
	trainer.trainer.effort = 80
	trainer.trainer._update()
	for i in 10:
		await process_frame
	check(recorder.state == RideRecorder.State.RECORDING and trainer.riding, "the ride records and takes the buttons")
	_obc_press(trainer, 0x03, 13)
	check(trainer.gear == 12, "Gear Set picks gear 12: %d" % trainer.gear)
	_obc_press(trainer, 0x03, 200)
	check(trainer.gear == 24, "or the nearest one: %d" % trainer.gear)
	var views := []
	hud.view_picked.connect(func(index): views.append(index))
	hud.camera_pressed.connect(func(): views.append("next"))
	_obc_press(trainer, 0x40)
	_obc_press(trainer, 0x40, 3)
	check(views == ["next", 1], "Camera View, next and by name: %s" % [views])
	for id in [SKIP, PREVIOUS, 0x14, 0x15, 0x17]:
		_obc_press(trainer, id)
	await process_frame
	check(recorder.state == RideRecorder.State.RECORDING and hud._settings == null and trainer.riding, "Skip, Previous, Select, Back and Home do nothing in a free ride")
	_obc_press(trainer, CRUISE, 50)
	check(hud._erg.button_pressed and trainer.free_erg and trainer.erg_watts == 250, "Cruise Control holds 250 W: %d" % trainer.erg_watts)
	_obc_press(trainer, 0x03, 5)
	check(trainer.gear == 24, "with ERG on there is no gear to pick")
	_obc_press(trainer, CRUISE, 5)
	check(hud._erg.button_pressed, "a reserved value does nothing")
	_obc_press(trainer, CRUISE)
	check(not hud._erg.button_pressed, "pressed, it lets go")
	_obc_press(trainer, MODE)
	check(hud._erg.button_pressed, "Change Mode turns ERG on")
	_obc_press(trainer, MODE)
	check(not hud._erg.button_pressed, "and off")
	_obc_press(trainer, 0x44)
	await process_frame
	check(not hud.visible, "HUD Toggle hides the HUD")
	_obc_press(trainer, 0x01)
	await process_frame
	check(not hud.visible, "another button leaves it hidden")
	_obc_press(trainer, 0x44)
	check(hud.visible, "again, it is back")
	_obc_press(trainer, 0x44)
	hud.get_viewport().push_input(InputEventMouseMotion.new())
	check(hud.visible, "the mouse brings it back")
	_obc_press(trainer, 0x44)
	_obc_press(trainer, BREAK)
	await process_frame
	check(recorder.state == RideRecorder.State.PAUSED and hud.visible, "Take a Break pauses, and a pause brings the HUD back")
	_obc_press(trainer, BREAK)
	check(recorder.state == RideRecorder.State.PAUSED, "a second one stays paused")
	_obc_press(trainer, 0x34)
	check(recorder.state == RideRecorder.State.RECORDING, "Resume rides on")
	_obc_press(trainer, 0x45)  # a free ride has no map
	check(hud._route_map == null, "no map, nothing to toggle")
	_obc_press(trainer, 0x16)
	check(hud._settings != null and not trainer.riding, "Menu opens Settings")
	await create_timer(0.4).timeout
	hud.get_parent().free()
	check(not trainer.riding, "a closed ride no longer takes the buttons")
	recorder.finish()
	recorder.discard_current()

	hud = await _ride_hud("climb")
	check(hud._route_map != null and hud._route_map.visible, "a route shows its map")
	_obc_press(trainer, 0x45)
	check(not hud._route_map.visible, "Map Toggle hides it")
	_obc_press(trainer, 0x45)
	check(hud._route_map.visible, "and shows it")
	hud.get_parent().free()
	if recorder.state != RideRecorder.State.IDLE:
		recorder.finish()
	recorder.discard_current()

	hud = await _ride_hud("workout")
	trainer.trainer.effort = 80
	trainer.trainer._update()
	for i in 10:
		await process_frame
	var player: WorkoutPlayer = hud._player
	check(player != null, "the workout runs")
	trainer.backend.vibrations.clear()
	_obc_press(trainer, SKIP)
	check(player.index == 1, "one press skips one block: %d" % player.index)
	check(trainer.backend.vibrations == [ObcButtons.DOUBLE_PULSE], "a new block vibrates twice: %s" % [trainer.backend.vibrations])
	_obc_press(trainer, PREVIOUS)
	check(player.index == 0 and player.elapsed == 0, "Previous Interval goes back: %d" % player.index)
	_obc_press(trainer, CRUISE, 50)
	check(player.erg and trainer.erg_watts != 250, "Cruise Control does nothing in a workout")
	_obc_press(trainer, MODE)
	check(not player.erg, "Change Mode turns the workout's ERG off")
	player.completed.disconnect(player.completed.get_connections().filter(func(c): return c.callable.get_method() == "finish_ride")[0].callable)  # it would change scene
	trainer.backend.vibrations.clear()
	player.index = player.segments.size() - 1
	player.elapsed = player.block_start(player.index)
	_obc_press(trainer, SKIP)
	check(player.done and trainer.backend.vibrations == [ObcButtons.SUCCESS], "the end has its own pattern: %s" % [trainer.backend.vibrations])
	hud.get_parent().free()
	recorder.finish()
	recorder.discard_current()
	recorder.current_path = saved_path
	_obc_drop(trainer, saved)


func _scene_after(name: String) -> bool:
	for i in 120:
		await process_frame
		if current_scene and current_scene.name == name:
			await create_timer(0.6).timeout  # the screen's entrance
			return true
	return false


## The menu buttons of an OpenBikeControl controller on real screens, and Back in the Settings over a ride.
func _open_buttons_menus() -> void:
	var trainer: TrainerService = root.get_node("Trainer")
	var recorder: RideRecorder = root.get_node("Recorder")
	var saved_path := recorder.current_path
	recorder.current_path = DIR + "/current.jsonl"
	var saved := _obc_connect(trainer)
	var screen := Control.new()
	screen.size = Vector2(1280, 720)
	root.add_child(screen)
	var counts := {"back": 0, "one": 0, "two": 0}
	var page := UI.screen(screen, "Check")
	var rows := UI.scroll(page)
	UI.button(rows, "One", func(): counts.one += 1)
	UI.button(rows, "Two", func(): counts.two += 1)
	UI.footer(page, func(): counts.back += 1)
	await create_timer(0.4).timeout
	_obc_press(trainer, 0x11)
	await process_frame
	await process_frame
	for state in [1, 0]:  # a + button, set up to shift and to select
		trainer.backend.notified.emit("obc", "f681", PackedByteArray([0x01, 0x01, state, 0x30, state, 0x14, state]))
	await process_frame
	await process_frame
	check(counts.one == 0 and counts.two == 1, "Down, then one press of Select: %s" % counts)
	var modal := UI.modal(screen, "Delete", "Delete this ride?")
	modal.add_button("Cancel", "normal", Callable())
	await create_timer(0.4).timeout
	_obc_press(trainer, 0x15)
	await create_timer(0.4).timeout
	check(not is_instance_valid(modal) and counts.back == 0, "Back closes the dialog only")
	_obc_press(trainer, 0x15)
	await process_frame
	await process_frame
	check(counts.back == 1, "then leaves the screen")
	screen.free()

	load("res://scenes/main_menu.gd").set("_asked", true)  # skip "who's riding?"
	UI.go(self, "history_screen")
	check(await _scene_after("HistoryScreen"), "the history opens")
	_obc_press(trainer, 0x17)
	check(await _scene_after("MainMenu"), "Home goes to the home screen")
	UI.go(self, "workout_editor")
	check(await _scene_after("WorkoutEditor"), "the editor opens")
	current_scene._dirty = true
	_obc_press(trainer, 0x17)
	await create_timer(0.6).timeout
	check(current_scene.name == "WorkoutEditor" and root.find_children("*", "Control", true, false).any(func(n): return n is UI.Modal), "Home asks about unsaved work first")
	current_scene.free()

	var hud := await _ride_hud("free")
	trainer.trainer.effort = 80
	trainer.trainer._update()
	for i in 10:
		await process_frame
	_obc_press(trainer, 0x16)
	await create_timer(0.4).timeout
	check(recorder.state == RideRecorder.State.PAUSED, "Menu opens Settings and pauses")
	hud._settings.close()
	await create_timer(0.4).timeout
	check(recorder.state == RideRecorder.State.RECORDING and trainer.riding, "closed, the ride takes the buttons again")
	trainer.trainer.effort = 0
	trainer.trainer._update()
	hud.get_parent().free()
	recorder.finish()
	recorder.discard_current()
	recorder.current_path = saved_path
	_obc_drop(trainer, saved)


## A connected controller's tile says what its buttons do, and fits a small window.
func _controller_tile() -> void:
	var trainer: TrainerService = root.get_node("Trainer")
	var backend := BleBackend.new()
	var size := Vector2i(593, 356)
	var zwift := ZwiftController.new(backend, "9", "Zwift Ride", PackedStringArray(["fc82"]))
	var open := BleDevice.new(backend, "8", "OpenBikeControl", PackedStringArray(["f680"]))
	var left := ZwiftController.new(backend, "7", "Zwift Click (left)", PackedStringArray(["fc82"]))
	for sample in [[zwift, "Shift, + and −. Click v2"], [left, "Shift, + and −. Click v2"], [open, "Shift, pause, laps, camera, workout blocks"]]:
		trainer.controller = sample[0]
		for lang in ["en", "fr", "de", "es", "it", "pt", "nl"]:
			TranslationServer.set_locale(lang)
			var viewport := SubViewport.new()
			viewport.size = size
			root.add_child(viewport)
			var screen: Control = load("res://scenes/devices_screen.tscn").instantiate()
			viewport.add_child(screen)
			for i in 10:
				await process_frame
			for problem in LayoutCheck.problems(screen, Rect2(Vector2.ZERO, size)):
				check(false, "devices with %s, %s: %s" % [sample[0].display_name, lang, problem])
			var texts := screen.find_children("*", "Label", true, false).filter(func(l): return l.text.begins_with("Shift, "))
			check(texts.size() == 1 and texts[0].text.begins_with(sample[1]), "%s's tile explains its buttons only" % sample[0].display_name)
			var warned := screen.find_children("*", "Label", true, false).any(func(l): return l.text == TranslationServer.translate(ZwiftController.LEFT_HALF_TEXT))
			check(warned == (sample[0] == left), "only a Click v2's left half warns about Zwift's lock")
			viewport.free()
	TranslationServer.set_locale("en")
	trainer.controller = null
	backend.free()


## "Save Bluetooth log" is on the Devices screen with a backend, available or not. It explains the file first and
## fits a small window in every language; only Save hands the file over.
func _bluetooth_log() -> void:
	var trainer: TrainerService = root.get_node("Trainer")
	var kept := trainer.backend
	var size := Vector2i(593, 356)
	for backend in [null, BleBackend.new(), FakeBackend.new()]:  # none, unavailable, available
		trainer.backend = backend
		for lang in ["en", "fr", "de", "es", "it", "pt", "nl"] if backend else ["en"]:
			TranslationServer.set_locale(lang)
			var viewport := SubViewport.new()
			viewport.size = size
			root.add_child(viewport)
			var screen: Control = load("res://scenes/devices_screen.tscn").instantiate()
			viewport.add_child(screen)
			for i in 5:
				await process_frame
			var title: String = TranslationServer.translate("Save Bluetooth log")
			var found := screen.find_children("*", "Button", true, false).filter(func(b): return b.text == title.to_upper())
			check(found.size() == (1 if backend else 0), "%d log buttons with backend %s, %s" % [found.size(), backend, lang])
			if found:
				found[0].pressed.emit()
				await create_timer(0.4).timeout  # the modal scales in
				var m: UI.Modal = _modal_in(screen)
				for problem in LayoutCheck.problems(m, Rect2(Vector2.ZERO, size)):
					check(false, "the log's explanation, %s: %s" % [lang, problem])
				var area: ScrollContainer = m.find_children("*", "ScrollContainer", true, false)[0]
				check(Rect2(Vector2.ZERO, size).encloses(area.get_global_rect()) and Rect2(Vector2.ZERO, size).encloses(m.card.get_global_rect()),
					"%s: the explanation is inside the window: %s" % [lang, m.card.get_global_rect()])
				for words in area.find_children("*", "Label", true, false):
					check(words.get_visible_line_count() == words.get_line_count() and words.get_global_rect().end.x <= area.get_global_rect().end.x,
						"%s: no text is cut" % lang)
				for i in 10:
					var down := InputEventAction.new()
					down.action = "ui_down"
					down.pressed = true
					viewport.push_input(down)
				var bar := area.get_v_scroll_bar()
				check(is_equal_approx(bar.value, maxf(bar.max_value - bar.page, 0.0)), "%s: the arrow keys reach the end of the text" % lang)
				var saves := func(): return screen.find_children("*", "FileDialog", true, false).size()
				check(saves.call() == 0, "nothing is delivered before Save")
				var buttons: Array = m.buttons.get_children()
				buttons[0].pressed.emit()
				check(saves.call() == 0, "nor on Cancel")
				screen._explain_log()
				_modal_in(screen).buttons.get_child(1).pressed.emit()
				check(saves.call() == 1, "Save opens the save dialog")
				var dialog: FileDialog = screen.find_children("*", "FileDialog", true, false)[0]
				check(dialog.current_file.begins_with("bluetooth-log-") and dialog.current_file.ends_with(".txt"), "named %s" % dialog.current_file)
			viewport.free()
		if backend:
			var lines: String = backend.ble_log.to_bytes().get_string_from_utf8()
			check(lines.contains("Bluetooth available" if backend.is_available() else "Bluetooth unavailable"), "the file says if Bluetooth is available")
			backend.free()
	TranslationServer.set_locale("en")
	trainer.backend = kept


## A Tacx FE-C trainer's open details point to the maker's app instead of offering Calibrate.
func _calibrate_button() -> void:
	var trainer: TrainerService = root.get_node("Trainer")
	var kept := [trainer.backend, trainer.devices_path, trainer.remembered]
	DirAccess.make_dir_recursive_absolute(DIR)
	trainer.devices_path = DIR + "/devices.json"  # never the rider's own devices
	trainer.remembered = {}
	var backend := FakeBackend.new()
	trainer.attach_backend(backend)
	for services in [["fec1", "1818"], ["1826"]]:
		trainer.scan("trainer")
		backend.device_found.emit("1", "Tacx")
		backend.connected.emit("1", PackedStringArray(services))
		if services == ["1826"]:
			backend.notified.emit("1", "2ad9", PackedByteArray([0x80, 0x00, 0x01]))
		var screen: Control = load("res://scenes/devices_screen.tscn").instantiate()
		screen._tab = "riding"
		screen._details_open = true
		root.add_child(screen)
		await process_frame
		var buttons := screen.find_children("*", "Button", true, false).filter(func(b): return b.text.to_upper() == "CALIBRATE")
		var texts := screen.find_children("*", "Label", true, false).filter(func(l): return l.text.begins_with("This trainer can't be calibrated"))
		var ftms := int(services == ["1826"])
		check(buttons.size() == ftms and texts.size() == 1 - ftms, "%s: %d Calibrate buttons, %d texts" % [services, buttons.size(), texts.size()])
		screen.free()
		trainer.disconnect_kind("trainer")
	trainer.backend = kept[0]
	trainer.devices_path = kept[1]
	trainer.remembered = kept[2]
	backend.free()


## With only a power meter: the ride runs on it, Home names it, the tour skips Devices, and an interrupted ride
## looks for it again. A device listed as a power meter that is a trainer still closes the picker.
func _power_meter_alone() -> void:
	var trainer: TrainerService = root.get_node("Trainer")
	var recorder: RideRecorder = root.get_node("Recorder")
	var kept := [trainer.backend, trainer.devices_path, trainer.remembered, recorder.current_path]
	DirAccess.make_dir_recursive_absolute(DIR)
	var backend := FakeBackend.new()
	trainer.devices_path = DIR + "/devices.json"  # never the rider's own devices or ride
	trainer.remembered = {}
	recorder.current_path = DIR + "/current.jsonl"
	Demo.prepare("free", trainer)
	Demo.active = false
	trainer.attach_backend(backend)
	var names := [{"id": root.get_node("Profile").active_id, "name": "Clothilde"}, root.get_node("Profile").profiles]
	root.get_node("Profile").profiles = [names[0]]  # in memory only
	trainer.scan("any")
	backend.device_found.emit("2", "Assioma Clothilde")
	backend.connected.emit("2", PackedStringArray(["1818"]))
	var menu := await _open_menu()
	check("Assioma Clothilde" in _card_texts(menu._devices), "Home names the power meter: %s" % [_card_texts(menu._devices)])
	menu.free()
	backend.notified.emit("2", "2a63", PackedByteArray([0, 0, 200, 0]))
	var hud := await _open_hud()
	check(trainer.trainer == null and trainer.power_meter != null, "no simulated trainer is started")
	check(not hud._status_row.visible and hud._trainer_name.text.begins_with("Assioma"), "no Not connected: %s" % hud._trainer_name.text)
	check(recorder.state == RideRecorder.State.RECORDING and recorder.ride.get("trainer") == "2" and recorder.latest.power == 200,
		"its power starts the ride and is recorded: %s" % recorder.latest)
	hud.get_parent().free()
	var log_text := backend.ble_log.to_bytes().get_string_from_utf8()
	check(log_text.contains("< d1 2a63 0000c800") and not log_text.contains(names[0].name), "the ride is in the Bluetooth log, the profile's name is not: %s" % log_text)
	root.get_node("Profile").profiles = names[1]
	trainer.disconnect_kind("power")
	hud = await _open_hud()  # the ride goes on, the power meter is gone
	check(backend.scans.back() == "power" and trainer.trainer == null, "an interrupted ride looks for the power meter: %s" % [backend.scans])
	backend.scans.clear()
	hud._reconnect.pressed.emit()
	check(hud._status_row.visible and hud._trainer_name.text.begins_with("Assioma") and backend.scans == ["power"], "so does Reconnect: %s" % [backend.scans])
	hud.get_parent().free()
	recorder.finish()
	recorder.discard_current()
	var screen: Control = load("res://scenes/devices_screen.tscn").instantiate()
	root.add_child(screen)
	screen._open_picker("power")
	backend.device_found.emit("7", "Neo", -50, PackedStringArray(["1818"]))
	await process_frame
	var row: Button = screen._picker_list.get_children().filter(func(c): return c is Button and not c.is_queued_for_deletion())[0]
	row.pressed.emit()
	backend.connected.emit("7", PackedStringArray(["1826", "1818"]))
	check(trainer.trainer != null and trainer.trainer.id == "7" and trainer.power_meter == null, "it connects as the trainer")
	check(screen._picker == null or screen._picker.has_meta("closing"), "and the picker closes")
	screen.free()
	trainer.disconnect_kind("trainer")
	trainer.scan("any")
	backend.device_found.emit("2", "Assioma")
	backend.connected.emit("2", PackedStringArray(["1818"]))
	var profile := root.get_node("Profile")
	var rider := [profile.root, profile.toured]
	profile.root = DIR  # go_next saves the rider list
	UI._going = true  # and changes scene: not here
	FirstRunTour.step = "account"
	FirstRunTour.go_next(self)
	check(FirstRunTour.step != "devices", "the tour skips Devices")
	backend.disconnected.emit("2")
	FirstRunTour.step = "account"
	FirstRunTour.go_next(self)
	check(FirstRunTour.step == "devices", "but not for one that dropped")
	FirstRunTour.step = ""
	UI._going = false
	profile.root = rider[0]
	profile.toured = rider[1]
	trainer.disconnect_kind("power")
	trainer.backend = kept[0]
	trainer.devices_path = kept[1]
	trainer.remembered = kept[2]
	recorder.current_path = kept[3]
	backend.free()
	for file in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + "/" + file)


func _card_texts(node: Node) -> Array:
	return node.find_children("*", "Label", true, false).map(func(l): return l.text)


## Home's checklist: its title and rows for each state, live updates that keep the focus, and its fit in every layout.
func _home_card() -> void:
	var trainer: TrainerService = root.get_node("Trainer")
	var profile := root.get_node("Profile")
	var kept := [trainer.backend, trainer.devices_path, trainer.remembered, profile.data, profile.nudge_path]
	var locale := TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	DirAccess.make_dir_recursive_absolute(DIR)
	var backend := FakeBackend.new()
	trainer.devices_path = DIR + "/devices.json"  # never the rider's own devices or answers
	profile.nudge_path = DIR + "/ftp_nudge.json"
	for kind in TrainerService.SLOTS:
		trainer.disconnect_kind(kind)
	trainer.remembered = {}
	trainer.attach_backend(backend)
	profile.data = profile.data.duplicate()  # in memory only
	profile.data.merge({"ftp_w": 200, "weight_kg": 72.0, "units": "metric"}, true)
	var menu := await _open_menu()
	check(_card_texts(menu._card_title) == ["2 things to check"], "a new rider: %s" % [_card_texts(menu._card_title)])
	check("Trainer" in _card_texts(menu._devices) and "Not connected" in _card_texts(menu._devices), "no trainer: %s" % [_card_texts(menu._devices)])
	check("Still the default" in _card_texts(menu._rider), "the default FTP is named")
	for i in 3:
		profile.ftp_nudge_answered(0)
	menu._fill_card()
	check(_card_texts(menu._card_title) == ["1 thing to check"] and "2.8 W/kg" in _card_texts(menu._rider), "3 answers settle the default FTP")
	profile.data.ftp_w = 245
	trainer.remembered = {"trainer": {"id": "1", "name": "KICKR"}, "hr": {"id": "2", "name": "TICKR"}}
	trainer.connect_remembered()
	menu._devices.grab_focus()
	await process_frame
	await process_frame
	check(_card_texts(menu._card_title) == ["Connecting..."], "the trainer is tried: %s" % [_card_texts(menu._card_title)])
	check("FTP 245 W · 72 kg" in _card_texts(menu._rider) and "3.4 W/kg" in _card_texts(menu._rider), "the rider's values: %s" % [_card_texts(menu._rider)])
	backend.connected.emit("1", PackedStringArray(["1826"]))
	await process_frame
	await process_frame
	check(_card_texts(menu._card_title) == ["Ready to ride"], "ready without the strap: %s" % [_card_texts(menu._card_title)])
	check(_card_texts(menu._devices).slice(0, 4) == ["KICKR", "Connected", "TICKR", "Connecting..."], "the rows: %s" % [_card_texts(menu._devices)])
	check(menu._devices.has_focus(), "the update keeps the focus")
	check("KICKR: Connected" in menu._devices.accessibility_name, "a screen reader hears it: %s" % menu._devices.accessibility_name)
	trainer.stop_search()
	backend.disconnected.emit("1")
	await process_frame
	await process_frame
	check(_card_texts(menu._card_title) == ["1 thing to check"] and "Disconnected" in _card_texts(menu._devices), "a dropped trainer counts")
	trainer.disconnect_kind("trainer")
	trainer.scan("any")
	backend.device_found.emit("3", "Assioma")
	backend.connected.emit("3", PackedStringArray(["1818"]))
	await process_frame
	await process_frame
	check(_card_texts(menu._card_title) == ["Ready to ride"], "a power meter alone is enough: %s" % [_card_texts(menu._card_title)])
	check(menu.find_child("Gears", true, false) == null, "no cassette for a power meter")
	trainer.disconnect_kind("power")
	trainer.use_simulated()
	await process_frame
	await process_frame
	check(menu.find_child("Gears", true, false) != null, "the trainer's row shows the virtual shifting cassette")
	trainer.virtual_shifting = false
	menu._fill_card()
	check(menu.find_child("Gears", true, false) == null, "no cassette with virtual shifting off")
	trainer.virtual_shifting = true
	trainer.disconnect_kind("trainer")
	trainer._reconnect.clear()  # the strap was never found; later checks use its id
	menu.free()
	var one := {"trainer": {"id": "1", "name": "KICKR CORE 9720"}}
	var five := {}
	for kind in TrainerService.SLOTS:
		five[kind] = {"id": kind, "name": "A very long Bluetooth device name 12345"}
	for size: Vector2i in [Vector2i(593, 356), Vector2i(900, 560), Vector2i(960, 600), Vector2i(1059, 700), Vector2i(1060, 700), Vector2i(1280, 720)]:
		for language in ["en", "fr"]:
			TranslationServer.set_locale(language)
			for devices in [one, five]:
				trainer.remembered = devices
				await _card_fits(size, "%s, %s, %d device(s)" % [size, language, devices.size()])
	for language in TranslationServer.get_loaded_locales():
		TranslationServer.set_locale(language)
		await _ftp_reminder(Vector2i(593, 356), language)
	TranslationServer.set_locale(locale)
	trainer.backend = kept[0]
	trainer.devices_path = kept[1]
	trainer.remembered = kept[2]
	profile.data = kept[3]
	profile.nudge_path = kept[4]
	backend.free()
	for file in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + "/" + file)


## The FTP reminder is a modal that fits the window, and showing it counts as an answer.
func _ftp_reminder(size: Vector2i, language: String) -> void:
	var profile := root.get_node("Profile")
	DirAccess.remove_absolute(profile.nudge_path)
	profile.data.ftp_w = 200
	var viewport := SubViewport.new()
	viewport.size = size
	root.add_child(viewport)
	var menu: Control = load("res://scenes/main_menu.tscn").instantiate()
	viewport.add_child(menu)
	menu._ftp_modal(2)
	for i in 30:
		await process_frame
	var modals := menu.get_children().filter(func(n): return n is UI.Modal)
	check(modals.size() == 1 and Rect2(Vector2.ZERO, size).encloses(modals[0].card.get_global_rect()), "the FTP reminder fits at %s, %s" % [size, language])
	check(modals.size() == 1 and tr("Your FTP is still the default") in _card_texts(modals[0]), "it says why, in %s" % language)
	check(not profile.ftp_nudge_due(6) and profile.ftp_nudge_due(7), "then it waits for 5 more rides")
	viewport.free()


## The card is in the window and clear of every button, the wordmark and the tagline. The bottom buttons over the small
## French menu are an older problem, so only the card is looked at.
func _card_fits(size: Vector2i, what: String) -> void:
	var viewport := SubViewport.new()
	viewport.size = size
	root.add_child(viewport)
	load("res://scenes/main_menu.gd").set("_asked", true)
	var menu: Control = load("res://scenes/main_menu.tscn").instantiate()
	viewport.add_child(menu)
	for i in 5:
		await process_frame
	var card: Rect2 = menu._card.get_global_rect()
	check(Rect2(Vector2.ZERO, size).encloses(card), "the card is in the window at %s: %s" % [what, card])
	for other in menu._menu.get_children() + menu._corner_bottom.get_children():
		check(not other.is_visible_in_tree() or not card.intersects(other.get_global_rect()), "the card clears %s at %s" % [other.get("text"), what])
	for b in [menu._devices, menu._rider]:
		check(b.size.y >= UI.MIN_TOUCH and card.encloses(b.get_global_rect()), "its buttons fit at %s: %s" % [what, b.get_global_rect()])
		for part in b.find_children("*", "Label", true, false):
			check(b.get_global_rect().grow(0.5).encloses(part.get_global_rect()), "'%s' stays in its button at %s" % [part.text, what])
	viewport.free()
