extends Control
## Edits the active profile under three tabs in the title band, with no card around them: the rider (name, values, units,
## language, Delete), sound, and graphics and display. Each field is checked and saved when the user leaves it or
## presses Enter, so Done only leaves.

const FIELDS := ["weight_kg", "ftp_w", "max_hr"]
const UNITS := {"ftp_w": "W", "max_hr": "bpm"}  # the weights take the rider's unit, see _refresh
const MEDAL_WIDTH := 100  # one place on the shelf, and the flame's

var _inputs := {}
var _error: Label


func _ready() -> void:
	var box := UI.screen(self, "Profile")
	var band: HBoxContainer = box.get_child(0).get_child(0)
	var heading: Label = band.get_child(0)
	heading.size_flags_horizontal = SIZE_FILL  # the tabs follow the title
	heading.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	heading.clip_text = false
	var area := UI.scroll(box, 6)
	var center := CenterContainer.new()
	center.size_flags_horizontal = SIZE_EXPAND_FILL
	area.add_child(center)
	var card := VBoxContainer.new()  # no card: the tab already names what is under it
	center.add_child(card)
	card.custom_minimum_size.x = minf(660.0, get_viewport().get_visible_rect().size.x - 64.0)
	var tabs := {"rider": VBoxContainer.new(), "progress": VBoxContainer.new(), "sound": VBoxContainer.new(),
		"graphics": VBoxContainer.new()}
	for key in tabs:
		tabs[key].add_theme_constant_override("separation", 10)
		tabs[key].visible = key == "rider"
		card.add_child(tabs[key])
	UI.band_tabs(band, [["rider", "Rider"], ["progress", "Progress"], ["sound", "Sound"], ["graphics", "Graphics"]], "rider", func(key):
		for other in tabs:
			tabs[other].visible = other == key)
	_rider_card(tabs.rider)
	_progress_card(tabs.progress)
	sound_card(tabs.sound, false)
	_graphics_card(tabs.graphics, false)
	var leave := UI.go.bind(get_tree(), "main_menu")
	UI.footer(box, leave, "Done", leave)
	_refresh()


## Level, streak with route and month medals, this month's mission and achievements (secret ones as "?" until earned).
func _progress_card(list: VBoxContainer) -> void:
	var p := Progress.current()
	var level := UI.setting_block(list)
	var title := UI.section(level, "")
	title.text = tr("Level %d") % p.level
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 8
	bar.max_value = 1.0
	bar.step = 0.0
	bar.value = 1.0 if p.next_xp < 0 else float(p.xp - p.level_xp) / (p.next_xp - p.level_xp)
	bar.add_theme_stylebox_override("background", UI.box(UI.C.panel, UI.NONE, 4, 0))
	bar.add_theme_stylebox_override("fill", UI.box(UI.C.accent, UI.NONE, 4, 0))
	level.add_child(bar)
	var xp := UI.label(level, "", "MutedLabel")
	xp.text = tr("%d XP · top level") % p.xp if p.next_xp < 0 else tr("%d XP · %d to level %d") % [p.xp, p.next_xp - p.xp, p.level + 1]
	if not p.streak:
		UI.label(level, "").text = Progress.streak_line(p)
	var won := UI.row(level, 16)
	if p.streak:
		var streak := VBoxContainer.new()
		won.add_child(streak)
		UI.streak_flame(streak, p.streak, 64).size_flags_horizontal = SIZE_SHRINK_CENTER
		if p.best_streak > p.streak:
			_small(streak, tr("Best streak: %d weeks") % p.best_streak, "MutedLabel").custom_minimum_size.x = MEDAL_WIDTH
	var shelf := UI.side_scroll(won)
	for ym in p.missions:
		_shelf_tile(shelf, "%s %d" % [tr(Progress.MONTHS[ym[1] - 1]), ym[0]], UI.month_medal.bind(ym[0], ym[1], 64))
	for id in p.badges:
		_shelf_tile(shelf, p.badges[id], UI.route_medal.bind(id, 64))
	if p.missions.is_empty() and p.badges.is_empty():
		UI.label(level, "Finish a route or all of a month's missions to earn its medal.", "MutedLabel").autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var mission := UI.setting_block(list)
	var heading := UI.section(mission, "")
	heading.text = tr("%s mission") % tr(Progress.MONTHS[p.mission.month - 1])
	if p.mission.catch_up and not p.mission.done:
		UI.label(mission, "Catch-up week: every stage is still open until the end of the month.", "MutedLabel") \
			.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var today: int = Progress.local(int(Time.get_unix_time_from_system()), Time.get_time_zone_from_system().bias).day
	for k in 3:
		var stage: Dictionary = p.mission.stages[k]
		var state := tr("Done") if stage.done else (tr("Opens on day %d") % stage.opens if today < stage.opens
			else Missions.progress_text(stage))
		_progress_row(mission, tr("Stage %d: %s") % [k + 1, tr(stage.text)], state, stage.done)
	var achievements := UI.setting_block(list)
	var top := UI.row(achievements, 10)
	UI.section(top, "Achievements").size_flags_horizontal = SIZE_EXPAND_FILL
	UI.label(top, "", "MutedLabel").text = "%d / %d" % [p.achievements.size(), Progress.ACHIEVEMENTS.size()]
	var grid := GridContainer.new()
	grid.columns = 3 if UI.is_compact(get_viewport_rect().size) else 5  # 15 trophies: full rows either way
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 16)
	achievements.add_child(grid)
	for id in Progress.ACHIEVEMENTS:
		_trophy_tile(grid, id, id in p.achievements)


## An achievement: its trophy, name and how to earn it, dimmed until earned; a secret one stays "?".
func _trophy_tile(parent: Control, id: String, earned: bool) -> void:
	var a: Array = Progress.ACHIEVEMENTS[id]
	var tile := VBoxContainer.new()
	tile.size_flags_horizontal = SIZE_EXPAND_FILL
	tile.add_theme_constant_override("separation", 2)
	tile.modulate.a = 1.0 if earned else 0.55
	parent.add_child(tile)
	UI.trophy(tile, id, earned)
	var hidden: bool = a[2] and not earned
	_small(tile, "?" if hidden else tr(a[0]), "", 14)
	if not hidden:
		_small(tile, tr(a[1]), "MutedLabel")


## A place on the medal shelf: make(tile) adds the medal, its name goes under it.
func _shelf_tile(shelf: Control, medal_name: String, make: Callable) -> void:
	var tile := VBoxContainer.new()
	tile.custom_minimum_size.x = MEDAL_WIDTH
	tile.add_theme_constant_override("separation", 2)
	shelf.add_child(tile)
	make.call(tile)
	_small(tile, medal_name)


## Small centred words, already translated.
func _small(parent: Control, text: String, variation := "", font_size := 12) -> Label:
	var words := UI.label(parent, "", variation)
	words.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	words.text = text
	words.add_theme_font_size_override("font_size", font_size)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return words


## One line of the Progress tab: a name and a detail, dimmed until earned.
func _progress_row(parent: Control, text: String, detail: String, earned: bool) -> void:
	var line := UI.row(parent, 10)
	line.modulate.a = 1.0 if earned else 0.55
	if earned:
		UI.icon(line, "flag", UI.C.accent, 18)
	var name_label := UI.label(line, "")
	name_label.text = text
	name_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # already translated (or a route name)
	name_label.size_flags_horizontal = SIZE_EXPAND_FILL
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if detail:
		var detail_label := UI.label(line, "", "MutedLabel")
		detail_label.text = detail
		detail_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		detail_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


## The rider's tile, name and values, the FTP test, units and language, then Delete when another profile exists.
func _rider_card(list: VBoxContainer) -> void:
	var head := UI.row(list, 12)
	var index := Profile.profiles.map(func(p): return p.id).find(Profile.active_id)
	var tile := UI.rider_tile(head, Profile.active_name().left(1).to_upper(),
		UI.RIDER_COLOURS[Profile.colour_of(index) % UI.RIDER_COLOURS.size()], "", "", func(): pass, 52)
	tile.mouse_filter = MOUSE_FILTER_IGNORE
	tile.focus_mode = FOCUS_NONE
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", 0)
	head.add_child(titles)
	UI.section(titles, "Rider")
	UI.label(titles, "Stored only on this device.", "MutedLabel").autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UI.button(head, "Switch rider", UI.go.bind(get_tree(), "profile_picker"))
	var name_input := UI.field(list, "Name", "")
	name_input.text = Profile.active_name()
	name_input.max_length = RiderProfile.NAME_MAX
	name_input.text_submitted.connect(func(_text): _rename(name_input))
	name_input.focus_exited.connect(_rename.bind(name_input))
	for pair in [["weight_kg", "ftp_w", "max_hr"]]:  # bike weight comes from the bike (BikeCatalog.weight)
		var line := UI.row(list, 12)
		for key in pair:
			var input := UI.field(line, RiderProfile.LABELS[key], "optional" if key == "max_hr" else "", UNITS.get(key, "kg"))
			input.text_submitted.connect(func(_text): _apply(key))
			input.focus_exited.connect(_apply.bind(key))
			_inputs[key] = input
	UI.list_row(list, "Take the FTP test", "FTP sets every workout target", func():
		WorkoutLibrary.select_template("ramp-test")
		UI.go(get_tree(), "free_ride"), false, "bolt")
	var prefs := UI.row(list, 12)
	var units := VBoxContainer.new()
	units.size_flags_horizontal = SIZE_EXPAND_FILL
	prefs.add_child(units)
	UI.label(units, "Units", "MutedLabel")
	UI.segments(units, [["metric", "Metric"], ["imperial", "Imperial"]], Profile.data.units, func(value):
		Profile.set_value("units", value)
		_refresh())
	var languages := VBoxContainer.new()
	languages.size_flags_horizontal = SIZE_EXPAND_FILL
	prefs.add_child(languages)
	UI.label(languages, "Language", "MutedLabel")
	var language := OptionButton.new()
	for name in RiderProfile.LANGUAGES.values():
		language.add_item(name)
	language.selected = RiderProfile.LANGUAGES.keys().find(Profile.data.language)
	language.item_selected.connect(func(i):
		Profile.set_value("language", RiderProfile.LANGUAGES.keys()[i])
		UI.go(get_tree(), "profile_screen"))  # rebuilds every label in the new language
	languages.add_child(language)
	_error = UI.error_label(list)
	if Profile.profiles.size() > 1:
		var delete := UI.button(list, "Delete profile", func():
			UI.confirm(self, tr("Delete %s? Their rides and settings are deleted too.") % Profile.active_name(), "Delete", func():
				Profile.delete_profile()
				UI.go(get_tree(), "profile_picker" if Profile.profiles.size() > 1 else "main_menu")), "trash")
		delete.theme_type_variation = "DangerButton"
		delete.size_flags_horizontal = SIZE_SHRINK_BEGIN


## Sound, then graphics and display, in one list: the ride screen shows them under Settings. list must be in the tree.
static func settings(list: Control) -> void:
	sound_card(list)
	_graphics_card(list)


## Music, ambient and cue volumes, each with its value, and Mute; the Sound heading unless heading is false.
static func sound_card(list: Control, heading := true) -> void:
	if heading:
		UI.section(list, "Sound")
	for kind in ["music", "ambient", "cues"]:
		var holder := _row(list, kind.capitalize())
		holder.custom_minimum_size.x = 170
		var value := UI.label(holder, str(roundi(Audio.settings[kind] * 100.0)), "HudLineLabel")
		value.custom_minimum_size.x = 34  # "100" without the slider jumping
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var slider := UI.slider(holder, Audio.settings[kind] * 100.0, 5, func(v):
			value.text = str(roundi(v))
			Audio.set_volume(kind, v / 100.0))
		slider.size_flags_horizontal = SIZE_EXPAND_FILL
		slider.custom_minimum_size.x = 0
		holder.move_child(slider, 0)
	_row(list, "Mute").add_child(_switch(Audio.settings.mute, Audio.set_mute))


## A setting_row whose control column is only as wide as its control, so three columns fit side by side.
static func _row(list: Control, text: String) -> HBoxContainer:
	var holder := UI.setting_row(list, text)
	holder.custom_minimum_size.x = 0
	return holder


## A switch without its own text: the setting's row names it.
static func _switch(on: bool, toggled: Callable) -> CheckButton:
	var node := CheckButton.new()
	node.button_pressed = on
	node.toggled.connect(toggled)
	return node


## Graphics presets, Pick for this computer, the FPS counter and (not on Android) full screen; the heading unless
## heading is false.
static func _graphics_card(list: Control, heading := true) -> void:
	if heading:
		UI.section(list, "Graphics & display")
	UI.label(list, "Quality", "MutedLabel")
	var quality := UI.segments(list, GraphicsService.LEVELS.map(func(level): return [level, GraphicsService.NAMES[level]]),
		Graphics.settings.preset, Graphics.set_preset)
	UI.list_row(list, "Pick for this computer", "", func():
		var level: String = GraphicsService.pick(GraphicsService.platform_features(), RenderingServer.get_video_adapter_name())
		Graphics.set_preset(level)
		UI.select_segment(quality, level))
	UI.label(list, "Best quality this computer runs smoothly", "MutedLabel").autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_row(list, "FPS counter").add_child(_switch(Graphics.settings.fps_counter, func(on): Graphics.set_value("fps_counter", on)))
	_row(list, "Reduce motion").add_child(_switch(Profile.data.reduce_motion, func(on): Profile.set_value("reduce_motion", on)))
	if OS.has_feature("android"):  # already immersive
		return
	var fullscreen := _switch(_is_fullscreen(), Graphics.set_fullscreen)
	_row(list, "Full screen").add_child(fullscreen)
	var sync := _sync_fullscreen.bind(fullscreen)
	var viewport := list.get_viewport()
	viewport.size_changed.connect(sync)
	fullscreen.tree_exiting.connect(func(): viewport.size_changed.disconnect(sync))


static func _is_fullscreen() -> bool:
	return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]


## Leaving full screen by Esc (browser) or the window manager turns the switch off.
static func _sync_fullscreen(fullscreen: CheckButton) -> void:
	if fullscreen.button_pressed and not _is_fullscreen():
		fullscreen.set_pressed_no_signal(false)
		Graphics.set_value("fullscreen", false)


func _rename(input: LineEdit) -> void:
	_error.text = Profile.rename_profile(input.text)
	if _error.text:
		input.text = Profile.active_name()


func _refresh() -> void:
	for key in FIELDS:
		_inputs[key].text = _display(key)
		if key == "weight_kg":
			_inputs[key].get_child(0).text = Profile.weight_unit()


func _display(key: String) -> String:
	var value = Profile.data[key]
	if value == null:
		return ""
	if key == "weight_kg":
		return "%.1f" % Profile.weight_to_display(value)
	return str(value)


func _apply(key: String) -> void:
	var text: String = _inputs[key].text.strip_edges()
	var error := ""
	if text == "" and key == "max_hr":
		error = Profile.set_value(key, null)
	elif not text.is_valid_float():
		error = tr("%s must be a number.") % tr(RiderProfile.LABELS[key])
	elif key == "weight_kg":
		error = Profile.set_value(key, Profile.weight_from_display(text.to_float()))
	else:
		error = Profile.set_value(key, text.to_float())
	_error.text = error
	_inputs[key].text = _display(key)  # shows the saved value, which is the old one when refused
