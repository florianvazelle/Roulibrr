extends SceneTree
## Headless check that the ride HUD fits small windows: godot --headless -s tests/hud_fit_check.gd
## Separate from run_tests.gd because the HUD needs the autoloads and a few frames, which tests in _init don't get.
## Builds the HUD in a SubViewport per demo ride and size, and exits non-zero on any problem.

## Logical sizes: a real 800×480 window (shown at the 1.35 small-window scale) and the base size.
const SIZES := [Vector2i(593, 356), Vector2i(1280, 720)]

var failures := 0


func _initialize() -> void:
	await process_frame
	RiderDefaults.use(root)
	root.get_node("Graphics").settings.fps_counter = true  # it must never cost the HUD room
	TranslationServer.set_locale("en")  # the rider's saved language would change every width measured here
	var recorder: RideRecorder = root.get_node("Recorder")
	recorder.current_path = "user://tests/hud_fit/current.jsonl"  # never touch the rider's own ride files
	DirAccess.make_dir_recursive_absolute("user://tests/hud_fit")
	RideHistory.dir = "user://tests/hud_fit"
	for choice in ["workout", "free", "climb"]:
		for size in SIZES:
			await _check(choice, size)
	await _check_heart_rate()
	await _check_controller()
	Demo.active = false
	print("%d failure(s)" % failures)
	quit(1 if failures else 0)


func _check(choice: String, size: Vector2i) -> void:
	var trainer: TrainerService = root.get_node("Trainer")
	Demo.prepare(choice, trainer)
	Demo.active = false  # the demo would finish the ride after a few seconds
	trainer.trainer.effort = 0  # first check the waiting state, then the ride
	trainer.trainer._update()
	var viewport := SubViewport.new()
	viewport.size = size
	root.add_child(viewport)
	var hud: Control = load("res://scenes/ride_screen.tscn").instantiate()
	viewport.add_child(hud)
	if choice == "climb":
		hud.show_ghost(HudFormat.ghost_line(-3599.0))  # the widest gap to the best ride, all through the checks
	for i in 10:
		await process_frame
	_measure(hud, "%s at %dx%d, waiting" % [choice, size.x, size.y], size)
	var back_gap: float = hud._back.get_global_rect().position.x - hud._controls_stack.get_global_rect().position.x
	if absf(back_gap) > 0.5:
		_fail("%s at %dx%d, waiting: Back starts %d px into the controls card" % [choice, size.x, size.y, back_gap])
	if UI.is_compact(size):
		await _check_more(hud, "%s at %dx%d, waiting, More" % [choice, size.x, size.y], size)
	trainer.trainer.effort = 140
	trainer.trainer._update()
	for i in 10:
		await process_frame
	_measure(hud, "%s at %dx%d, riding" % [choice, size.x, size.y], size)
	hud.update_grade(-12.5, 2112.0, 1126.0)  # the widest readout: two digits, four-digit altitude and climbed
	for i in 3:
		await process_frame
	_check_grade(hud, choice, "%s at %dx%d, grade" % [choice, size.x, size.y], size)
	if not UI.is_compact(size):
		_check_large(hud, "%s at %dx%d, riding" % [choice, size.x, size.y], size)
	for i in 10:  # a heart rate strap adds a cell to the metrics bar
		trainer.trainer.values["hr"] = 152
		await process_frame
	_measure(hud, "%s at %dx%d, with heart rate" % [choice, size.x, size.y], size)
	if choice == "workout":  # ERG off: the gear card beside Skip and +1 min
		hud._erg.button_pressed = false
		await create_timer(1.2).timeout
		if not hud._ladder.visible:
			_fail("workout at %dx%d: ERG off shows the gear" % [size.x, size.y])
		_measure(hud, "workout at %dx%d, ERG off" % [size.x, size.y], size)
		hud._erg.button_pressed = true
	else:  # ERG at its widest target
		hud._erg.button_pressed = true
		trainer.erg_watts = 1000
		for i in 5:
			await process_frame
		if not hud._power_target.is_visible_in_tree() or hud._power_target.text != "/ 1000 W":
			_fail("%s at %dx%d: the ERG target shows by the power" % [choice, size.x, size.y])
		_measure(hud, "%s at %dx%d, ERG on" % [choice, size.x, size.y], size)
		if UI.is_compact(size):
			await _check_more(hud, "%s at %dx%d, ERG on, More" % [choice, size.x, size.y], size)
		hud._erg.button_pressed = false
	hud._debug_label.get_parent().visible = true  # the F3 debug view
	for i in 5:
		await process_frame
	_measure(hud, "%s at %dx%d, debug view" % [choice, size.x, size.y], size)
	hud._debug_label.get_parent().visible = false
	if not UI.is_compact(size):
		_check_large(hud, "%s at %dx%d, with heart rate" % [choice, size.x, size.y], size)
		await _check_resize(hud, viewport, "%s from %dx%d" % [choice, size.x, size.y], size)
		if choice == "workout":
			await _check_hiding(hud, "%s at %dx%d" % [choice, size.x, size.y])
	if choice == "climb":
		await _check_climb(hud, size)
		await _check_cards(hud, size)
	if choice == "free":
		await _check_keys(hud, size)
	var recorder: RideRecorder = root.get_node("Recorder")
	var settings: Control = hud.open_settings()  # sound and graphics over the ride: it pauses, and fits
	await create_timer(UI.SLOW + 0.1).timeout  # it opens slightly scaled down
	if recorder.state != RideRecorder.State.PAUSED:
		_fail("%s: settings pause the ride" % choice)
	for problem in LayoutCheck.problems(settings, Rect2(Vector2.ZERO, size)):
		_fail("%s at %dx%d, settings: %s" % [choice, size.x, size.y, problem])
	settings.close()
	await create_timer(0.4).timeout
	if recorder.state != RideRecorder.State.RECORDING:
		_fail("%s: closing settings resumes the ride" % choice)
	viewport.free()
	if recorder.state != RideRecorder.State.IDLE:
		recorder.finish()
	recorder.discard_current()


## Every 16:9 window is 1152x648 logical: with heart rate and the widest numbers, the HUD fits in every language.
func _check_heart_rate() -> void:
	var trainer: TrainerService = root.get_node("Trainer")
	var recorder: RideRecorder = root.get_node("Recorder")
	var size := Vector2i(1152, 648)
	for choice in ["workout", "climb"]:
		for lang in ["en", "fr", "de", "es", "it", "pt", "nl"]:
			TranslationServer.set_locale(lang)
			Demo.prepare(choice, trainer)
			Demo.active = false
			trainer.trainer.effort = 140
			trainer.trainer._update()
			var viewport := SubViewport.new()
			viewport.size = size
			root.add_child(viewport)
			var hud: Control = load("res://scenes/ride_screen.tscn").instantiate()
			viewport.add_child(hud)
			if choice == "climb":
				hud.show_ghost(HudFormat.ghost_line(-3599.0))
			for strap in [false, true]:
				hud.set_process(true)
				for i in 10:
					if strap:
						trainer.trainer.values["hr"] = 188
					await process_frame
				hud.set_process(false)  # keep the numbers set here
				hud._power.set_value("999")
				hud._power_target.text = "/ 350 W"
				hud._power_target.visible = true
				hud._power.unit.visible = false
				hud._time.set_value("1:59:59")
				hud._distance.set_value("100.0")
				for i in 3:
					await process_frame
				if hud._hr.value.is_visible_in_tree() != strap:
					_fail("%s, %s: heart rate shows only with a strap" % [choice, lang])
				_measure(hud, "%s at 1152x648, %s, strap %s" % [choice, lang, strap], size)
			hud.set_process(true)
			if choice == "climb":
				await _check_cards(hud, size, [lang])
			viewport.free()
			if recorder.state != RideRecorder.State.IDLE:
				recorder.finish()
			recorder.discard_current()
	TranslationServer.set_locale("en")


## Small windows: the "More" card holds the ERG switch and stays inside the window with its Close button.
func _check_more(hud: Control, name: String, size: Vector2i) -> void:
	hud._toggle_more()
	for i in 5:
		await process_frame
	var more: Control = hud._more_card.get_parent()
	for problem in LayoutCheck.problems(more, Rect2(Vector2.ZERO, size)):
		_fail("%s: %s" % [name, problem])
	if not hud._erg.is_visible_in_tree() or not Rect2(Vector2.ZERO, size).encloses(more.get_global_rect()):
		_fail("%s: the card holds the ERG switch and fits, got %s" % [name, more.get_global_rect()])
	hud._toggle_more()


## Large windows: the ride controls top left, the metrics card centred with the banner in it, Camera, Settings
## and ? top right, and the trainer card bottom right.
func _check_large(hud: Control, name: String, size: Vector2i) -> void:
	var metrics: Control = hud._top.get_child(1)
	if hud._top.get_child_count() != 3 or not metrics is PanelContainer:
		_fail("%s: the top row holds the metrics card between its two sides" % name)
	var off: float = metrics.get_global_rect().get_center().x - size.x / 2.0
	if absf(off) > 2.0:
		_fail("%s: the metrics card is %.1f px off centre" % [name, off])
	if hud._controls_holder.get_parent() != hud._top.get_child(0) or hud._view_holder.get_parent() != hud._top.get_child(2):
		_fail("%s: the controls sit top left, Camera, Settings and ? top right" % name)
	if not metrics.is_ancestor_of(hud._banner_panel):
		_fail("%s: the banner sits in the metrics card" % name)
	if hud._trainer_stack.get_parent() != hud._trainer_holder or hud._trainer_holder.get_parent() != hud._bottom_row:
		_fail("%s: the trainer card sits bottom right" % name)
	var trainer: TrainerService = root.get_node("Trainer")
	var kept = trainer.trainer
	trainer.trainer = null  # read the status line without a trainer, then put it back before the next frame
	hud._update_buttons()
	if hud._trainer_name.text != tr("Not connected") and not hud._trainer_name.text.ends_with(tr("Not connected")):
		_fail("%s: with no trainer the status line says Not connected, got \"%s\"" % [name, hud._trainer_name.text])
	trainer.trainer = kept
	hud._update_buttons()


## Small and back: the layout moves both ways and fits each time.
func _check_resize(hud: Control, viewport: SubViewport, name: String, size: Vector2i) -> void:
	for step in [SIZES[0], size]:
		viewport.size = step
		for i in 5:
			await process_frame
		_measure(hud, "%s to %dx%d" % [name, step.x, step.y], step)
	_check_large(hud, "%s and back" % name, size)


## While recording the whole action card fades after 4 s idle and the lap card keeps its place; paused, it stays.
func _check_hiding(hud: Control, name: String) -> void:
	var lap: Vector2 = hud._lap_label.get_global_rect().position
	await create_timer(hud.HIDE_AFTER_S + 0.6).timeout
	if hud._controls_holder.get_child(0).visible:
		_fail("%s: the action card hides after 4 s without input" % name)
	if hud._lap_label.get_global_rect().position != lap:
		_fail("%s: the lap card moved when the controls hid" % name)
	hud._toggle_pause()
	for i in 5:
		await process_frame
	if not hud._controls_holder.get_child(0).visible:
		_fail("%s: paused, the action card shows" % name)
	hud._toggle_pause()


## On a climb the route banner shows it, in place of the route text and profile. Small windows show it as the only
## card in the middle; large ones keep the middle clear, with the banner in the metrics card.
func _check_climb(hud: Control, size: Vector2i) -> void:
	var name := "climb at %dx%d, on the climb" % [size.x, size.y]
	var climb: Dictionary = RouteLibrary.selected.climbs()[0]
	var at: float = climb.start + 100.0
	hud.show_climb(climb, at, 60)
	hud.update_route("Route progress", at)  # the world calls both every frame, in this order or the other
	for i in 10:
		await process_frame
	_measure(hud, name, size)
	if hud._banner.text == "Route progress" or not hud._climb_profile.visible or hud._route_profile.visible:
		_fail("%s: the banner shows the climb, got \"%s\"" % [name, hud._banner.text])
	var top: float = hud._top.get_global_rect().end.y
	var bottom: float = hud._bottom_row.get_global_rect().position.y
	var cards := 0
	for panel in hud._page.find_children("*", "PanelContainer", true, false):
		var rect: Rect2 = panel.get_global_rect()
		if panel.is_visible_in_tree() and rect.position.y >= top and rect.end.y <= bottom:
			cards += 1
	var want := 1 if UI.is_compact(size) else 0
	if cards != want:
		_fail("%s: %d cards in the middle, want %d" % [name, cards, want])
	hud.show_climb({}, climb.end + 10.0, 0)
	hud.update_route("Route progress", climb.end + 10.0)
	if hud._banner.text != "Route progress" or hud._climb_profile.visible or not hud._route_profile.visible:
		_fail("%s: over the top the banner shows the route again, got \"%s\"" % [name, hud._banner.text])


## The summit and sprint cards come and go without moving the bottom cards, inside the window and clear of the
## metrics and the bottom. In small windows a card takes the banner's place, and a prompt takes it back.
func _check_cards(hud: Control, size: Vector2i, langs := ["en", "fr", "de", "es", "it", "pt", "nl"]) -> void:
	var climb: Dictionary = RouteLibrary.selected.climbs()[0]
	var window := Rect2(Vector2.ZERO, size)
	var locale := TranslationServer.get_locale()
	for lang in langs:
		TranslationServer.set_locale(lang)
		hud.show_climb(climb, climb.start + 100.0, 60)  # the tallest banner
		await create_timer(0.3).timeout
		var before: Rect2 = hud._bottom.get_global_rect()
		for state in ["summit and next sprint", "sprint", "result"]:
			var name := "%s at %dx%d, %s" % [state, size.x, size.y, lang]
			if state == "summit and next sprint":
				hud.show_summit(4354, 4354, true)
				hud.show_sprint(HudFormat.sprint_line(500, 480.0, 980.0, 0, 0.0))
			elif state == "sprint":
				UI.fade_visible(hud._summit_card.get_parent(), false)
				hud.show_sprint(HudFormat.sprint_line(500, 0.0, 480.0, 71, -112.0))
			else:
				hud.show_sprint("")
				hud.show_sprint_result(HudFormat.sprint_result(71, 1010, 1420, -10.8, 71, true))
			await create_timer(0.3).timeout
			_measure(hud, name, size)
			if not hud._bottom.get_global_rect().is_equal_approx(before):
				_fail("%s: the bottom moved from %s to %s" % [name, before, hud._bottom.get_global_rect()])
			var cards: Array = hud._cards.get_child(0).get_children().filter(func(c): return c.is_visible_in_tree())
			if cards.size() != (2 if state == "summit and next sprint" else 1):
				_fail("%s: %d cards show" % [name, cards.size()])
			for card in cards:
				var rect: Rect2 = card.get_global_rect()
				if not window.encloses(rect) or rect.intersects(hud._top.get_child(1).get_global_rect()):
					_fail("%s: the card is at %s" % [name, rect])
				for panel in hud._bottom.find_children("*", "PanelContainer", true, false):
					if panel.is_visible_in_tree() and panel.get_global_rect().intersects(rect):
						_fail("%s: the card %s covers %s" % [name, rect, panel.get_global_rect()])
			if UI.is_compact(size) and hud._banner_row.modulate.a != 0.0:
				_fail("%s: the banner shows under the card" % name)
		var recorder: RideRecorder = root.get_node("Recorder")
		hud._toggle_pause()
		recorder.auto_paused = true  # the pause that has a prompt
		await process_frame
		await process_frame
		if UI.is_compact(size) and (hud._cards.visible or hud._banner_row.modulate.a != 1.0):
			_fail("paused at %dx%d: the prompt takes the card's place" % [size.x, size.y])
		recorder.resume()
		UI.fade_visible(hud._sprint_result_card.get_parent(), false)
		await create_timer(0.3).timeout
	hud.show_climb({}, climb.end + 10.0, 0)
	TranslationServer.set_locale(locale)


## The key list fits in every language, and shows a Zwift controller's buttons only while one is connected.
func _check_keys(hud: Control, size: Vector2i) -> void:
	var trainer: TrainerService = root.get_node("Trainer")
	var kept := trainer.controller
	var locale := TranslationServer.get_locale()
	var backend := BleBackend.new()
	var zwift := ZwiftController.new(backend, "9", "Zwift Ride", PackedStringArray(["fc82"]))
	for connected in [false, true]:
		trainer.controller = zwift if connected else null
		for lang in ["en", "fr", "de", "es", "it", "pt", "nl"]:
			TranslationServer.set_locale(lang)
			hud._toggle_keys()
			for i in 3:
				await process_frame
			var name := "key list at %dx%d, %s, controller %s" % [size.x, size.y, lang, connected]
			for problem in LayoutCheck.problems(hud._keys_card, Rect2(Vector2.ZERO, size)):
				_fail("%s: %s" % [name, problem])
			if not Rect2(Vector2.ZERO, size).encloses(hud._keys_card.get_global_rect()):
				_fail("%s: outside the window, %s" % [name, hud._keys_card.get_global_rect()])
			if hud._key_buttons.size() != 3 or hud._key_buttons.any(func(g): return g.is_visible_in_tree() != connected):
				_fail("%s: 3 rows show buttons only with a controller" % name)
			hud._toggle_keys()
	var pause: Array = hud._key_buttons[0].get_children()
	if pause.size() != 2 or _cap_text(pause[1]) != "A":
		_fail("the pause row shows A only")
	zwift.on_disconnected()
	hud._toggle_keys()
	if hud._key_buttons.any(func(g): return g.visible):
		_fail("a controller that dropped shows no buttons")
	hud._toggle_keys()
	var play := ZwiftController.new(backend, "7", "Zwift Play", PackedStringArray(["0001"]))
	play.on_notified("0002", PackedByteArray([0x07, 0x08, 0x01]))  # the left half
	trainer.controller = play
	hud._toggle_keys()
	if hud._key_buttons.map(func(g): return _cap_text(g.get_child(1)) if g.visible else "") != ["chevron", "", "chevron"]:
		_fail("a left Play shows arrows for pause and camera, and no lap button")
	hud._toggle_keys()
	trainer.controller = BleDevice.new(backend, "8", "OpenBikeControl", PackedStringArray(["f680"]))
	hud._toggle_keys()
	if hud._key_buttons.any(func(g): return g.visible):
		_fail("an OpenBikeControl controller shows no Zwift buttons")
	hud._toggle_keys()
	TranslationServer.set_locale(locale)
	trainer.controller = kept
	backend.free()


## The grade readout sits in the lap card on free and route rides, never in the banner, and workouts have none.
func _check_grade(hud: Control, choice: String, name: String, size: Vector2i) -> void:
	if choice == "workout":
		if hud._grade != null:
			_fail("%s: a workout shows no grade readout" % name)
		return
	if hud._grade == null or not hud._grade.is_visible_in_tree():
		_fail("%s: the lap card shows the grade readout" % name)
		return
	if hud._grade.get_parent() != hud._lap_label.get_parent() or hud._banner_panel.is_ancestor_of(hud._grade):
		_fail("%s: the readout is in the lap card, not the banner" % name)
	if not Rect2(Vector2.ZERO, size).encloses(hud._grade.get_global_rect()):
		_fail("%s: the readout lies inside the window, got %s" % [name, hud._grade.get_global_rect()])
	_measure(hud, name, size)


## What a controller cap shows: "A", "Hold A", or an arrow's icon name.
func _cap_text(cap: Control) -> String:
	var parts := []
	for node in cap.get_child(0).get_children():
		parts.append(node.text if node is Label else node.texture.resource_path.get_file().get_basename())
	return " ".join(parts)


## A Zwift Ride's buttons show on the controls without moving them, and stay while riding: on the controls in large
## windows, in the legend in small ones. A Click and an OpenBikeControl device show none.
func _check_controller() -> void:
	var trainer: TrainerService = root.get_node("Trainer")
	var recorder: RideRecorder = root.get_node("Recorder")
	var backend := BleBackend.new()
	for size in [Vector2i(593, 356), Vector2i(1152, 648), Vector2i(1280, 720)]:
		for choice in ["workout", "free", "climb"]:
			for lang in ["en", "fr", "de", "es", "it", "pt", "nl"]:
				TranslationServer.set_locale(lang)
				Demo.prepare(choice, trainer)
				Demo.active = false
				trainer.trainer.effort = 140
				trainer.trainer._update()
				trainer.controller = null
				var viewport := SubViewport.new()
				viewport.size = size
				root.add_child(viewport)
				var hud: Control = load("res://scenes/ride_screen.tscn").instantiate()
				viewport.add_child(hud)
				if choice == "climb":
					hud.show_ghost(HudFormat.ghost_line(-3599.0))
				for i in 10:
					await process_frame
				var name := "%s at %dx%d, %s, controller" % [choice, size.x, size.y, lang]
				var buttons := hud.find_children("*", "Button", true, false)
				var before := buttons.map(func(b): return b.size)
				trainer.controller = ZwiftController.new(backend, "9", "Zwift Ride", PackedStringArray(["fc82"]))
				for i in 3:
					await process_frame
				if buttons.map(func(b): return b.size) != before:
					_fail("%s: the caps change a button's size" % name)
				_measure(hud, name, size)
				for cap in hud._caps:
					if cap.is_visible_in_tree() and not Rect2(Vector2.ZERO, size).encloses(cap.get_global_rect()):
						_fail("%s: a cap is outside the window, %s" % [name, cap.get_global_rect()])
				if lang == "en":
					var on := {}
					for cap in hud._caps:
						on[cap.get_parent()] = _cap_text(cap)
					var want := {hud._pause: "A", hud._lap: "Z", hud._finish: "Hold A", hud._camera: "chevron", hud._erg: "Y"}
					if choice == "workout":
						want.merge({hud._skip_block: "Hold chevron", hud._more_time: "B"})
					var pair: Array = hud._effort_steps if RideKeys.target(trainer, choice == "workout") == "effort" else hud._pair_steps
					want.merge({pair[0]: "chevron-up", pair[1]: "chevron-down"})
					if on != want:
						_fail("%s: shows %s, want %s" % [name, on.values(), want.values()])
				if choice == "climb":  # the tallest banner
					var climb: Dictionary = RouteLibrary.selected.climbs()[0]
					hud.show_climb(climb, climb.start + 100.0, 60)
				hud._idle_s = hud.HIDE_AFTER_S
				await create_timer(0.3).timeout
				var legend: Control = hud._legend_card()
				if UI.is_compact(size):
					_check_legend(hud, name, size)
					hud._reveal()
					for i in 2:
						await process_frame
					if legend.visible:
						_fail("%s: the legend goes when the controls show" % name)
				elif hud._controls_hidden or legend.visible:
					_fail("%s: the controls stay and there is no legend" % name)
				if lang == "en":
					trainer.controller.on_disconnected()
					await process_frame
					await process_frame
					if not hud._caps.is_empty():
						_fail("%s: a controller that dropped shows nothing" % name)
					for other in [ZwiftController.new(backend, "8", "Zwift Click", PackedStringArray(["0001"])), BleDevice.new(backend, "7", "OBC", PackedStringArray(["f680"]))]:
						trainer.controller = other
						hud._idle_s = hud.HIDE_AFTER_S
						await create_timer(0.3).timeout
						if not hud._caps.is_empty() or not hud._controls_hidden or legend.visible:
							_fail("%s: %s shows no buttons and the controls fade" % [name, other.display_name])
						hud._reveal()
				trainer.controller = null
				viewport.free()
				if recorder.state != RideRecorder.State.IDLE:
					recorder.finish()
				recorder.discard_current()
	TranslationServer.set_locale("en")
	backend.free()


## One line, inside the window, clear of every other card.
func _check_legend(hud: Control, name: String, size: Vector2i) -> void:
	var legend: Control = hud._legend_card()
	var rect := legend.get_global_rect()
	if not legend.is_visible_in_tree() or not Rect2(Vector2.ZERO, size).encloses(rect):
		_fail("%s: the legend shows inside the window, %s" % [name, rect])
	for panel in hud._page.find_children("*", "PanelContainer", true, false) + hud._bottom.find_children("*", "PanelContainer", true, false):
		if panel.is_visible_in_tree() and panel.get_global_rect().intersects(rect):
			_fail("%s: the legend covers a card, %s over %s" % [name, rect, panel.get_global_rect()])


func _measure(hud: Control, name: String, size: Vector2i) -> void:
	for problem in LayoutCheck.problems(hud, Rect2(Vector2.ZERO, size)):
		_fail("%s: %s" % [name, problem])
	var page: Control = hud.get_child(0)
	var top := page.get_combined_minimum_size()
	var low: Vector2 = hud._bottom.get_combined_minimum_size()
	var need := Vector2(maxf(top.x, low.x), top.y + low.y) + Vector2(32, 32)  # two layers that never meet, 16 px margins
	if not Rect2(Vector2.ZERO, size).grow(-15.5).encloses(hud._bottom.get_global_rect()):
		_fail("%s: the bottom is outside the window, %s" % [name, hud._bottom.get_global_rect()])
	if need.x > size.x + 0.5 or need.y > size.y + 0.5:
		_fail("%s: the HUD needs %dx%d" % [name, need.x, need.y])
	if hud._fps.visible and hud._fps.get_global_rect().end.y > page.get_global_rect().position.y + 0.5:
		_fail("%s: the FPS counter leaves the top margin, %s" % [name, hud._fps.get_global_rect()])


func _fail(text: String) -> void:
	failures += 1
	printerr("FAIL " + text)
