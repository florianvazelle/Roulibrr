extends RefCounted


## A climbing switchback: 200 m north at 8 %, a 15 m-radius turn, 200 m back south 30 m to the east, still climbing.
static func switchback() -> Route:
	var route := Route.new()
	route.name = "Switchback"
	route.has_elevation = false  # it sets pos only
	var leg := 200.0
	var arc := PI * 15.0
	var s := 0.0
	while s <= 2.0 * leg + arc:
		var p: Vector3
		if s < leg:
			p = Vector3(0.0, 0.0, -s)
		elif s < leg + arc:
			var a := (s - leg) / 15.0
			p = Vector3(15.0 - 15.0 * cos(a), 0.0, -leg - 15.0 * sin(a))
		else:
			p = Vector3(30.0, 0.0, -leg + (s - leg - arc))
		p.y = 0.08 * s
		route.pos.append(p)
		s += Route.STEP
	route.distance = s - Route.STEP
	return route


static func areas_of(route: Route, area: String) -> Array[String]:
	var areas: Array[String] = []
	for c in ceili(route.pos.size() / float(Areas.CHUNK_SAMPLES)):
		areas.append(area)
	return areas


func test_heights_repeat(t) -> void:
	var route := Route.generated(5)
	var areas := Areas.along(route)
	var first := []
	for i in range(0, 600, 37):
		for offset in [-140.0, -19.0, 5.0, 42.0, 400.0]:
			first.append(Terrain.height(route, areas, i, offset))
	Terrain.height(switchback(), areas_of(switchback(), "forest"), 3, 20.0)  # another route in between
	var again := []
	for i in range(0, 600, 37):
		for offset in [-140.0, -19.0, 5.0, 42.0, 400.0]:
			again.append(Terrain.height(route, areas, i, offset))
	t.check(first == again, "the same route gives the same heights")
	t.check(Terrain.height(route, areas, 100, 42.0) != Terrain.height(Route.generated(6), Areas.along(Route.generated(6)), 100, 42.0),
		"another route has other hills")


func test_shoulder_at_road_level(t) -> void:
	var route := Route.generated(5)
	var areas := areas_of(route, "mountain")
	for i in range(0, 2000, 13):
		for offset in [3.0, 3.3, 3.6, -3.0, -3.6]:
			t.check(Terrain.height(route, areas, i, offset) == 0.0, "shoulder off road level at %d, %.1f m" % [i, offset])
		var ditch := Terrain.height(route, areas, i, Terrain.DITCH)
		t.check(ditch <= -0.3 and ditch >= -0.6, "ditch %.2f m deep at %d" % [ditch, i])


func test_hairpin_ground_below_other_leg(t) -> void:
	var route := switchback()
	var areas := areas_of(route, "mountain")
	var checked := 0
	for i in route.pos.size():
		for column in Terrain.COLUMNS:
			for side in [-1.0, 1.0]:
				var at := Scenery.point(route, i, side * column)
				at.y = route.pos[i].y + Terrain.height(route, areas, i, side * column)
				var own := Vector2(route.pos[i].x - at.x, route.pos[i].z - at.z).length()
				for j in route.pos.size():
					var off := Vector2(route.pos[j].x - at.x, route.pos[j].z - at.z).length()
					if off < Terrain.SHOULDER and off < own - 1.0:  # under the other leg's road or shoulder
						checked += 1
						t.check(at.y <= route.pos[j].y - Terrain.GAP + 0.001,
							"ground %.2f m under the road at sample %d, from %d at %.0f m" % [at.y - route.pos[j].y, j, i, side * column])
	t.check(checked > 0, "some ground lies under the other leg")


func test_mountain_rises_above_road(t) -> void:
	var route := Route.generated(5)
	var above := 0.0
	for i in range(0, 500, 5):
		for column in Terrain.COLUMNS:
			above = maxf(above, Terrain.height(route, areas_of(route, "mountain"), i, column))
	t.check(above > 5.0, "a mountain stretch rises above the road, highest %.1f m" % above)
	var fields := 0.0
	for i in range(0, 500, 5):
		for column in Terrain.COLUMNS.slice(0, 12):  # up to 90 m, before the horizon growth
			fields = maxf(fields, Terrain.height(route, areas_of(route, "fields"), i, column))
	t.check(fields <= Areas.DEFS.fields.rise + 0.001, "fields rise at most %.0f m, got %.1f" % [Areas.DEFS.fields.rise, fields])


## The land with no road at an offset, as Terrain.height blends into it.
static func land(route: Route, areas: Array[String], i: int, offset: float) -> float:
	var at := Scenery.point(route, i, offset)
	return Terrain._land(route, areas, i, absf(offset), at, clampf(Terrain._noise.get_noise_2d(at.x, at.z) / 0.6, -1.0, 1.0))


func test_cuttings_and_embankments(t) -> void:
	var route := Route.generated(5)
	for area in ["mountain", "fields"]:
		var areas := areas_of(route, area)
		var faces := 0
		var crossings := 0
		for offset in [-28.0, -19.0, -13.0, -9.0, 9.0, 13.0, 19.0, 28.0]:
			var last := NAN
			var last_land := 0.0
			for i in range(0, 3000):
				if Terrain.clearance(route, i, signf(offset)) < absf(offset):  # held under another part of the route
					last = NAN
					continue
				var h := Terrain.height(route, areas, i, offset)
				var full := land(route, areas, i, offset)
				if absf(offset) > 9.0:  # at 9 m and nearer the ditch still counts
					t.check(absf(h) <= absf(full) + 0.001 and h * full >= 0.0,
						"%s: %.2f m at %d, %.0f m out, past the land's %.2f" % [area, h, i, offset, full])
				if area == "mountain" and absf(offset) == 13.0 and full >= 5.0 and Terrain._street[i] == 0.0:
					faces += 1
					t.check(h >= 3.0, "a cutting reaches 3 m by 13 m out at %d: %.2f" % [i, h])
				if not is_nan(last) and last_land * full < 0.0:
					crossings += 1
					t.check(absf(h - last) <= absf(full - last_land) + 0.001, "%s: no step where the land crosses the road at %d" % [area, i])
				last = h
				last_land = full
		t.check(crossings > 0 and (faces > 0 or area == "fields"), "%s: %d cuttings, %d crossings seen" % [area, faces, crossings])


func test_village_streets_are_level(t) -> void:
	var route := RouteLibrary.load_route("chianti")
	var areas := Areas.along(route)
	var villages := Areas.villages(route)
	t.check(not villages.is_empty(), "Chianti has villages")
	var faces := 0
	for v in villages:
		for i in range(v.start, v.end + 1):
			for side in [-1.0, 1.0]:
				if Terrain.clearance(route, i, side) >= 9.0 and Terrain._caps_at(route, i, side)[Terrain.COLUMNS.find(9.0)] == INF:
					var h := Terrain.height(route, areas, i, side * 9.0)
					t.check(absf(h) <= 1.0, "street ground %.2f m at %d" % [h, i])
		for i in range(v.end + 10, mini(v.end + 40, route.pos.size())):
			var full := absf(land(route, areas, i, 13.0))
			if full > 2.0 and Terrain.clearance(route, i, 1.0) >= 13.0 and Terrain._caps_at(route, i, 1.0)[Terrain.COLUMNS.find(13.0)] == INF:
				faces += 1
				t.check(absf(Terrain.height(route, areas, i, 13.0)) > 0.7 * minf(full, Terrain.FACE_MAX), "the face is back at %d" % i)
	t.check(faces > 0, "faces seen after a village")


func test_tree_line(t) -> void:
	var ventoux := RouteLibrary.load_route("mont-ventoux")
	t.check(absf(Terrain.tree_line(ventoux) - 1923.0) < 2.0, "tree line at Ventoux: %.0f m" % Terrain.tree_line(ventoux))
	var top := Array(ventoux.ele).find(Array(ventoux.ele).max())
	t.check(absf(Terrain.above_tree_line(ventoux, top, 5.0) - (ventoux.ele[top] + 5.0 - Terrain.tree_line(ventoux))) < 0.01, "metres above it")
	t.check(Terrain.above_tree_line(Route.generated(5), 10, 0.0) == Terrain.NO_ALTITUDE, "none on the generated road")
	var flat := Route.from_points([[85.0, 6.0, null], [85.01, 6.0, null]], "Flat")
	t.check(Terrain.tree_line(flat) == 600.0, "600 m at the least")
	t.check(Terrain.above_tree_line(flat, 0, 0.0) == Terrain.NO_ALTITUDE, "none without elevation")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var kept := 0
	for k in 200:
		t.check(not Terrain.tree_grows(k * 5.0, rng), "no tree above the line")
		kept += 1 if Terrain.tree_grows(-100.0, rng) else 0
	t.check(kept > 60 and kept < 140, "about half the trees 100 m below it: %d of 200" % kept)
	var state := rng.state
	t.check(Terrain.tree_grows(-201.0, rng) and Terrain.tree_grows(Terrain.NO_ALTITUDE, rng), "all of them lower down")
	t.check(rng.state == state, "lower routes keep their scenery: no random number drawn")


## Road points (centre and edges) of another stretch that the ground strip's triangles pass over, as {sample: metres}.
## Only ground from HILLS out counts: where a route rides the same road twice, the shoulders themselves overlap.
static func covered_road(route: Route, areas: Array[String]) -> Dictionary:
	const CELL := 25.0
	var points := {}
	for j in route.pos.size():
		for offset in [-3.0, 0.0, 3.0]:
			var p := Scenery.edge(route, j, offset)
			var cell := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
			if not points.has(cell):
				points[cell] = []
			points[cell].append([j, p])
	var columns := Terrain.COLUMNS.filter(func(c): return c >= Terrain.HILLS)
	var covered := {}
	for side in [-1.0, 1.0]:
		var last: Array[Vector3] = []
		for i in route.pos.size():
			var row: Array[Vector3] = []
			for c in columns:
				row.append(Scenery.point(route, i, side * c) + Vector3.UP * Terrain.height(route, areas, i, side * c))
			for k in columns.size() - 1 if not last.is_empty() else 0:
				for tri in [[last[k], row[k], last[k + 1]], [last[k + 1], row[k], row[k + 1]]]:
					var flat := PackedVector2Array(tri.map(func(v): return Vector2(v.x, v.z)))
					var box := Rect2(flat[0], Vector2.ZERO).expand(flat[1]).expand(flat[2])
					for x in range(floori(box.position.x / CELL), floori(box.end.x / CELL) + 1):
						for z in range(floori(box.position.y / CELL), floori(box.end.y / CELL) + 1):
							for point in points.get(Vector2i(x, z), []):
								var p: Vector3 = point[1]
								if absi(point[0] - i) <= Terrain.OWN_SAMPLES or not Geometry2D.point_is_inside_triangle(Vector2(p.x, p.z), flat[0], flat[1], flat[2]):
									continue
								var hit = Plane(tri[0], tri[1], tri[2]).intersects_ray(p + Vector3.UP * 5000.0, Vector3.DOWN)
								if hit != null and hit.y > p.y + 0.05:
									covered[point[0]] = maxf(covered.get(point[0], 0.0), hit.y - p.y)
			last = row
	return covered


func test_ground_never_covers_another_road(t) -> void:
	var alpe := RouteLibrary.load_route("alpe-dhuez")
	var chianti := RouteLibrary.load_route("chianti")  # it has U-turns between two samples
	Terrain._prepare(chianti)
	t.check(Terrain._caps_at(chianti, 1298, -1.0)[Terrain.FIRST_HILL] == INF, "the way back along the same road doesn't hold down its bank")
	for i in chianti.pos.size():
		for side in [-1.0, 1.0]:
			if Terrain._caps_at(chianti, i, side)[Terrain.COLUMNS.find(9.0)] == INF:
				continue
			var nearest := INF
			for j in chianti.pos.size():
				if absi(j - i) >= Terrain.OWN_SAMPLES:
					nearest = minf(nearest, Vector2(chianti.pos[j].x - chianti.pos[i].x, chianti.pos[j].z - chianti.pos[i].z).length())
			t.check(nearest < 40.0, "the ground beside sample %d is held down by a road %.0f m away" % [i, nearest])
	for route: Route in [switchback(), alpe]:
		var covered := covered_road(route, areas_of(route, "mountain"))
		t.check(covered.is_empty(), "%s: ground over the road at %d samples, up to %.1f m" % [route.name, covered.size(), 0.0 if covered.is_empty() else covered.values().max()])
