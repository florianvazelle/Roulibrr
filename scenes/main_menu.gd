extends Control
## Entry screen. On launch it starts the first-run tour (FirstRunTour) or asks who is riding when there are 2+ profiles, reports a reset profile and offers
## to recover the active profile's unfinished ride.

static var _asked := false
static var _rolled := false  # the title rolls in once per launch

var _menu: VBoxContainer
var _wordmark: HBoxContainer  # one label per letter
var _title_time := 0.0  # seconds since the title started to roll in
var _cold := 0.0  # how much BRR shivers, 0 to 1
var _title_hovered := false
var _tagline: Label
var _corner_bottom: HBoxContainer
var _hints: HBoxContainer
var _nudge: VBoxContainer  # the FTP reminder, or null
var _card: PanelContainer  # the checklist, top right
var _card_title: HBoxContainer
var _devices: Button
var _rider: Button
const DevicesScreen := preload("res://scenes/devices_screen.gd")
const STATUS_TEXT := {"connected": "Connected", "connecting": "Connecting...", "disconnected": "Disconnected", "missing": "Not connected"}
## Below this width the card would touch a centred menu, so the menu moves left.
const CENTRED_WIDTH := 1060
## The title's entrance, in seconds: each letter rolls for ROLL, the last one first, then BRR shivers until TITLE_END.
const ROLL := 0.7
const ROLL_GAP := 0.07
const SHIVER_AT := 1.35
const TITLE_END := 1.8


func _ready() -> void:
	set_process(false)  # only while the title moves
	if not _asked and not Bench.requested():  # the bench opens the ride itself
		_asked = true
		if not Profile.toured:
			FirstRunTour.step = "account"
		if FirstRunTour.step or Profile.profiles.size() > 1:
			UI.go.call_deferred(get_tree(), "profile_picker")  # the root is still adding us, so it cannot take the cover yet
			return
	_asked = true
	Audio.play_music("menu")
	UI.screen(self, "", false)
	var picture := TextureRect.new()
	picture.texture = load("res://assets/ui/home_bg.jpg")
	picture.set_anchors_preset(PRESET_FULL_RECT)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(picture)
	var vignette := TextureRect.new()  # dark edges, a clearer centre for the menu
	var fade := GradientTexture2D.new()
	fade.fill = GradientTexture2D.FILL_RADIAL
	fade.fill_from = Vector2(0.5, 0.5)
	fade.fill_to = Vector2(1.1, 1.1)
	fade.gradient = Gradient.new()
	fade.gradient.set_color(0, Color(UI.C.bg, 0.35))
	fade.gradient.set_color(1, Color(UI.C.bg, 0.9))
	vignette.texture = fade
	vignette.set_anchors_preset(PRESET_FULL_RECT)
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(vignette)
	_menu = VBoxContainer.new()
	_menu.add_theme_constant_override("separation", 10)
	add_child(_menu)
	_wordmark = UI.row(_menu, 0)
	_wordmark.size_flags_horizontal = SIZE_SHRINK_CENTER  # only the letters react to the mouse
	_wordmark.accessibility_name = "Roulibrr"
	for letter in "Roulibrr":
		var label := UI.label(_wordmark, "", "TitleLabel")
		label.text = letter
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		label.add_theme_color_override("font_shadow_color", UI.C.brand_dark)
		label.add_theme_constant_override("shadow_offset_y", 5)
		label.offset_transform_enabled = true  # a container resets position and rotation, not these
		label.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	_wordmark.mouse_entered.connect(_hover_title.bind(true))
	_wordmark.mouse_exited.connect(_hover_title.bind(false))
	_tagline = UI.label(_menu, "Indoor cycling, fully offline.", "MutedLabel")
	_tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var saved := RideHistory.list().size()
	if Profile.ftp_nudge_due(saved) and FirstRunTour.step != "ftp":
		_ftp_nudge(_menu, saved)
	UI.menu_button(_menu, "Ride", UI.go.bind(get_tree(), "free_ride"), true)
	UI.menu_button(_menu, "Workouts", UI.go.bind(get_tree(), "workouts_screen"), false, str(WorkoutLibrary.entries().size()))
	UI.menu_button(_menu, "Routes", UI.go.bind(get_tree(), "routes_screen"), false, str(RouteLibrary.list().size()))
	UI.menu_button(_menu, "History", UI.go.bind(get_tree(), "history_screen"), false, str(saved))
	UI.menu_button(_menu, "My rider", UI.go.bind(get_tree(), "my_rider"))
	_checklist()
	_corner_bottom = UI.row(self, 12)
	UI.button(_corner_bottom, "Try the demo", _demo_card)
	UI.button(_corner_bottom, "Credits", UI.go.bind(get_tree(), "credits"))
	UI.button(_corner_bottom, "User guide", OS.shell_open.bind("https://roulibrr.com/docs/"))
	var version := UI.label(_corner_bottom, "v" + str(ProjectSettings.get_setting("application/config/version", "0.1")), "MutedLabel")
	version.size_flags_vertical = SIZE_SHRINK_CENTER
	_hints = UI.row(self, 8)  # the keys, as the references show their pad buttons
	UI.keycap(_hints, "Enter")
	UI.label(_hints, "Select", "MutedLabel").size_flags_vertical = SIZE_SHRINK_CENTER
	_hints.visible = not DisplayServer.is_touchscreen_available()
	resized.connect(_fit)
	_menu.minimum_size_changed.connect(_centre_menu)
	_fit()
	if _rolled or not UI.motion_ok(self):
		_title_time = TITLE_END
	else:
		_tagline.modulate.a = 0.0
		set_process(true)
	_rolled = true
	if Graphics.install_hint_due():
		_install_hint()
	if Profile.reset_message:
		UI.modal(self, "Profile reset", Profile.reset_message).add_button("OK", "primary", Callable())
		Profile.reset_message = ""
	if Recorder.has_unfinished():
		_offer_recovery()
	if FirstRunTour.step == "ftp":
		_ftp_step(saved)


func _hover_title(on: bool) -> void:
	_title_hovered = on
	set_process(true)


## ROULIBRR rolls in like wheels, then BRR shivers, and shivers again for as long as the mouse is over the title.
func _process(delta: float) -> void:
	_title_time += minf(delta, 0.05)  # a slow first frame doesn't skip the entrance
	var shivering := _title_hovered or (_title_time > SHIVER_AT and _title_time < TITLE_END)
	_cold = move_toward(_cold, 1.0 if shivering else 0.0, delta / UI.BASE)
	var shake := _cold if UI.motion_ok(self) else 0.0  # reduce motion: BRR only turns blue
	var letters := _wordmark.get_children()
	for i in letters.size():
		var letter: Label = letters[i]
		var u := clampf((_title_time - UI.FAST - (letters.size() - 1 - i) * ROLL_GAP) / ROLL, 0.0, 1.0)
		var start := _menu.position.x + _wordmark.position.x + letter.position.x + letter.size.y  # from off the left edge
		var x := -start * pow(1.0 - u, 3.0)
		var turn := x / (letter.size.y * 0.4)  # rolls without slipping
		if i >= 5:  # BRR
			var wave := shake * sin(_title_time * TAU * 14.0 + i * 2.0)
			x += wave * letter.size.y * 0.033
			turn += wave * 0.09
			letter.self_modulate = Color.WHITE.lerp(Color(0.59, 0.86, 1.0), _cold)
		letter.offset_transform_position.x = x
		letter.offset_transform_rotation = turn
	_tagline.modulate.a = clampf((_title_time - 1.2) / UI.BASE, 0.0, 1.0)
	if _title_time >= TITLE_END and _cold == 0.0 and not _title_hovered:
		set_process(false)


## Large windows: the menu in the centre, the checklist top right, demo and credits bottom right, key hints bottom
## left. Medium windows: the menu moves left. Small windows: it also shrinks, so the corners keep their room.
func _fit() -> void:
	var compact := UI.is_compact(size)
	var gutter := 16.0 if compact else 24.0
	for letter in _wordmark.get_children():
		letter.add_theme_font_size_override("font_size", 40 if compact else 76)
	_wordmark.visible = not (compact and _nudge)  # the reminder needs its room
	_tagline.visible = not compact
	_menu.add_theme_constant_override("separation", 6 if compact else 10)
	for b in _menu.get_children():
		if b is Button:
			b.custom_minimum_size.y = UI.MIN_TOUCH if compact else 58.0
			b.add_theme_font_size_override("font_size", 22 if compact else 28)
	if _nudge:
		_nudge.get_child(0).add_theme_font_size_override("font_size", 13 if compact else 16)
		for b in _nudge.get_child(1).get_children():
			b.theme_type_variation = "HudButton" if compact else ""
			b.custom_minimum_size.x = 0.0 if compact else UI.MIN_TOUCH * 2.0
			b.add_theme_font_size_override("font_size", 14 if compact else 19)
	var width := 240.0 if compact else 400.0
	var beside := size.x < CENTRED_WIDTH
	if beside:
		_menu.set_anchors_and_offsets_preset(PRESET_CENTER_LEFT, PRESET_MODE_MINSIZE, gutter)
	else:
		_menu.set_anchors_and_offsets_preset(PRESET_CENTER, PRESET_MODE_MINSIZE)
	_menu.custom_minimum_size.x = width
	_menu.position.x = gutter + 4.0 if beside else (size.x - width) / 2.0
	_centre_menu()
	_fill_card()
	_corner_bottom.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT, PRESET_MODE_MINSIZE, gutter)
	_hints.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT, PRESET_MODE_MINSIZE, gutter)
	_hints.visible = not compact and not DisplayServer.is_touchscreen_available()


## Again when the menu's height changes: a reminder that wraps knows its own only once laid out.
func _centre_menu() -> void:
	_menu.reset_size()
	_menu.position.y = (size.y - _menu.get_combined_minimum_size().y) / 2.0


## "Your FTP is still the default" with Ramp test and Later; either answer hides it for 5 more rides.
func _ftp_nudge(parent: Control, saved: int) -> void:
	var card := UI.card(parent)
	var edge := UI.box(Color(UI.C.panel, 0.92), UI.NONE, UI.RADIUS, 11, 0.0, true)
	edge.border_color = UI.C.accent  # a yellow edge: it points at a choice, but isn't the screen's main action
	edge.border_width_left = 4
	card.get_parent().add_theme_stylebox_override("panel", edge)
	_nudge = card
	UI.label(card, "Your FTP is still the default").autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var buttons := HFlowContainer.new()  # wraps, so long languages don't widen the small menu under the checklist
	buttons.add_theme_constant_override("h_separation", 4)
	card.add_child(buttons)
	UI.button(buttons, "Ramp test (20 min)", func():
		Profile.ftp_nudge_answered(saved)
		WorkoutLibrary.select_template("ramp-test")
		UI.go(get_tree(), "free_ride"))
	UI.button(buttons, "Later", func():
		Profile.ftp_nudge_answered(saved)
		UI.fade_visible(card.get_parent(), false)
		_nudge = null
		_fit())  # also the checklist: the third answer settles the FTP


## The tour's last step: the ramp test or Later. It ends the tour, and counts as an answer to the FTP card.
func _ftp_step(saved: int) -> void:
	FirstRunTour.step = ""
	Profile.ftp_nudge_answered(saved)
	var m := UI.modal(self, "Measure your FTP", "Your FTP sets your training zones. A 20-minute ramp test measures it; you can take it later from Workouts.")
	var step := UI.label(m.body, "", "MutedLabel")
	step.text = FirstRunTour.progress("ftp")
	m.body.move_child(step, 0)
	m.add_button("Later", "normal", Callable())
	m.add_button("Ramp test (20 min)", "primary", func():
		WorkoutLibrary.select_template("ramp-test")
		UI.go(get_tree(), "free_ride"))


## Web only: how to install the app, on at most 3 launches; × hides it for good.
func _install_hint() -> void:
	Graphics.set_value("install_hint_shown", Graphics.settings.install_hint_shown + 1)
	var hint := UI.row(self, 8)
	hint.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM, PRESET_MODE_MINSIZE, 16)
	UI.label(hint, "Install Roulibrr as an app: open your browser menu and choose Install.", "MutedLabel").size_flags_vertical = SIZE_SHRINK_CENTER
	UI.square_button(hint, "×", func():
		Graphics.set_value("install_hint_shown", GraphicsService.INSTALL_HINT_LAUNCHES)
		hint.queue_free())


## The demo choice: free ride, a workout or a climb, on the simulated trainer, never saved.
func _demo_card() -> void:
	var m := UI.modal(self, "Try the demo", "15 minutes on the simulated trainer, pedalling on its own.")
	var choice := ["free"]
	var rows := {}
	var place := m.buttons.get_index()  # the choices go above the buttons
	for key in Demo.CHOICES:
		rows[key] = UI.chip(m.body, Demo.CHOICES[key], key == choice[0], func(_on):
			choice[0] = key
			for other in rows:
				rows[other].set_pressed_no_signal(other == key))
		rows[key].alignment = HORIZONTAL_ALIGNMENT_LEFT
		rows[key].focus_mode = FOCUS_ALL
		m.body.move_child(rows[key], place)
		place += 1
	m.body.move_child(UI.label(m.body, "Nothing is saved.", "MutedLabel"), place)
	m.add_button("Cancel", "normal", Callable())
	m.add_button("Start demo", "primary", func(): Demo.start(get_tree(), choice[0]))


## The checklist card: a title that says ready or how many things to check, the devices (to Devices) and the rider (to
## Profile). The buttons stay and only their content is rebuilt, so a device connecting never moves the focus.
func _checklist() -> void:
	_card = PanelContainer.new()
	var back := UI.box(Color(UI.C.panel, 0.92), UI.NONE, UI.RADIUS, 6, 0.0, true)
	back.set_content_margin_all(6)
	_card.add_theme_stylebox_override("panel", back)
	_card.grow_horizontal = GROW_DIRECTION_BEGIN  # it widens leftwards, away from the window edge
	add_child(_card)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	_card.add_child(list)
	_card_title = UI.row(list, 8)
	_devices = _card_button(list, "devices_screen")
	_rider = _card_button(list, "profile_screen")
	Trainer.devices_changed.connect(_refresh_card)
	Trainer.found_changed.connect(_refresh_card)  # also says when a search ends


func _card_button(parent: Control, scene: String) -> Button:
	var node := Button.new()
	node.theme_type_variation = "ListRow"
	node.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED  # device and rider names
	node.focus_mode = FOCUS_NONE
	node.pressed.connect(func(): UI.go(get_tree(), scene))
	UI._feedback(node)
	parent.add_child(node)
	UI._menu_focus(node)
	return node


## Once per frame: a search reports every device nearby.
func _refresh_card() -> void:
	if not get_tree().process_frame.is_connected(_fill_card):
		get_tree().process_frame.connect(_fill_card, CONNECT_ONE_SHOT)


func _fill_card() -> void:
	for holder in [_card_title, _devices, _rider]:
		for child in holder.get_children():
			child.free()
	var main := [Trainer.slot_status("trainer"), Trainer.slot_status("power")]
	var no_power: bool = "connected" not in main and "connecting" not in main
	var todo := int(no_power) + int(Profile.ftp_unchecked())
	var ready := todo == 0 and "connected" in main
	var title := "Ready to ride" if ready else "Connecting..."
	if todo > 0:
		title = tr("1 thing to check") if todo == 1 else tr("%d things to check") % todo
	var tint: Color = UI.C.ok if ready else UI.C.warn if todo > 0 else UI.C.muted
	_card_title.add_spacer(false).custom_minimum_size.x = 4  # in line with the rows below
	_card_title.get_child(0).size_flags_horizontal = SIZE_FILL
	if ready or todo > 0:
		UI.icon(_card_title, "check" if ready else "alert", tint, 18)
	var heading := UI.section(_card_title, title)
	heading.add_theme_color_override("font_color", tint)
	heading.add_theme_font_size_override("font_size", 18)
	_fill_devices(no_power)
	_fill_rider()
	_card.custom_minimum_size.x = 290.0
	_card.reset_size()
	_card.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT, PRESET_MODE_MINSIZE, 16 if UI.is_compact(size) else 24)


## A row for each device in use or used before; "Trainer, Not connected" when there is nothing to ride on yet.
func _fill_devices(no_power: bool) -> void:
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 0)
	var kinds := DevicesScreen.SLOTS.map(func(slot): return slot[0]).filter(func(kind):
		return Trainer.device(kind) != null or Trainer.remembered.has(kind))
	if "trainer" not in kinds and "power" not in kinds:
		kinds.push_front("trainer")
	_devices.add_child(rows)
	var spoken := PackedStringArray()
	for kind in kinds:
		var device = Trainer.device(kind)
		var status := Trainer.slot_status(kind)
		var words := tr(STATUS_TEXT[status])
		var device_name := tr(device.display_name if device else Trainer.remembered.get(kind, {}).get("name", "Trainer"))
		var tint: Color = UI.C.ok if status == "connected" else UI.C.warn if no_power and kind in ["trainer", "power"] else UI.C.muted
		var line := UI.row(rows, 8)
		line.custom_minimum_size.y = 26
		UI.icon(line, DevicesScreen.KIND_ICON[kind], tint, 18)
		var name_label := _card_label(line, device_name, 14)
		name_label.size_flags_horizontal = SIZE_EXPAND_FILL
		name_label.clip_text = true
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var said := "%s: %s" % [device_name, words]
		if kind == "trainer" and status == "connected" and Trainer.virtual_shifting and Trainer.controllable():
			UI.icon(line, "gears", tint, 18).name = "Gears"
			said += ", " + tr("Virtual shifting")
		_card_label(line, words, 12, tint)
		spoken.append(said)
	_fit_button(_devices, rows, 12.0)
	_devices.tooltip_text = "\n".join(spoken)
	_devices.accessibility_name = "%s. %s" % [tr("Devices"), ". ".join(spoken)]


## The rider's tile, FTP and weight, then W/kg or that the FTP is still the default.
func _fill_rider() -> void:
	var line := UI.row(_rider, 10)
	var index := Profile.profiles.map(func(p): return p.id).find(Profile.active_id)
	var tile := UI.avatar(line, Profile.active_name(), func(): pass, UI.RIDER_COLOURS[Profile.colour_of(index) % UI.RIDER_COLOURS.size()])
	tile.mouse_filter = MOUSE_FILTER_IGNORE  # the button around it takes the press
	tile.focus_mode = FOCUS_NONE
	tile.get_parent().mouse_filter = MOUSE_FILTER_IGNORE
	var p := Progress.current()
	UI.tile_streak(tile, p.streak, 26)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(words)
	var weight: float = Profile.data.weight_kg
	var values := "%s W · %.0f %s" % [tr("FTP %d") % Profile.data.ftp_w, Profile.weight_to_display(weight), Profile.weight_unit()]
	var unchecked := Profile.ftp_unchecked()
	var detail := tr("Still the default") if unchecked else "%.1f W/kg" % (Profile.data.ftp_w / weight)
	_card_label(words, values, 14)
	_card_label(words, detail, 12, UI.C.warn if unchecked else UI.C.muted)
	_fit_button(_rider, line, 8.0, 4.0)
	_rider.tooltip_text = Profile.active_name()
	_rider.accessibility_name = "%s, %s. %s, %s" % [tr("Profile"), Profile.active_name(), values, detail]
	if p.streak:
		_rider.tooltip_text += "\n" + Progress.streak_line(p)
		_rider.accessibility_name += ". " + Progress.streak_line(p)


func _card_label(parent: Control, text: String, font_size: int, tint: Color = UI.C.text) -> Label:
	var node := UI.label(parent, "")
	node.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED  # translated already, or a name
	node.text = text
	node.add_theme_font_override("font", UI.font(UI.TEXT_BOLD_FONT))
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", tint)
	node.size_flags_vertical = SIZE_SHRINK_CENTER
	return node


## A Button doesn't grow with its children, so it takes its content's height; › sits at its right end.
func _fit_button(button: Button, content: Control, margin_y: float, left := 12.0) -> void:
	content.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	content.offset_left = left
	content.offset_right = -30
	content.offset_top = margin_y / 2.0
	content.offset_bottom = -margin_y / 2.0
	content.mouse_filter = MOUSE_FILTER_IGNORE
	button.custom_minimum_size.y = maxf(UI.MIN_TOUCH, content.get_combined_minimum_size().y + margin_y)
	var chevron := _card_label(button, "›", 19)
	chevron.set_anchors_and_offsets_preset(PRESET_CENTER_RIGHT, PRESET_MODE_MINSIZE, 12)


func _offer_recovery() -> void:
	var ride := Recorder.recover()
	if ride.is_empty():
		UI.modal(self, "Unfinished ride", "An unfinished ride was found but it can't be read, so it was discarded.") \
			.add_button("OK", "primary", Callable())
		Recorder.discard_current()
		return
	# Closing without choosing (Esc) keeps the file, so it is offered again next launch.
	var m := UI.modal(self, "Unfinished ride", tr("An unfinished ride of about %d min was found.") % roundi(ride.summary.moving_time / 60.0))
	m.add_button("Discard", "danger", Recorder.discard_current)
	m.add_button("Save", "normal", func():
		var err := RideHistory.save(ride)
		if err == OK:
			Recorder.discard_current()
		else:
			push_error("Cannot save recovered ride: %s" % error_string(err)))
	m.add_button("Continue", "primary", _continue.bind(ride))


## Back to the ride screen in the same place: same workout position, route and distance, paused until the rider pedals.
func _continue(ride: Dictionary) -> void:
	var workout: Dictionary = ride.get("workout", {})
	WorkoutLibrary.selected = {"name": workout.name, "template": workout.get("template", ""), "segments": workout.segments} if workout else {}
	RouteLibrary.selected_id = ride.get("route_id", "")
	RouteLibrary.selected = RouteLibrary.load_route(RouteLibrary.selected_id) if RouteLibrary.selected_id else null
	Recorder.continue_ride(ride)
	UI.go(get_tree(), "free_ride")
