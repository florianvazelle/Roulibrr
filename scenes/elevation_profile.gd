class_name ElevationProfile
extends Control
## The route's elevation as a filled line, with the rider's position.
## from/to show only part of the route (to < 0: its end); by_grade colours each column by steepness.
## Climbs with a category are tinted and carry a badge with it.

const POINTS := 300
const GRADE_COLUMNS := 30
const BADGE_HEIGHT := 16.0
const BADGE_FONT_SIZE := 14
const SCALE_WIDTH := 52.0
const SCALE_HEIGHT := 18.0
## Zone colours by climb category, without the green of the graph itself.
const CATEGORY_COLOURS := {"4": WorkoutGraph.ZONES[1][1], "3": WorkoutGraph.ZONES[3][1], "2": WorkoutGraph.ZONES[4][1],
	"1": WorkoutGraph.ZONES[5][1], "HC": WorkoutGraph.ZONES[6][1]}

var route: Route:
	set(value):
		route = value
		_describe()
		queue_redraw()
var distance := 0.0:
	set(value):
		distance = value
		queue_redraw()
var from := 0.0
var to := -1.0:
	set(value):
		if value != to:
			to = value
			_describe()
var by_grade := false
var show_scale := false  # altitudes on the left and distances below, set before the route
var miles := false  # the distances in miles instead of km


func _init() -> void:
	accessibility_name = TranslationServer.translate("Elevation profile")
	custom_minimum_size = Vector2(300, 80)


func _draw() -> void:
	if route == null:
		return
	var wide := _wide()
	draw_set_transform(Vector2(size.x - wide, 0))  # x runs from the scale's right edge
	var end := _end()
	var length := maxf(end - from, 1.0)
	var low := INF
	var high := -INF
	for i in POINTS + 1:
		var e := route.ele_at(from + length * i / POINTS)
		low = minf(low, e)
		high = maxf(high, e)
	var span := maxf(high - low, 50.0)
	if show_scale:
		_draw_scale(low, span)
	var line := PackedVector2Array([Vector2(0, _high())])
	for i in POINTS + 1:
		var d := from + length * i / POINTS
		line.append(Vector2(wide * i / POINTS, _high() * (1.0 - (route.ele_at(d) - low) / span * 0.9)))
	line.append(Vector2(wide, _high()))
	if by_grade:  # GRADE_COLUMNS bands, each coloured by its average grade, so sample noise doesn't flicker
		var per := POINTS / GRADE_COLUMNS
		for k in GRADE_COLUMNS:
			var band := line.slice(1 + k * per, 2 + (k + 1) * per)
			var grade := (route.ele_at(from + length * (k + 1) / GRADE_COLUMNS) - route.ele_at(from + length * k / GRADE_COLUMNS)) \
				/ (length / GRADE_COLUMNS) * 100.0
			band.insert(0, Vector2(band[0].x, _high()))
			band.append(Vector2(band[-1].x, _high()))
			draw_colored_polygon(band, grade_colour(grade))
	else:
		draw_colored_polygon(line, Color(UI.C.brand_dark, 0.8))
		for c in _categorised():
			var first := clampi(int((c.start - from) / length * POINTS), 0, POINTS - 1)
			var last := clampi(ceili((c.end - from) / length * POINTS), first + 1, POINTS)
			var stretch := line.slice(1 + first, 2 + last)
			stretch.insert(0, Vector2(stretch[0].x, _high()))
			stretch.append(Vector2(stretch[-1].x, _high()))
			draw_colored_polygon(stretch, CATEGORY_COLOURS[c.category].darkened(0.35))
	var font := UI.font(UI.TEXT_BOLD_FONT)
	for b in badges():
		draw_style_box(UI.box(CATEGORY_COLOURS[b.category], UI.C.bg, 4, 0), b.rect)
		draw_string(font, Vector2(b.rect.position.x, b.rect.end.y - 3.0), b.category, HORIZONTAL_ALIGNMENT_CENTER, b.rect.size.x,
			BADGE_FONT_SIZE, UI.C.on_accent)
	var x := wide * clampf((distance - from) / length, 0.0, 1.0)
	draw_line(Vector2(x, 0), Vector2(x, _high()), UI.C.text, 2.0)


## Width left for the graph beside the scale.
func _wide() -> float:
	return size.x - (SCALE_WIDTH if show_scale else 0.0)


func _high() -> float:
	return size.y - (SCALE_HEIGHT if show_scale else 0.0)


## Round altitudes, each with a line across the graph, and round distances under it.
func _draw_scale(low: float, span: float) -> void:
	var step := scale_step(span, [10.0, 20.0, 50.0, 100.0, 200.0, 500.0, 1000.0], 4.0)
	var at := ceilf(low / step) * step
	while at <= low + span:
		var y := _high() * (1.0 - (at - low) / span * 0.9)
		draw_line(Vector2(0, y), Vector2(_wide(), y), Color(UI.C.muted, 0.35), 1.0)
		draw_string(UI.font(UI.TEXT_FONT), Vector2(-SCALE_WIDTH, clampf(y + 5.0, 11.0, _high() - 1.0)), "%d m" % at,
			HORIZONTAL_ALIGNMENT_RIGHT, SCALE_WIDTH - 6.0, 13, UI.C.muted)
		at += step
	var unit := RiderProfile.M_PER_MI if miles else 1000.0
	var length := (_end() - from) / unit
	step = scale_step(length, [1.0, 2.0, 5.0, 10.0, 20.0, 50.0, 100.0, 200.0], 6.0)
	at = step
	while at <= length:
		var x := at / length * _wide()
		draw_line(Vector2(x, _high()), Vector2(x, _high() + 4.0), UI.C.muted, 1.0)
		draw_string(UI.font(UI.TEXT_FONT), Vector2(minf(x - 30.0, _wide() - 60.0), size.y - 1.0), "%d %s" % [at, "mi" if miles else "km"],
			HORIZONTAL_ALIGNMENT_RIGHT if x > _wide() - 30.0 else HORIZONTAL_ALIGNMENT_CENTER, 60.0, 13, UI.C.muted)
		at += step


## The smallest of steps that cuts span into at most parts, else twice the largest.
static func scale_step(span: float, steps: Array, parts: float) -> float:
	for step in steps:
		if span / step <= parts:
			return step
	return steps[-1] * 2.0


func _end() -> float:
	return route.distance if to < 0.0 else to


## The climbs in the shown part that have a category, as [{start, end, gain, category}] in route order.
func _categorised() -> Array:
	var kept := []
	for c in route.climbs():
		var category := Route.climb_category(c.gain)
		if category != "" and c.end > from and c.start < _end():
			kept.append(c.merged({"category": category}))
	return kept


## Where the category badges go, as [{category, rect}]. When two would overlap, the harder climb keeps its badge.
func badges() -> Array:
	var climbs := _categorised()
	climbs.sort_custom(func(a, b): return a.gain > b.gain)
	var placed := []
	for c in climbs:
		var width := 24.0 if c.category == "HC" else BADGE_HEIGHT
		var middle: float = ((c.start + c.end) / 2.0 - from) / maxf(_end() - from, 1.0) * _wide()
		var rect := Rect2(clampf(middle - width / 2.0, 0.0, maxf(_wide() - width, 0.0)), _high() - BADGE_HEIGHT - 1.0, width, BADGE_HEIGHT)
		if by_grade:  # one climb: its low start leaves the top left corner empty
			rect.position = Vector2.ZERO
		if placed.all(func(p): return not p.rect.grow(1.0).intersects(rect)):
			placed.append({"category": c.category, "rect": rect})
	return placed


func _describe() -> void:
	var categories := [] if route == null else _categorised().map(func(c): return c.category)
	accessibility_description = "" if categories.is_empty() \
		else TranslationServer.translate("Climb categories: %s") % ", ".join(categories)


## Green under 3 %, yellow under 6 %, orange under 9 %, red above (the workout zone colours).
static func grade_colour(grade: float) -> Color:
	var zones := WorkoutGraph.ZONES
	return zones[2][1] if grade < 3.0 else zones[3][1] if grade < 6.0 else zones[4][1] if grade < 9.0 else zones[5][1]
