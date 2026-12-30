class_name UI
## The app's design system: colour tokens, the shared Theme, and small builders used by every screen.

const C := {
	"bg": Color("0e1729"), "panel": Color("15233d"), "raised": Color("1e3253"), "border": Color("2a4170"),
	"text": Color("f4f6fb"), "muted": Color("98a6c0"), "accent": Color("f6c619"), "on_accent": Color("0e1729"),
	"ok": Color("5fd38d"), "warn": Color("f59e2c"), "error": Color("ef5b4c"),
	"brand": Color("5fbf45"), "brand_dark": Color("3d8f2c"), "shadow": Color("050a14", 0.6),
	# error, darkened as a fill under white text and lightened as text on raised, both for 4.5:1
	"danger": Color("c4392f"), "danger_ink": Color("f5877b"),
}
## The colours a rider can pick for their tile; profiles store the index.
const RIDER_COLOURS := [Color("ffe02a"), Color("469c3d"), Color("3390db"), Color("e68a2e"), Color("de4a3d"), Color("a57fe0")]
## Their names, read out by a screen reader on the colour swatches.
const RIDER_COLOUR_NAMES := ["Yellow", "Green", "Blue", "Orange", "Red", "Purple"]
## Display face: titles, buttons, section headings and numbers. Text face: everything else.
const DISPLAY_FONT := "res://assets/fonts/BarlowCondensed-ExtraBold.ttf"
const TEXT_FONT := "res://assets/fonts/Barlow-Regular.ttf"
const TEXT_BOLD_FONT := "res://assets/fonts/Barlow-SemiBold.ttf"
## Label variations drawn in the display face; titles and sections are also upper case (see label()).
const DISPLAY_LABELS := ["TitleLabel", "SectionLabel", "MetricLabel", "FocalLabel", "HudLineLabel"]
## Where a medal's icon has room for a drawing, as a part of its square.
const MEDAL_FACE := Rect2(0.31, 0.435, 0.38, 0.38)
## Trophy metals, by an achievement's tier.
const TROPHY := {"bronze": Color("d08a55"), "silver": Color("c9d3e3"), "gold": Color("f6c619")}
const RADIUS := 6
## Animation durations: hover and press feedback, state changes and exits, screen and modal entrances.
const FAST := 0.12
const BASE := 0.2
const SLOW := 0.32
## Transparent: no outline.
const NONE := Color(0, 0, 0, 0)
## The slant of primary buttons and title bands.
const SLANT := -0.08
const MIN_TOUCH := 44
## Logical sizes below these use the compact layouts.
const COMPACT_WIDTH := 900
const COMPACT_HEIGHT := 560
## Menu screens keep their content in a centred column at most this wide.
const COLUMN_WIDTH := 960.0
## Screens laid out in columns() take this much instead.
const WIDE_WIDTH := 1120.0
## Content scale used when the real window is small, so controls stay tappable (see design.md).
const SMALL_WINDOW_SCALE := 1.35

static var _theme: Theme
static var _fonts := {}
static var _watching_resize := false
static var _cover: ColorRect
static var _loading: Control  # route name, stage and progress, shown on the cover while the ride world builds
static var _loading_title: Label
static var _loading_stage: Label
static var _loading_bar: ProgressBar
static var _going := false


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = font(TEXT_FONT)
	t.default_font_size = 16
	t.set_stylebox("panel", "PanelContainer", box(C.panel))  # flat: a drop band under every card read as a stray margin
	t.set_type_variation("HudPanel", "PanelContainer")
	t.set_stylebox("panel", "HudPanel", box(Color(C.panel, 0.9), NONE, 8))  # 0.9 keeps muted text at 4.5:1 even over a white sky
	t.set_type_variation("BannerPanel", "PanelContainer")
	t.set_stylebox("panel", "BannerPanel", box(Color(C.ok, 0.16)))
	t.set_type_variation("HudInset", "PanelContainer")  # a darker box inside a HUD card
	t.set_stylebox("panel", "HudInset", box(Color(C.bg, 0.75)))
	_buttons(t, "Button", C.raised, C.text)
	t.set_type_variation("PrimaryButton", "Button")
	_buttons(t, "PrimaryButton", C.accent, C.on_accent, SLANT)
	t.set_type_variation("DangerButton", "Button")
	_buttons(t, "DangerButton", C.danger, C.text, SLANT)
	t.set_type_variation("HudButton", "Button")  # tighter, for the ride HUD's row of icon and text buttons
	_buttons(t, "HudButton", C.raised, C.text)
	t.set_type_variation("StopButton", "HudButton")  # its red text warns, such as the ride's Finish
	_buttons(t, "StopButton", C.raised, C.danger_ink)
	for type in ["HudButton", "StopButton"]:
		t.set_constant("icon_max_width", type, 18)
		for state in ["normal", "hover", "pressed", "disabled", "focus"]:
			var s: StyleBoxFlat = t.get_stylebox(state, type)
			s.content_margin_left = 10
			s.content_margin_right = 10
	t.set_type_variation("BandTab", "Button")  # text tabs in a title band, see band_tabs()
	for state in ["normal", "hover", "disabled"]:
		var plain := StyleBoxEmpty.new()
		plain.content_margin_left = 8
		plain.content_margin_right = 8
		t.set_stylebox(state, "BandTab", plain)
	for state in ["pressed", "hover_pressed"]:
		var underline := box(Color(0, 0, 0, 0), C.text, 0, 6)
		underline.content_margin_left = 8
		underline.content_margin_right = 8
		underline.set_border_width_all(0)
		underline.border_width_bottom = 3
		t.set_stylebox(state, "BandTab", underline)
	t.set_stylebox("focus", "BandTab", _outline(3))
	t.set_font_size("font_size", "BandTab", 24)
	for state in ["font_color", "font_disabled_color"]:
		t.set_color(state, "BandTab", Color(C.text, 0.65))
	for state in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(state, "BandTab", C.text)
	t.set_type_variation("Chip", "Button")
	_buttons(t, "Chip", C.raised, C.muted)
	for state in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		var fill: Color = {"normal": C.raised, "hover": C.raised, "pressed": C.brand,
			"hover_pressed": C.brand, "disabled": Color(C.raised, 0.4)}[state]
		t.set_stylebox(state, "Chip", box(fill, NONE, 18))
	for state in ["font_pressed_color", "font_hover_pressed_color", "icon_pressed_color", "icon_hover_pressed_color"]:
		t.set_color(state, "Chip", C.on_accent)
	t.set_color("font_hover_color", "Chip", C.text)
	t.set_type_variation("RiderTile", "Button")  # its fill is the rider's colour, see paint_tile()
	t.set_font("font", "RiderTile", font(DISPLAY_FONT))
	var tile_ring := _outline(14)
	tile_ring.border_color = C.text
	tile_ring.set_border_width_all(4)
	tile_ring.set_expand_margin_all(8)
	t.set_stylebox("focus", "RiderTile", tile_ring)
	t.set_type_variation("Avatar", "RiderTile")  # the small tile among Home's buttons, with their focus ring
	t.set_stylebox("focus", "Avatar", _outline(3))
	t.set_type_variation("MainMenuButton", "Button")
	_buttons(t, "MainMenuButton", C.brand_dark, C.text, SLANT)
	t.set_type_variation("MenuPrimary", "Button")
	_buttons(t, "MenuPrimary", C.accent, C.on_accent, SLANT)
	for type in ["MainMenuButton", "MenuPrimary"]:
		t.set_font_size("font_size", type, 28)
		t.set_stylebox("focus", type, StyleBoxEmpty.new())  # focus shows as the lift, see menu_button()
	t.set_type_variation("ListRow", "Button")
	_buttons(t, "ListRow", Color(C.raised, 0.7), C.text)
	t.set_font("font", "ListRow", font(TEXT_BOLD_FONT))
	t.set_font_size("font_size", "ListRow", 17)
	t.set_type_variation("SelectedRow", "ListRow")
	_buttons(t, "SelectedRow", C.brand, C.on_accent)
	for type in ["ListRow", "SelectedRow", "Chip"]:  # these sit in scrolled lists, which would clip an outer ring
		var ring := _outline(18 if type == "Chip" else 3)
		ring.set_expand_margin_all(0)
		ring.border_color = C.brand if type == "ListRow" else C.text
		t.set_stylebox("focus", type, ring)
	_buttons(t, "OptionButton", C.raised, C.text)
	_buttons(t, "CheckButton", Color(C.raised, 0.0), C.text)
	t.set_stylebox("hover", "CheckButton", box(Color(C.raised, 0.6)))
	t.set_stylebox("hover_pressed", "CheckButton", box(Color(C.raised, 0.6)))  # a switch that is on hovers like one that is off
	t.set_icon("checked", "CheckButton", load("res://assets/ui/switch-on.svg"))
	t.set_icon("unchecked", "CheckButton", load("res://assets/ui/switch-off.svg"))
	t.set_icon("checked_disabled", "CheckButton", load("res://assets/ui/switch-on.svg"))
	t.set_icon("unchecked_disabled", "CheckButton", load("res://assets/ui/switch-off.svg"))
	for type in ["LineEdit"]:
		t.set_stylebox("normal", type, box(C.bg))
		t.set_stylebox("focus", type, _outline())
		t.set_color("font_color", type, C.text)
		t.set_color("font_placeholder_color", type, C.muted)
		t.set_color("caret_color", type, C.brand)
		t.set_color("selection_color", type, Color(C.brand, 0.35))
	t.set_color("font_color", "Label", C.text)
	for v in [["MutedLabel", C.muted, 14], ["TitleLabel", C.text, 40], ["SectionLabel", C.text, 22],
			["MetricLabel", C.text, 32], ["FocalLabel", C.text, 64], ["HudLineLabel", C.text, 20], ["OkLabel", C.ok, 16],
			["WarnLabel", C.warn, 16], ["ErrorLabel", C.error, 16], ["SmallLabel", C.text, 14]]:
		t.set_type_variation(v[0], "Label")
		t.set_color("font_color", v[0], v[1])
		t.set_font_size("font_size", v[0], v[2])
		if v[0] in DISPLAY_LABELS:
			t.set_font("font", v[0], font(DISPLAY_FONT))
	t.set_font("font", "MutedLabel", font(TEXT_BOLD_FONT))
	t.set_font("font", "SmallLabel", font(TEXT_BOLD_FONT))  # MutedLabel's size and weight in the text colour
	for type in ["Button", "OptionButton", "CheckButton"]:
		t.set_font("font", type, font(DISPLAY_FONT))
		t.set_font_size("font_size", type, 19)
	t.set_stylebox("slider", "HSlider", box(C.border, NONE, 3, 3))
	t.set_stylebox("grabber_area", "HSlider", box(C.brand, NONE, 3, 3))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(C.brand.lightened(0.1), NONE, 3, 3))
	t.set_icon("grabber", "HSlider", load("res://assets/ui/grabber.svg"))
	t.set_icon("grabber_highlight", "HSlider", load("res://assets/ui/grabber.svg"))
	for window in ["AcceptDialog", "ConfirmationDialog", "PopupMenu", "FileDialog"]:
		t.set_stylebox("panel", window, box(C.panel, NONE, RADIUS, 11, 0.0, true))
	for state in ["title_panel", "title_collapsed_panel"]:
		t.set_stylebox(state, "FoldableContainer", box(Color(C.raised, 0.7), NONE, RADIUS, 9))
	for state in ["title_hover_panel", "title_collapsed_hover_panel"]:
		t.set_stylebox(state, "FoldableContainer", box(C.raised, NONE, RADIUS, 9))
	t.set_stylebox("panel", "FoldableContainer", box(Color(C.panel, 0.9)))
	t.set_font("font", "FoldableContainer", font(TEXT_BOLD_FONT))
	t.set_color("font_color", "FoldableContainer", C.text)
	t.set_color("hover_font_color", "FoldableContainer", C.text)
	t.set_stylebox("embedded_border", "Window", box(C.panel))
	t.set_color("title_color", "Window", C.text)
	t.set_color("font_color", "PopupMenu", C.text)
	t.set_color("font_hover_color", "PopupMenu", C.text)
	t.set_stylebox("hover", "PopupMenu", box(C.brand_dark, NONE, 3, 4))
	var track := box(Color(C.raised, 0.5), NONE, 3, 0)
	track.content_margin_left = 3  # a slim 6 px bar
	track.content_margin_right = 3
	t.set_stylebox("scroll", "VScrollBar", track)
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var thumb := box(C.brand if state != "grabber" else C.border, NONE, 3, 0)
		thumb.content_margin_left = 3
		thumb.content_margin_right = 3
		t.set_stylebox(state, "VScrollBar", thumb)
	_theme = t
	return t


## A bundled font with tabular figures, so numbers keep their width as they change.
static func font(path: String) -> FontVariation:
	if _fonts.has(path):
		return _fonts[path]
	var f := FontVariation.new()
	_fonts[path] = f
	f.base_font = load(path)
	f.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("tnum"): 1}
	return f


## A flat style without an outline unless border is given. margin_y keeps controls at least MIN_TOUCH tall.
## skew slants it (primary buttons, title bands); shadow adds the hard drop shadow panels use for depth.
static func box(fill: Color, border := NONE, radius := RADIUS, margin_y := 11, skew := 0.0, shadow := false) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(2 if border.a > 0.0 else 0)
	s.set_corner_radius_all(radius)
	s.skew = Vector2(skew, 0)
	var slant_room := absf(skew) * (MIN_TOUCH + 4)  # the slanted edge must not cut into the text
	s.content_margin_left = 14 + slant_room
	s.content_margin_right = 14 + slant_room
	s.content_margin_top = margin_y
	s.content_margin_bottom = margin_y
	if shadow:
		s.shadow_color = C.shadow
		s.shadow_size = 1
		s.shadow_offset = Vector2(0, 4)
	s.anti_aliasing = skew != 0.0
	return s


## The focus ring, the only outline in the app.
static func _outline(radius := RADIUS, skew := 0.0) -> StyleBoxFlat:
	var s := box(Color(0, 0, 0, 0), C.brand, radius, 11, skew)
	s.draw_center = false
	s.set_border_width_all(3)
	s.set_expand_margin_all(3)
	return s


static func _buttons(t: Theme, type: String, fill: Color, ink: Color, skew := 0.0) -> void:
	var radius := 3 if type != "Chip" else 18
	t.set_stylebox("normal", type, box(fill, NONE, radius, 11, skew))
	t.set_stylebox("hover", type, box(fill, NONE, radius, 11, skew))  # the hover glow is a tween, see _feedback()
	t.set_stylebox("pressed", type, box(fill.darkened(0.15), NONE, radius, 11, skew))
	t.set_stylebox("hover_pressed", type, box(fill.darkened(0.15), NONE, radius, 11, skew))  # else Godot's default, smaller margins
	t.set_stylebox("disabled", type, box(Color(fill, 0.35), NONE, radius, 11, skew))
	t.set_stylebox("focus", type, _outline(radius, skew))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(state, type, ink)
		t.set_color(state.replace("font", "icon"), type, ink)  # white SVG icons take the text colour
	t.set_color("font_disabled_color", type, Color(ink, 0.45))


## A tween owned by node (it dies with it), easing out. Call set_ease(Tween.EASE_IN) on it for exits.
static func tween(node: Node) -> Tween:
	return node.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## False when the rider turned on "Reduce motion": no slides, scales or tilts, elements appear in their final state.
## node finds the Profile autoload from its own top ancestor, which also works before it enters the tree.
static func motion_ok(node: Node = null) -> bool:
	var top: Node = node
	while top and top.get_parent():
		top = top.get_parent()
	if top == null:
		var tree := Engine.get_main_loop() as SceneTree
		top = tree.root if tree else null
	var profile: Node = top.get_node_or_null("Profile") if top else null
	return profile == null or not profile.data.reduce_motion


## Shows or hides node with a fade instead of popping. Safe to call every frame with the same value.
static func fade_visible(node: CanvasItem, on: bool) -> void:
	if node.get_meta("fade_to", node.visible) == on and (on or not node.visible or node.has_meta("fade")):
		return
	node.set_meta("fade_to", on)
	if node.has_meta("fade"):
		node.get_meta("fade").kill()
		node.remove_meta("fade")
	if not node.is_inside_tree() or not motion_ok(node):
		node.visible = on
		node.modulate.a = 1.0
		return
	if on and not node.visible:
		node.modulate.a = 0.0
		node.visible = true
	var fade := tween(node)
	if not on:
		fade.set_ease(Tween.EASE_IN)
	fade.tween_property(node, "modulate:a", 1.0 if on else 0.0, BASE)
	fade.tween_callback(func():
		node.remove_meta("fade")
		if not on:
			node.visible = false
			node.modulate.a = 1.0)
	node.set_meta("fade", fade)


## Applies the theme app-wide (dialogs included) and keeps the compact scale in step with the window.
static func apply_to(tree: SceneTree) -> void:
	tree.root.theme = theme()
	if not _watching_resize:
		_watching_resize = true
		tree.root.size_changed.connect(_fit_window.bind(tree.root))
	_fit_window(tree.root)


static func _fit_window(root: Window) -> void:
	var small := root.size.x < COMPACT_WIDTH or root.size.y < COMPACT_HEIGHT
	root.content_scale_factor = SMALL_WINDOW_SCALE if small else 1.0


static func is_compact(logical_size: Vector2) -> bool:
	return logical_size.x < COMPACT_WIDTH or logical_size.y < COMPACT_HEIGHT


## A menu screen: the home picture dimmed behind, then a centred column (at most COLUMN_WIDTH wide) holding the
## title band, the screen's content and its footer, which is returned. Put content that can grow in scroll().
## background is false for screens drawn over the 3D world.
static func screen(parent: Control, title: String, background := true, width := COLUMN_WIDTH) -> VBoxContainer:
	if parent.is_inside_tree():
		apply_to(parent.get_tree())
	parent.theme = theme()  # theme inheritance stops at CanvasLayers, so set it on the screen too
	parent.set_meta("menu_screen", true)  # its buttons take keyboard focus, see _menu_focus()
	_focus_first.call_deferred(parent)
	parent.add_child(FocusReveal.new())
	if background:
		var bg := ColorRect.new()
		bg.color = C.bg
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(bg)
		var picture := TextureRect.new()
		picture.texture = load("res://assets/ui/home_bg.jpg")
		picture.set_anchors_preset(Control.PRESET_FULL_RECT)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		picture.modulate = Color(1, 1, 1, 0.12)  # a hint of the world behind the menus, never competing with them
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(picture)
	var page := VBoxContainer.new()
	page.anchor_left = 0.5
	page.anchor_right = 0.5
	page.anchor_bottom = 1.0
	page.offset_top = 24
	page.offset_bottom = -24
	page.add_theme_constant_override("separation", 12)
	parent.add_child(page)
	page.set_meta("max_width", width)
	_fit_column(page)
	parent.resized.connect(_fit_column.bind(page))
	if title:
		title_band(page, title)
	_enter.call_deferred(page)  # once the screen has built its content
	return page


## Menu screens are driven with the arrow keys, Enter and Esc, so buttons built inside one take focus.
## The ride screen is no menu: there the arrow keys drive the trainer and buttons never take focus.
static func _menu_focus(node: Control) -> void:
	var up := node.get_parent()
	var areas := []
	while up:
		if up is ScrollContainer:
			areas.append(up)
		if up.has_meta("menu_screen"):
			node.focus_mode = Control.FOCUS_ALL
			for area in areas:
				area.follow_focus = true  # arrow keys scroll the list, so rows below the fold stay reachable
			return
		up = up.get_parent()


## True while the mouse was used last: only the hovered button is lit. False after a navigation key or controller
## button: only the focused one is. See FocusReveal.
static var pointing := false


## Switches between mouse and keys, so one button at most is lit. The mouse hides the focus but leaves it on its
## button (as a click does, gui/common/show_focus_state_on_pointer_event); the next navigation key only shows it
## again there. Other controls keep their arrow keys, and Enter in a text field being typed in still submits.
class FocusReveal extends Node:
	const PRESS: Array[StringName] = [&"ui_accept", &"ui_select"]
	const MOVE: Array[StringName] = [&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_focus_next", &"ui_focus_prev"]

	func _input(event: InputEvent) -> void:
		var focused := get_viewport().gui_get_focus_owner()
		if event is InputEventMouse:
			_point(true)
			if focused is BaseButton and focused.has_focus(true):
				focused.grab_focus(true)  # already focused: only hides it, without a signal
				_relight(focused)
			return
		var press := PRESS.any(func(action): return event.is_action_pressed(action))
		if not press and not MOVE.any(func(action): return event.is_action_pressed(action)):
			return
		_point(false)
		if focused and not focused.has_focus(true) and (focused is BaseButton or press) \
				and not (focused is LineEdit and focused.is_editing()):
			get_viewport().set_input_as_handled()
			focused.release_focus()  # re-entering emits focus_entered, so the glow and lift follow
			focused.grab_focus()

	func _point(on: bool) -> void:
		if UI.pointing != on:
			UI.pointing = on
			_relight(get_viewport().gui_get_hovered_control())

	func _relight(node: Control) -> void:
		if node and node.has_user_signal("relight"):
			node.emit_signal("relight")


## Focuses the screen's main action, else the first button in its scrolled content (a list's first row), else
## Back, so the keyboard works at once and a lone Delete is never the default.
static func _focus_first(screen: Control) -> void:
	if not is_instance_valid(screen) or DisplayServer.is_touchscreen_available():
		return  # no focus ring on touch screens
	var choices: Array = [screen.find_child("Main", true, false)]
	for area in screen.find_children("*", "ScrollContainer", true, false):
		choices.append_array(area.find_children("*", "BaseButton", true, false))
	choices.append(screen.find_child("Back", true, false))
	choices.append_array(screen.find_children("*", "BaseButton", true, false))
	for b in choices:
		if b is BaseButton and b.is_visible_in_tree() and not b.disabled and b.focus_mode == Control.FOCUS_ALL:
			b.grab_focus(pointing)
			return


## Keeps the column centred, at most its max_width (COLUMN_WIDTH unless the screen asked for more), with 24 px (16 px compact) gutters.
static func _fit_column(page: Control) -> void:
	var width: float = page.get_parent().size.x
	var compact := is_compact(page.get_parent().size)
	var gutter := 16.0 if compact else 24.0
	page.offset_top = 12.0 if compact else 24.0
	page.offset_bottom = -page.offset_top
	page.add_theme_constant_override("separation", 8 if compact else 12)
	var half := minf(page.get_meta("max_width", COLUMN_WIDTH), width - 2.0 * gutter) / 2.0
	page.offset_left = -half
	page.offset_right = half


## The scrolling body of a screen: fills the space between the title band and the footer. Returns its rows box.
static func scroll(page: Control, separation := 10) -> VBoxContainer:
	var area := ScrollContainer.new()
	area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	area.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(area)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", separation)
	area.add_child(rows)
	return rows


## A row that slides sideways: swipe it, turn the wheel, or press the arrows, which show when it is too long. Returns
## the row.
static func side_scroll(parent: Control, separation := 8) -> HBoxContainer:
	var line := row(parent, 4)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var area := ScrollContainer.new()
	area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	area.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	area.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	var slide := func(way: int):
		var to := area.scroll_horizontal + way * int(area.size.x * 0.8)
		if motion_ok(area):
			tween(area).tween_property(area, "scroll_horizontal", to, BASE)
		else:
			area.scroll_horizontal = to
	var back := icon_button(line, "back", "Previous", slide.bind(-1))
	line.add_child(area)
	var next := icon_button(line, "chevron", "Next", slide.bind(1))
	var items := row(area, separation)
	var bar := area.get_h_scroll_bar()
	var update := func(_value = 0.0):
		back.visible = bar.max_value > bar.page
		next.visible = back.visible
		back.disabled = bar.value <= 0.0
		next.disabled = bar.value >= bar.max_value - bar.page
	bar.changed.connect(update)
	bar.value_changed.connect(update)
	update.call()
	return items


## The green slanted band at the top of a screen with its title. Returns the band's row, where a screen can put
## chips or a button on the right.
static func title_band(page: Control, title: String) -> HBoxContainer:
	var band := TitleBand.new()
	var style := box(C.brand, NONE, 2, 6, SLANT)
	style.content_margin_left = 22
	style.content_margin_right = 14
	band.add_theme_stylebox_override("panel", style)
	page.add_child(band)
	var line := row(band, 12)
	var heading := label(line, title, "TitleLabel")
	if page.is_inside_tree() and is_compact(page.get_viewport_rect().size):
		heading.add_theme_font_size_override("font_size", 28)  # small windows: a slimmer band
	heading.add_theme_color_override("font_shadow_color", Color(C.brand_dark.darkened(0.3), 0.9))
	heading.add_theme_constant_override("shadow_offset_x", 0)
	heading.add_theme_constant_override("shadow_offset_y", 3)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	heading.clip_text = true
	return line


## The band's darker diagonal on its right third, as on the Options screen of the references.
class TitleBand extends PanelContainer:
	func _draw() -> void:
		var h := size.y
		var x := size.x * 0.66
		var lean := h * absf(SLANT)  # follows the band's own slant
		draw_colored_polygon(PackedVector2Array([Vector2(x + h * 0.6 + lean, 0), Vector2(size.x + lean, 0),
			Vector2(size.x - lean, h), Vector2(x - lean, h)]), C.brand_dark)


## The bottom of a screen: Back with its Esc key on the left, key hints in the middle, the main action (yellow)
## on the right when main_text is given. Esc anywhere on the screen does back too. Returns the row.
static func footer(page: Control, back: Callable, main_text := "", main := Callable()) -> HBoxContainer:
	var bar := row(page, 12)
	bar.add_to_group("notify_anchor")  # notifications sit just above the footer
	keycap(bar, "Esc")
	var back_button := button(bar, "Back", back)
	back_button.name = "Back"
	var hint := row(bar, 6)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.alignment = BoxContainer.ALIGNMENT_CENTER
	# hidden in small windows, where Back and the main action need the whole width
	hint.visible = not DisplayServer.is_touchscreen_available() and not (page.is_inside_tree() and is_compact(page.get_viewport().get_visible_rect().size))
	for pair in [["Arrows", "Move"], ["Enter", "Select"]]:
		keycap(hint, pair[0])
		label(hint, pair[1], "MutedLabel").size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if main_text:
		primary_button(bar, main_text, main).name = "Main"
	var esc := EscCatcher.new()
	esc.on_cancel = back
	bar.add_child(esc)
	return bar


## A Zwift controller button ("a", "left"...) as a small light cap, "Hold" before it when a press isn't enough.
## Unlike keycap(), it shows on touch screens too: the controller is there.
static func controller_cap(parent: Control, button_name: String, hold := false) -> Control:
	var cap := PanelContainer.new()
	var style := box(C.text, NONE, 6, 1)
	style.content_margin_left = 5
	style.content_margin_right = 5
	cap.add_theme_stylebox_override("panel", style)
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(cap)
	var line := row(cap, 3)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if hold:
		label(line, TranslationServer.translate("Hold"), "MutedLabel")  # on a button, caps() turned auto-translation off
	var arrow: String = {"up": "chevron-up", "down": "chevron-down", "left": "chevron", "right": "chevron"}.get(button_name, "")
	if arrow:
		icon(line, arrow, C.bg, 14).flip_h = button_name == "left"
	else:
		label(line, button_name.to_upper(), "MutedLabel")
	for text in line.find_children("*", "Label", false, false):
		text.add_theme_color_override("font_color", C.bg)
		text.add_theme_font_size_override("font_size", 12)
	return cap


## A key such as "Esc", "PageUp" or "?": its Kenney prompt from assets/ui/keys (CC0), else a small light text cap.
static func keycap(parent: Control, key: String) -> Control:
	var path := "res://assets/ui/keys/%s.png" % {"?": "question"}.get(key, key.to_lower())
	var cap: Control
	if ResourceLoader.exists(path):
		var icon := TextureRect.new()
		icon.texture = load(path)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(30, 30)  # the 64 px prompts have a margin; the key itself is ~22 px
		icon.tooltip_text = key
		parent.add_child(icon)
		cap = icon
	else:
		var text := label(parent, key, "MutedLabel")
		var style := box(C.text, NONE, 6, 2)
		style.content_margin_left = 7
		style.content_margin_right = 7
		text.add_theme_stylebox_override("normal", style)
		text.add_theme_color_override("font_color", C.bg)
		cap = text
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cap.visible = not DisplayServer.is_touchscreen_available()
	return cap


## Calls on_cancel when Esc (ui_cancel) reaches it. Nodes added later get the key first, so an open modal's
## catcher closes the modal and the screen's Back doesn't also fire.
class EscCatcher extends Node:
	var on_cancel: Callable

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed("ui_cancel") and on_cancel.is_valid():
			get_viewport().set_input_as_handled()
			on_cancel.call()


## The screen's entrance: the page slides up 16 px while its parts fade in one after another (rows in a scrolled
## list count as parts). Only alpha is staggered, because containers own their children's positions.
## Faded parts still take clicks, so the screen is usable at once.
static func _enter(page: Control) -> void:
	if not is_instance_valid(page) or not motion_ok(page):
		return
	var items: Array[CanvasItem] = []
	for child in page.get_children():
		var list := _scrolled_list(child)
		if list:
			for row in list.get_children().slice(0, 12):  # rows further down are off screen anyway
				items.append(row)
		elif child is CanvasItem:
			items.append(child)
	var step := minf(0.03, (0.25 - FAST) / maxf(items.size(), 1.0))  # the whole stagger ends within 0.25 s
	for i in items.size():
		items[i].modulate.a = 0.0
		tween(items[i]).tween_property(items[i], "modulate:a", 1.0, FAST).set_delay(i * step)
	var slide := tween(page)
	slide.tween_property(page, "position:y", page.position.y, SLOW).from(page.position.y + 16.0)


## The box of rows inside a ScrollContainer (also one wrapped in a margin or centring container), else null.
static func _scrolled_list(node: Node) -> Container:
	if not node is ScrollContainer or node.get_child_count() == 0:
		return null
	var inner := node.get_child(0)
	while inner is Container and inner.get_child_count() == 1 and not inner is BoxContainer:
		inner = inner.get_child(0)
	return inner if inner is Container else null


static func label(parent: Control, text: String, variation := "") -> Label:
	var node := Label.new()
	node.text = text
	node.theme_type_variation = variation
	node.uppercase = variation in ["TitleLabel", "SectionLabel"]
	parent.add_child(node)
	return node


## Secondary button. Its text is translated once and set in upper case (see caps()); icon_name goes before it.
static func button(parent: Control, text: String, pressed: Callable, icon_name := "") -> Button:
	var node := Button.new()
	caps(node, text)
	if icon_name:
		set_icon(node, icon_name)
	node.custom_minimum_size = Vector2(MIN_TOUCH * 2, MIN_TOUCH)
	node.focus_mode = Control.FOCUS_NONE  # arrow keys drive the simulated trainer
	node.size_flags_vertical = Control.SIZE_SHRINK_CENTER  # keeps its height in a row next to taller content
	node.pressed.connect(pressed)
	_feedback(node)
	parent.add_child(node)
	_menu_focus(node)
	return node


## Hover and focus brighten node over FAST instead of snapping; pressing still swaps its style in the same frame.
static func _feedback(node: BaseButton, glow := Color(1.15, 1.15, 1.15)) -> void:
	_when_lit(node, func(n: BaseButton, on: bool) -> void:
		if n.has_meta("glow"):
			n.get_meta("glow").kill()
		var target := glow if on and not n.disabled else Color.WHITE
		if not motion_ok(n):
			n.self_modulate = target
			return
		var t := tween(n)
		t.tween_property(n, "self_modulate", target, FAST)
		n.set_meta("glow", t))


## Calls change(node, on) when node may start or stop being the lit button: the focused one, or the hovered one
## while the mouse is in use. Buttons that take no focus (the ride HUD) always light under the mouse.
static func _when_lit(node: BaseButton, change: Callable) -> void:
	if not node.has_user_signal("relight"):
		node.add_user_signal("relight")  # from FocusReveal
	var ref: WeakRef = weakref(node)  # deferred calls can land after the button is freed (a list rebuilt under the mouse)
	var update := func() -> void:
		var n := ref.get_ref() as BaseButton
		if n and n.is_inside_tree():
			change.call(n, n.has_focus(true) or (n.is_hovered() and (pointing or n.focus_mode == Control.FOCUS_NONE)))
	for event in ["mouse_entered", "mouse_exited", "focus_entered", "focus_exited", "relight"]:
		node.connect(event, func(): update.call_deferred())  # is_hovered() changes after the signal


## Sets a button's text translated and in upper case. Button has no uppercase switch, so the text is fixed
## here and auto-translation is off: change it with caps() again, and screens open after a language change rebuild.
static func caps(node: Button, text: String) -> void:
	node.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	node.text = TranslationServer.translate(text).to_upper()


## One of the white SVG icons in assets/ui/icons, tinted (default: the text colour).
static func icon(parent: Control, icon_name: String, tint: Color = C.text, size := 24) -> TextureRect:
	var node := TextureRect.new()
	node.texture = load("res://assets/ui/icons/%s.svg" % icon_name)
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.custom_minimum_size = Vector2(size, size)
	node.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	node.modulate = tint
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node


## Puts one of the white SVG icons in assets/ui/icons on a button; it takes the text colour.
static func set_icon(node: Button, icon_name: String) -> void:
	node.icon = load("res://assets/ui/icons/%s.svg" % icon_name)


## A square button showing only an icon; tip names it on hover.
static func icon_button(parent: Control, icon_name: String, tip: String, pressed: Callable) -> Button:
	var node := square_button(parent, "", pressed)
	set_icon(node, icon_name)
	node.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.tooltip_text = TranslationServer.translate(tip)  # caps() turned auto-translation off
	node.accessibility_name = node.tooltip_text  # tooltips never show on touch or to a screen reader
	return node


## A square secondary button for − / + style controls.
static func square_button(parent: Control, text: String, pressed: Callable) -> Button:
	var node := button(parent, text, pressed)
	node.custom_minimum_size.x = MIN_TOUCH
	return node


## The screen's main action; use once per screen.
static func primary_button(parent: Control, text: String, pressed: Callable) -> Button:
	var node := button(parent, text, pressed)
	node.theme_type_variation = "PrimaryButton"
	return node


## A big main menu button: green (yellow for the main action), slanted. Hovered or focused, it brightens, grows
## and tilts, like the selected entry of the reference menus. count shows on its right, such as "22".
static func menu_button(parent: Control, text: String, pressed: Callable, primary := false, count := "") -> Button:
	var node := button(parent, text, pressed)
	node.theme_type_variation = "MenuPrimary" if primary else "MainMenuButton"
	node.custom_minimum_size = Vector2(0, 58)
	node.size_flags_vertical = Control.SIZE_FILL
	node.add_theme_color_override("font_shadow_color", Color(C.shadow, 0.5))
	node.add_theme_constant_override("shadow_offset_y", 2)
	if count:
		var badge := label(node, count, "MutedLabel")
		badge.add_theme_color_override("font_color", Color(C.on_accent if primary else C.text, 0.75))
		badge.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 22)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_when_lit(node, func(n: Button, on: bool) -> void:
		n.z_index = int(on)  # drawn over its neighbours while it grows
		n.pivot_offset = n.size / 2.0
		if n.has_meta("lift"):
			n.get_meta("lift").kill()
		if not motion_ok(n):
			n.scale = Vector2.ONE  # reduce motion: the glow alone marks it
			n.rotation = 0.0
			return
		var t := tween(n).set_trans(Tween.TRANS_BACK)  # a small overshoot gives it bounce
		t.tween_property(n, "scale", Vector2(1.06, 1.06) if on else Vector2.ONE, BASE)
		t.parallel().tween_property(n, "rotation", deg_to_rad(-1.5) if on else 0.0, BASE)
		n.set_meta("lift", t))
	return node


## A full-width list row: its name on the left, detail (muted) on the right. selected paints it brand green,
## as the highlighted row of an options list. Names are shown as given, not in upper case.
static func list_row(parent: Control, text: String, detail: String, pressed: Callable, selected := false, icon_name := "") -> Button:
	var node := Button.new()
	node.theme_type_variation = "SelectedRow" if selected else "ListRow"
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.custom_minimum_size.y = MIN_TOUCH + 8
	node.focus_mode = Control.FOCUS_NONE
	node.pressed.connect(pressed)
	_feedback(node)
	parent.add_child(node)
	_menu_focus(node)
	var line := row(node, 12)  # labels rather than the button's own text, so a long name stops short of the detail
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 0)
	line.offset_left = 16
	line.offset_right = -16
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ink: Color = C.on_accent if selected else C.text
	if icon_name:
		icon(line, icon_name, C.muted, 20)
	var name_label := label(line, text)
	name_label.add_theme_font_override("font", font(TEXT_BOLD_FONT))
	name_label.add_theme_font_size_override("font_size", 17)
	name_label.add_theme_color_override("font_color", ink)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.clip_text = true
	var info := label(line, detail, "MutedLabel")
	info.add_theme_color_override("font_color", Color(ink, 0.7) if selected else C.muted)
	info.visible = detail != ""
	for part in [name_label, info]:
		part.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


## The two sides of a library screen: a list beside a detail panel, each with its own scroll. Small windows stack them in
## one scroll (a scroll inside another one would collapse), returned as page_scroll, else null.
static func split(page: Control, compact: bool) -> Dictionary:
	var both := BoxContainer.new()  # an HBoxContainer can't turn vertical
	both.vertical = compact
	both.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	both.size_flags_vertical = Control.SIZE_EXPAND_FILL
	both.add_theme_constant_override("separation", 16)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 8)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 0 if compact else 470
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation", 10)
	var page_scroll: ScrollContainer = null
	if compact:
		page_scroll = _split_scroll(page)
		page_scroll.add_child(both)
		both.add_child(left)
		both.add_child(panel)
		panel.add_child(details)
	else:
		page.add_child(both)
		_split_scroll(both).add_child(left)
		both.add_child(panel)
		details.size_flags_vertical = Control.SIZE_EXPAND_FILL  # a child that expands takes the height left
		_split_scroll(panel).add_child(details)
	return {"left": left, "details": details, "page_scroll": page_scroll}


static func _split_scroll(parent: Control) -> ScrollContainer:
	var area := ScrollContainer.new()
	area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	area.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	area.follow_focus = true  # arrow keys bring the focused row into view
	parent.add_child(area)
	return area


## A library screen's tabs: in the title band, or a dropdown in left when compact, as the band has no room for them.
## on_pick gets the tab's name. show_tab() and tab_counts() take the node returned.
static func library_tabs(band: HBoxContainer, left: Control, compact: bool, names: Array, current: String, on_pick: Callable) -> Control:
	if compact:
		var menu := OptionButton.new()
		for item in names:
			menu.add_item(item)
		menu.selected = names.find(current)
		menu.focus_mode = Control.FOCUS_NONE
		menu.item_selected.connect(func(i): on_pick.call(names[i]))
		left.add_child(menu)
		_menu_focus(menu)
		return menu
	var heading: Label = band.get_child(0)
	heading.size_flags_horizontal = Control.SIZE_FILL  # the tabs follow the title
	heading.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	heading.clip_text = false
	var tabs := band_tabs(band, names.map(func(t): return [t, t]), current, on_pick)
	band.move_child(tabs, 1)
	return tabs


static func show_tab(tabs: Control, names: Array, current: String) -> void:
	if tabs is OptionButton:
		tabs.selected = names.find(current)
	else:
		select_segment(tabs, current)


static func tab_counts(tabs: Control, names: Array, counts: Array) -> void:
	for i in names.size():
		var text := "%s %d" % [TranslationServer.translate(names[i]), counts[i]]
		if tabs is OptionButton:
			tabs.set_item_text(i, text)
		else:
			caps(tabs.get_child(i), text)


## A library screen's search field; on_change runs at each letter typed.
static func search_field(parent: Control, placeholder: String, on_change: Callable) -> LineEdit:
	var field := LineEdit.new()
	field.placeholder_text = placeholder
	field.right_icon = load("res://assets/ui/icons/search.svg")
	field.custom_minimum_size.y = MIN_TOUCH
	field.text_changed.connect(func(_t): on_change.call())
	parent.add_child(field)
	return field


## The row a library screen's filters stand in: it wraps on narrow windows instead of widening the page.
static func filter_row(parent: Control) -> HFlowContainer:
	var node := HFlowContainer.new()
	node.add_theme_constant_override("h_separation", 8)
	node.add_theme_constant_override("v_separation", 8)
	parent.add_child(node)
	return node


static func filter_menu(parent: Control, items: Array, on_change: Callable) -> OptionButton:
	var node := OptionButton.new()
	for item in items:
		node.add_item(item)
	node.focus_mode = Control.FOCUS_NONE
	node.item_selected.connect(func(_i): on_change.call())
	parent.add_child(node)
	_menu_focus(node)  # the filters are reachable with the keyboard too
	return node


## How many results there are, beside Reset filters. Returns the label.
static func filter_count(parent: Control, on_reset: Callable) -> Label:
	var status := row(parent, 8)
	var count := label(status, "", "MutedLabel")
	count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button(status, "Reset filters", on_reset)
	return count


## A row of a library list: a whole-row button with a name, a detail line and a favourite star. Returns its line; put
## anything more before the star, its last child. id finds the row again after a rebuild, see kept_row().
static func library_row(parent: Control, id: String, text: String, detail: String, selected: bool, favorite: bool,
		on_open: Callable, on_star: Callable) -> HBoxContainer:
	var node := Button.new()
	node.custom_minimum_size.y = 62
	node.focus_mode = Control.FOCUS_NONE
	node.set_meta("library_id", id)
	node.pressed.connect(on_open)
	node.theme_type_variation = "SelectedRow" if selected else "ListRow"
	parent.add_child(node)
	_menu_focus(node)
	var line := row(node, 12)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(names)
	var title := label(names, text)
	title.add_theme_font_override("font", font(TEXT_BOLD_FONT))
	var info := label(names, detail, "MutedLabel")
	if selected:
		title.add_theme_color_override("font_color", C.on_accent)
		info.add_theme_color_override("font_color", Color(C.on_accent, 0.7))
	for part in [title, info]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		part.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS  # a long name never pushes the star out
		part.clip_text = true
	var star := StarButton.new()
	star.button_pressed = favorite
	star.toggled.connect(on_star)
	line.add_child(star)
	_menu_focus(star)  # Right from a row reaches its star, Left goes back
	node.focus_neighbor_right = node.get_path_to(star)
	star.focus_neighbor_left = star.get_path_to(node)
	return line


## The library row the keyboard is on, or whose star it is on, as {id, star}; {} for none. Ask before a rebuild, then
## give it to refocus_row().
static func kept_row(list: Control) -> Dictionary:
	var focused := list.get_viewport().gui_get_focus_owner()
	if focused == null or not list.is_ancestor_of(focused):
		return {}
	var node: Node = focused.get_parent().get_parent() if focused is StarButton else focused
	return {"id": node.get_meta("library_id"), "star": focused is StarButton} if node.has_meta("library_id") else {}


static func refocus_row(list: Control, kept: Dictionary) -> void:
	for node in list.get_children() if kept else []:
		if node.get_meta("library_id", "") == kept.id and not node.is_queued_for_deletion():
			(node.get_node(node.focus_neighbor_right) if kept.star else node).grab_focus()


## One setting as a full-width row, label on the left and its control on the right, as in an options list.
## Returns the right-hand box: add the control there.
static func setting_row(parent: Control, text: String) -> HBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", box(Color(C.raised, 0.75), NONE, 3, 4))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var line := row(panel, 12)
	var name_label := label(line, text)
	name_label.add_theme_font_override("font", font(TEXT_BOLD_FONT))
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var holder := row(line, 8)
	holder.alignment = BoxContainer.ALIGNMENT_END
	holder.custom_minimum_size.x = 200 if panel.is_inside_tree() and is_compact(panel.get_viewport_rect().size) else 300
	return holder


## Side-by-side cards of equal share, stacked in small windows. parent must be in the tree. Returns their boxes.
static func columns(parent: Control, count: int) -> Array[VBoxContainer]:
	var holder := BoxContainer.new()  # not an HBoxContainer: its orientation switches
	holder.add_theme_constant_override("separation", 20)
	parent.add_child(holder)
	var boxes: Array[VBoxContainer] = []
	for i in count:
		var inner := card(holder)
		inner.add_theme_constant_override("separation", 10)
		inner.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
		boxes.append(inner)
	var fit := func(): holder.vertical = is_compact(holder.get_viewport().get_visible_rect().size)
	fit.call()
	var viewport := holder.get_viewport()
	viewport.size_changed.connect(fit)
	holder.tree_exiting.connect(func(): viewport.size_changed.disconnect(fit))
	return boxes


## A text field with its caption above and an optional unit inside it, on the right (the unit label is the
## field's first child). parent must be in the tree.
static func field(parent: Control, caption: String, placeholder: String, unit := "") -> LineEdit:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 2)
	parent.add_child(column)
	label(column, caption, "MutedLabel")
	var input := LineEdit.new()
	input.placeholder_text = placeholder
	input.custom_minimum_size = Vector2(80, MIN_TOUCH)
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(input)
	if unit:
		var suffix := label(input, unit, "MutedLabel")
		suffix.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
		suffix.offset_left = -48
		suffix.offset_right = -12
		suffix.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		suffix.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		suffix.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var room: StyleBoxFlat = input.get_theme_stylebox("normal").duplicate()
		room.content_margin_right += 40  # typing stops short of the unit
		input.add_theme_stylebox_override("normal", room)
	return input


## A segmented choice: options as [value, text] pairs in a dark track, the chosen one lit. on_pick gets the value.
## Returns the track's row; select_segment() moves the light from code.
static func segments(parent: Control, options: Array, current: Variant, on_pick: Callable) -> HBoxContainer:
	var track := PanelContainer.new()
	var style := box(Color(C.bg, 0.8), NONE, 22, 4)
	style.content_margin_left = 4
	style.content_margin_right = 4
	track.add_theme_stylebox_override("panel", style)
	parent.add_child(track)
	var line := row(track, 4)
	for option in options:
		var node := chip(line, option[1], option[0] == current, func(_on):
			select_segment(line, option[0])  # pressing the lit one again keeps it lit
			on_pick.call(option[0]))
		node.set_meta("value", option[0])
		node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return line


## Text tabs for a title band: options as [value, text] pairs, upper case, the chosen one white and underlined.
## on_pick gets the value. Returns their row; select_segment() moves the underline from code.
static func band_tabs(band: HBoxContainer, options: Array, current: Variant, on_pick: Callable) -> HBoxContainer:
	var line := row(band, 4)
	for option in options:
		var node := Button.new()
		node.toggle_mode = true
		node.theme_type_variation = "BandTab"
		caps(node, option[1])
		node.button_pressed = option[0] == current
		node.set_meta("value", option[0])
		node.custom_minimum_size.y = MIN_TOUCH
		node.focus_mode = Control.FOCUS_NONE
		node.size_flags_vertical = Control.SIZE_SHRINK_END
		node.pressed.connect(func():
			select_segment(line, option[0])
			on_pick.call(option[0]))
		_feedback(node)
		line.add_child(node)
		_menu_focus(node)
	return line


static func select_segment(line: HBoxContainer, value: Variant) -> void:
	for node in line.get_children():
		node.set_pressed_no_signal(node.get_meta("value") == value)


## A setting that needs more than one line (a slider with its value, a hint under a switch), in the same raised box
## as setting_row(). Returns its box.
static func setting_block(parent: Control) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", box(Color(C.raised, 0.75), NONE, 3, 10))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 6)
	panel.add_child(inner)
	return inner


## A toggle chip for short filter lists; on_toggled receives the new state.
static func chip(parent: Control, text: String, on: bool, on_toggled: Callable) -> Button:
	var node := Button.new()
	node.text = text
	node.toggle_mode = true
	node.button_pressed = on
	node.theme_type_variation = "Chip"
	node.custom_minimum_size = Vector2(0, MIN_TOUCH)
	node.focus_mode = Control.FOCUS_NONE
	node.toggled.connect(on_toggled)
	_feedback(node)
	parent.add_child(node)
	_menu_focus(node)
	return node


## The week streak's flame over the top-right corner of a rider's tile; nothing without a streak.
static func tile_streak(tile: Control, weeks: int, side: int) -> void:
	if weeks:
		var flame := streak_flame(tile, weeks, side)
		flame.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_KEEP_SIZE)
		flame.position += Vector2(side * 0.35, -side * 0.15)


## A flame with the week streak in it.
static func streak_flame(parent: Control, weeks: int, side := 40) -> TextureRect:
	var flame := icon(parent, "flame-fill", C.warn, side)
	flame.size = Vector2(side, side)
	_base_icon(flame)
	var rim := icon(flame, "flame-fill", C.panel, side)  # sets it off from a yellow or orange tile
	_base_icon(rim)
	rim.show_behind_parent = true
	rim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, -3)
	var number := label(flame, str(weeks))
	number.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	number.accessibility_name = Progress.streak_line({"streak": weeks})
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number.add_theme_font_override("font", font(DISPLAY_FONT))
	number.add_theme_font_size_override("font_size", roundi(side * 0.5))
	number.add_theme_color_override("font_color", C.on_accent)
	number.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	number.offset_top = side * 0.26  # the flame's belly, not its tip
	return flame


## For an icon with something drawn on it: tints only the icon, and keeps its large picture smooth when small.
static func _base_icon(node: TextureRect) -> void:
	node.self_modulate = node.modulate
	node.modulate = Color.WHITE
	node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


## An achievement's trophy: a bronze, silver or gold cup with the achievement's icon on it, grey until earned.
static func trophy(parent: Control, id: String, earned := true, side := 60) -> TextureRect:
	var a: Array = Progress.ACHIEVEMENTS[id]
	return _award(parent, "trophy", TROPHY[a[3]] if earned else C.muted, side, Rect2(0.31, 0.125, 0.38, 0.38), func(mark: Control):
		_draw_icon(mark, "lock" if a[2] and not earned else a[4]))


## A finished route's medal: silver, with the route's shape on it (a ribbon icon once the route is deleted).
static func route_medal(parent: Control, id: String, side := 60) -> TextureRect:
	return _award(parent, "medal", TROPHY.silver, side, MEDAL_FACE, func(mark: Control):
		var shape := RouteLibrary.outline(id)  # read when first drawn, so only once the medals are looked at
		if shape.is_empty():
			_draw_icon(mark, "award")
		else:
			mark.draw_polyline(Transform2D(0.0, mark.size, 0.0, mark.size / 2.0) * shape, C.on_accent, side / 40.0, true))


## A completed monthly mission's medal: gold, with the month over the year.
static func month_medal(parent: Control, year: int, month: int, side := 60) -> TextureRect:
	return _award(parent, "medal", TROPHY.gold, side, MEDAL_FACE, func(mark: Control):
		var face := font(DISPLAY_FONT)
		for line in [["%02d" % month, 0.5, 0.28], [str(year), 0.95, 0.2]]:  # text, baseline, size
			mark.draw_string(face, Vector2(-side * 0.1, mark.size.y * line[1]), line[0], HORIZONTAL_ALIGNMENT_CENTER,
				mark.size.x + side * 0.2, roundi(side * line[2]), C.on_accent))


## A trophy or medal; draw_mark(mark) draws on its face, given as a part of the icon's square.
static func _award(parent: Control, icon_name: String, tint: Color, side: int, face: Rect2, draw_mark: Callable) -> TextureRect:
	var award := icon(parent, icon_name, tint, side)
	_base_icon(award)
	award.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var mark := Control.new()
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.size = face.size * side
	mark.position = face.position * side
	mark.draw.connect(draw_mark.bind(mark))
	award.add_child(mark)
	return award


static func _draw_icon(mark: Control, icon_name: String) -> void:
	var texture: Texture2D = load("res://assets/ui/icons/%s.svg" % icon_name)
	mark.set_meta("texture", texture)  # drawing doesn't keep it: once freed, a plain square is left
	mark.draw_texture_rect(texture, Rect2(Vector2.ZERO, mark.size), false, C.on_accent)


## Marks a choice the rider hasn't earned yet: a lock, how to earn it, and no way to pick it.
static func lock(node: Button, how: String) -> void:
	node.disabled = true
	node.icon = load("res://assets/ui/icons/lock.svg")
	node.tooltip_text = how
	node.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # how is already translated
	node.text = "%s · %s" % [node.tr(node.text), how]


## A rider's square tile: mark (their initial, or "+") on fill, with title and detail lines under it, both already
## translated where they are UI text. fill null makes the faint "add" tile. The letter and corners scale with side.
## Returns the square button.
static func rider_tile(parent: Control, mark: String, fill: Variant, title: String, detail: String, pressed: Callable,
		side := 132) -> Button:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	parent.add_child(column)
	var node := Button.new()
	node.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	node.theme_type_variation = "RiderTile"
	node.custom_minimum_size = Vector2(side, side)
	node.add_theme_font_size_override("font_size", roundi(side * 0.545))
	node.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	node.focus_mode = Control.FOCUS_NONE
	paint_tile(node, mark, fill)
	node.pressed.connect(pressed)
	_feedback(node)
	column.add_child(node)
	_menu_focus(node)
	for line in [[title, ""], [detail, "MutedLabel"]]:
		if line[0]:
			var words := label(column, line[0], line[1])
			words.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # rider names are never translated
			words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			if line[1] == "":
				words.add_theme_font_override("font", font(TEXT_BOLD_FONT))
				words.add_theme_font_size_override("font_size", 20)
	return node


## Sets a rider tile's mark and fill (null: the faint "add" tile), for a preview that follows a form.
static func paint_tile(node: Button, mark: String, fill: Variant) -> void:
	node.text = mark
	var colour: Color = fill if fill != null else Color(C.raised, 0.45)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var s := box(colour.darkened(0.15) if state == "pressed" else colour, NONE if fill != null else C.border,
			roundi(node.custom_minimum_size.x * 0.076))
		s.set_content_margin_all(0)  # text margins would stretch a small tile out of square
		node.add_theme_stylebox_override(state, s)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		node.add_theme_color_override(state, ink_on(colour) if fill != null else C.muted)


## A round colour choice, ringed while chosen. Move the ring with set_pressed_no_signal.
static func swatch(parent: Control, colour: Color, on: bool, pressed: Callable, colour_name := "") -> Button:
	var node := Button.new()
	node.accessibility_name = TranslationServer.translate(colour_name)
	node.toggle_mode = true
	node.button_pressed = on
	node.custom_minimum_size = Vector2(MIN_TOUCH, MIN_TOUCH)
	node.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		node.add_theme_stylebox_override(state, box(colour, C.text if state.ends_with("pressed") else NONE, MIN_TOUCH / 2))
	node.pressed.connect(pressed)
	_feedback(node)
	parent.add_child(node)
	_menu_focus(node)
	return node


## "anna berg van dijk" gives "AB": the first letters of the first two words. Rider data, never translated.
static func initials(rider_name: String) -> String:
	var words := Array(rider_name.split(" ", false).slice(0, 2))
	return "".join(words.map(func(w: String): return w[0])).to_upper()


## The rider's tile at button size, with their initials on their colour; hovering it shows the full name.
static func avatar(parent: Control, rider_name: String, pressed: Callable, fill: Color) -> Button:
	var node := rider_tile(parent, initials(rider_name), fill, "", "", pressed, MIN_TOUCH)
	node.tooltip_text = rider_name
	node.accessibility_name = rider_name
	node.theme_type_variation = "Avatar"
	return node


## kind: "ok", "warn", "error" or "muted".
static func status(parent: Control, text: String, kind := "muted") -> Label:
	return label(parent, text, {"ok": "OkLabel", "warn": "WarnLabel", "error": "ErrorLabel"}.get(kind, "MutedLabel"))


static func section(parent: Control, title: String) -> Label:
	return label(parent, title, "SectionLabel")


## A card: rounded panel holding a vertical box, which is returned. hud cards are translucent over 3D.
static func card(parent: Control, hud := false) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = "HudPanel" if hud else ""
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN  # keep its own height in a row of cards
	parent.add_child(panel)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 6)
	panel.add_child(inner)
	return inner


static func row(parent: Control, separation := 12) -> HBoxContainer:
	var node := HBoxContainer.new()
	node.add_theme_constant_override("separation", separation)
	parent.add_child(node)
	return node


static func slider(parent: Control, value: float, step: float, on_changed: Callable) -> HSlider:
	var node := HSlider.new()
	node.custom_minimum_size = Vector2(240, MIN_TOUCH)
	node.step = step
	node.value = value
	node.value_changed.connect(on_changed)
	parent.add_child(node)
	return node


## A number with a small label above and a unit suffix. Call .set_value(text) on the result.
class Metric extends RefCounted:
	var value: Label
	var unit: Label
	var sub: Label
	var caption: Label

	func set_value(text: String) -> void:
		value.text = text


## icon (one of assets/ui/icons) sits before the caption, tinted.
static func metric(parent: Control, caption: String, unit: String, variation := "MetricLabel", icon_name := "",
		tint: Color = C.muted) -> Metric:
	var m := Metric.new()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", -4)
	parent.add_child(column)
	var head: Control = column
	if icon_name:
		head = row(column, 5)
		icon(head, icon_name, tint, 16)
	m.caption = label(head, caption, "MutedLabel")
	m.caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var line := row(column, 4)
	line.alignment = BoxContainer.ALIGNMENT_BEGIN
	m.value = label(line, "–", variation)
	m.unit = label(line, unit, "MutedLabel")
	m.unit.size_flags_vertical = Control.SIZE_SHRINK_END
	align_unit.call_deferred(m.value, m.unit)  # once the screen has its theme
	m.sub = label(column, "", "MutedLabel")
	m.sub.visible = false
	return m


## Dark or light text, whichever contrasts more with fill (WCAG ratio), for text on a coloured tile.
static func ink_on(fill: Color) -> Color:
	var l := func(c: Color) -> float: return c.srgb_to_linear().get_luminance() + 0.05
	return C.on_accent if l.call(fill) / l.call(C.on_accent) > l.call(C.text) / l.call(fill) else C.text


## Lifts unit so its baseline meets value's: a row aligns label bottoms, and a bigger font has a deeper descent.
## Call again after changing value's theme_type_variation.
static func align_unit(value: Label, unit: Label) -> void:
	if not is_instance_valid(value) or not is_instance_valid(unit):
		return  # the screen closed before the deferred call ran
	var lift := value.get_theme_font("font").get_descent(value.get_theme_font_size("font_size")) \
		- unit.get_theme_font("font").get_descent(unit.get_theme_font_size("font_size"))
	var box := StyleBoxEmpty.new()
	box.content_margin_bottom = maxf(lift, 0.0)
	unit.add_theme_stylebox_override("normal", box)


static func error_label(parent: Control) -> Label:
	var node := label(parent, "", "ErrorLabel")
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return node


## Asks before a destructive action: a modal with the question, Cancel (focused) and ok_text in red.
static func confirm(parent: Node, text: String, ok_text: String, on_ok: Callable) -> void:
	var m := modal(parent, ok_text, text)
	m.add_button("Cancel", "normal", Callable())
	m.add_button(ok_text, "danger", on_ok)


## A themed modal over a dim shade that blocks the screen: title band, body text, then buttons added with
## add_button(). Esc calls on_cancel (by default: just close). Pops in, and fades out on close().
static func modal(parent: Node, title: String, body_text := "") -> Modal:
	var m := Modal.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_STOP
	m.theme = theme()
	parent.add_child(m)
	m.trap_focus()
	var shade := ColorRect.new()
	shade.color = Color(C.bg, 0.78)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.add_child(center)
	var card := PanelContainer.new()
	var style := box(C.panel, NONE, 4, 0, 0.0, true)
	style.content_margin_left = 0
	style.content_margin_right = 0
	card.add_theme_stylebox_override("panel", style)
	center.add_child(card)
	m.card = card
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 0)
	card.add_child(stack)
	title_band(stack, title).get_child(0).theme_type_variation = "SectionLabel"
	var inner := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		inner.add_theme_constant_override("margin_" + side, 24)
	stack.add_child(inner)
	m.body = VBoxContainer.new()
	m.body.add_theme_constant_override("separation", 14)
	inner.add_child(m.body)
	if body_text:
		var words := label(m.body, body_text)
		words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.custom_minimum_size.x = 360
	m.buttons = row(m.body, 12)
	m.buttons.alignment = BoxContainer.ALIGNMENT_END
	var esc := EscCatcher.new()
	esc.on_cancel = func(): m.on_cancel.call() if m.on_cancel.is_valid() else m.close()
	m.add_child(esc)
	m.fit.call_deferred()
	m.pop_in(shade)
	return m


class Modal extends Control:
	var card: Control
	var body: VBoxContainer
	var buttons: HBoxContainer
	## Called by Esc instead of close() when set. Where closing without a choice means something, it lives here.
	var on_cancel: Callable
	var _focus: Button
	var _blocked: Array[Control] = []
	var _focus_before: Control  # gets the focus back on close

	## Keys must not reach the screen behind: a focused button there would also lift over the modal (z_index).
	func trap_focus() -> void:
		_focus_before = get_viewport().gui_get_focus_owner()
		var node: Node = self
		while node.get_parent():
			for other in node.get_parent().get_children():
				if other != node and other is Control and other.focus_behavior_recursive == Control.FOCUS_BEHAVIOR_INHERITED:
					other.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
					_blocked.append(other)
			node = node.get_parent()
		tree_exiting.connect(_release_focus_trap)

	func _release_focus_trap() -> void:
		for other in _blocked:
			if is_instance_valid(other):
				other.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
		if not _blocked.is_empty() and is_instance_valid(_focus_before) and _focus_before.is_visible_in_tree():
			_focus_before.grab_focus.call_deferred(UI.pointing)
		_blocked.clear()

	## kind: "primary" (yellow, focused), "danger" (red) or "normal". The button closes the modal, then calls
	## on_press if it is valid; with closes false, on_press closes it itself (once a form is accepted).
	func add_button(text: String, kind: String, on_press: Callable, closes := true) -> Button:
		var b := UI.button(buttons, text, func():
			if closes:
				close()
			if on_press.is_valid():
				on_press.call())
		b.theme_type_variation = {"primary": "PrimaryButton", "danger": "DangerButton"}.get(kind, "")
		b.focus_mode = Control.FOCUS_ALL
		if _focus == null or (kind == "primary" and _focus.theme_type_variation != "PrimaryButton"):
			_focus = b  # the main choice, else the first one: Cancel before a destructive action
		_focus.grab_focus.call_deferred(UI.pointing)
		return b

	## Keeps the card inside small windows.
	func fit() -> void:
		var room := get_viewport_rect().size.x - 32.0
		card.custom_minimum_size.x = minf(520.0, room)
		for words in body.get_children():
			if words is Label:
				words.custom_minimum_size.x = minf(360.0, room - 48.0)

	func pop_in(shade: CanvasItem) -> void:
		modulate.a = 0.0
		var t := UI.tween(self)
		t.tween_property(self, "modulate:a", 1.0, UI.SLOW if UI.motion_ok(self) else UI.FAST)
		if UI.motion_ok(self):
			card.pivot_offset = Vector2.ZERO
			card.resized.connect(func(): card.pivot_offset = card.size / 2.0)
			card.scale = Vector2(0.96, 0.96)
			t.parallel().tween_property(card, "scale", Vector2.ONE, UI.SLOW)

	func close() -> void:
		if is_queued_for_deletion() or has_meta("closing"):
			return
		set_meta("closing", true)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_release_focus_trap()  # the screen takes keys again while this fades out
		var t := UI.tween(self).set_ease(Tween.EASE_IN)
		t.tween_property(self, "modulate:a", 0.0, UI.BASE if UI.motion_ok(self) else UI.FAST / 2.0)
		t.tween_callback(queue_free)


static func go(tree: SceneTree, scene: String) -> void:
	if _going:
		return
	_going = true
	var cover := _cover_for(tree)
	cover.mouse_filter = Control.MOUSE_FILTER_STOP
	cover.visible = true
	var ride := scene == "free_ride"
	_loading.visible = ride
	if ride:
		if not WorkoutLibrary.selected.is_empty():
			_loading_title.text = WorkoutLibrary.selected.name
		elif RouteLibrary.selected:
			_loading_title.text = RouteLibrary.selected.name
		else:
			_loading_title.text = _loading_title.tr("Free ride")
		_loading_stage.text = ""
		_loading_bar.value = 0.0
	var half := BASE if motion_ok() else FAST / 2.0
	var reveal := FAST if motion_ok() else FAST / 2.0
	var fade := tween(cover).set_ease(Tween.EASE_IN)
	fade.tween_property(cover, "modulate:a", 1.0, half)
	fade.tween_callback(func():
		if ride:
			await tree.process_frame  # draw the loading content before the scene change blocks
		var err := tree.change_scene_to_file("res://scenes/%s.tscn" % scene)
		if err != OK:
			push_error("Cannot open %s: %s" % [scene, error_string(err)])
			_uncover(cover, 0.0)
		else:
			tree.scene_changed.connect(func():
				var world := tree.current_scene
				if world and world.has_signal("loaded") and not world.is_loaded:  # the ride world builds over several frames
					world.load_progress.connect(_show_progress)
					world.loaded.connect(func(): _uncover(cover, reveal), CONNECT_ONE_SHOT)
				else:
					# a quick reveal, so the new screen's own entrance (see _enter) is what the rider sees arriving
					_uncover(cover, reveal), CONNECT_ONE_SHOT))


static func _show_progress(fraction: float, stage: String) -> void:
	_loading_stage.text = stage
	if motion_ok():
		tween(_loading_bar).tween_property(_loading_bar, "value", fraction, FAST)
	else:
		_loading_bar.value = fraction


static func _uncover(cover: ColorRect, duration: float) -> void:
	var fade := tween(cover)
	fade.tween_property(cover, "modulate:a", 0.0, duration)
	fade.tween_callback(func():
		cover.visible = false
		cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_loading.visible = false
		_going = false)


## The full-screen navy cover used by go(). It lives on the root, so it survives scene changes.
static func _cover_for(tree: SceneTree) -> ColorRect:
	if is_instance_valid(_cover):
		return _cover
	var layer := CanvasLayer.new()
	layer.layer = 128
	tree.root.add_child(layer)
	_cover = ColorRect.new()
	_cover.color = C.bg
	_cover.modulate.a = 0.0
	_cover.visible = false
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_cover)
	_loading = CenterContainer.new()
	_loading.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loading.theme = theme()  # a CanvasLayer is out of the window theme's reach
	_loading.visible = false
	_cover.add_child(_loading)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	_loading.add_child(column)
	_loading_title = label(column, "", "TitleLabel")
	_loading_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading_bar = ProgressBar.new()
	_loading_bar.max_value = 1.0
	_loading_bar.step = 0.0
	_loading_bar.show_percentage = false
	_loading_bar.custom_minimum_size = Vector2(320, 8)
	_loading_bar.add_theme_stylebox_override("background", box(C.raised, NONE, 4, 0))
	_loading_bar.add_theme_stylebox_override("fill", box(C.accent, NONE, 4, 0))
	column.add_child(_loading_bar)
	_loading_stage = label(column, "", "MutedLabel")
	_loading_stage.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return _cover


## "–" for absent values, else the value formatted with pattern.
static func num(value: Variant, pattern := "%d") -> String:
	return "–" if value == null else pattern % (roundi(value) if pattern == "%d" else value)

