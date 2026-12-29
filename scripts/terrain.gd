class_name Terrain
## Ground height beside the road, from the route alone: a gravel shoulder at road level, a ditch, then hills that
## may rise above the road (banks and cuts) or fall away. Kept apart from FreeRideWorld so tests can read it.

## Ground columns on each side, offsets from the road centre (m): the road edge, the shoulder, the ditch, then out
## to the far edge of the terrain.
const COLUMNS := [3.0, 3.6, 4.5, 6.0, 7.5, 9.0, 13.0, 19.0, 28.0, 42.0, 62.0, 90.0, 140.0, 220.0, 400.0]
const SHOULDER := 3.6
const DITCH := 4.5
const HILLS := 6.0  # hills start here, reaching full height by FULL
const FULL := 30.0
## Beside a built road the land meets it in a face, a cutting up or an embankment down, at most FACE_MAX high (m);
## the height left over blends in by FULL. The approach follows VeloPopuli's height.rs (GPLv3,
## github.com/pepperstm/velopopuli), with lower faces because the packs' 90 m grid is coarser.
const FACE_MAX := 5.0
const FILL_SLOPE := 0.67  # an embankment's rise over run, about 34 degrees; a cutting's is Areas.DEFS "cut"
const STREET_FADE := 5  # samples over which faces fade out before a village street and back in after it
const NEAR := 90.0  # beyond this, hills grow with distance, for a deeper horizon
## Within this far of another part of the route (m), the ground stays below that road by GAP, rising at most 1 m
## per metre from 6 m off it, so a hairpin's upper road always sits on a slope.
const OTHER_ROAD := 20.0
const GAP := 0.5
const OWN_SAMPLES := 3  # parts of the route nearer than this along it are the same stretch, not another
const RUN_REACH := 220.0  # m
const ROAD_REACH := 4.0  # half a road with its shoulder
const WIDE_CELL := 100.0
const FIRST_HILL := 3  # the column at HILLS
## Real ground from map packs (real-terrain): the gap between the pack's heights and the route's own elevation is
## smoothed over OFFSET_HALF samples each way and taken out, so the real ground meets the road; coverage fades in and
## out over COVER_HALF samples where the route enters or leaves the packs; DETAIL is the noise on top of the 90 m grid.
const OFFSET_HALF := 50  # about 500 m
const COVER_HALF := 10  # about 200 m
const DETAIL := 3.0

## Altitude (after VeloPopuli too): trees thin out over TREE_FADE metres below the tree line; the terrain shader draws
## stones and snow from the metres above it. NO_ALTITUDE where a route has no coordinates or elevation.
const TREE_FADE := 200.0
const NO_ALTITUDE := -10000.0

static var _route: Route  # the route the caches below belong to
static var _noise: FastNoiseLite
static var _cells := {}  # Vector2i of a 20 m cell -> sample indices in it
static var _wide_cells := {}  # the same for WIDE_CELL cells
static var _caps := {}  # Vector2i(sample, side) -> caps per column
static var _clear := {}  # Vector2i(sample, side) -> clearance
static var _street := PackedFloat32Array()  # per sample: 1 in a village, which keeps level ground, 0 away from one
static var _offset := PackedFloat32Array()  # per sample: pack height minus route elevation, smoothed; empty with no pack
static var _cover := PackedFloat32Array()  # per sample: 0 off the packs, 1 well inside them


## Height of the ground above the road at sample i (negative below it), at a lateral offset (positive is right).
## beyond: for the level road past the route's ends, how far from the end sample.
static func height(route: Route, areas: Array[String], i: int, offset: float, beyond := Vector3.ZERO) -> float:
	_prepare(route)
	var reach := absf(offset)
	if reach <= SHOULDER:
		return 0.0
	var at := Scenery.point(route, i, offset) + beyond
	var n := clampf(_noise.get_noise_2d(at.x, at.z) / 0.6, -1.0, 1.0)  # 2-octave simplex stays within about ±0.6
	var ditch := -(0.3 + 0.3 * absf(n))
	if reach <= DITCH:
		return lerpf(0.0, ditch, (reach - SHOULDER) / (DITCH - SHOULDER))
	var natural := _land(route, areas, i, reach, at, n)
	var size := absf(natural)
	var face := minf(size, FACE_MAX) * (1.0 - _street[i])
	var slope := FILL_SLOPE
	if natural > 0.0:
		var b := Areas.blend(areas, i)
		slope = lerpf(Areas.DEFS[b.a].cut, Areas.DEFS[b.b].cut, b.t)
	var held := _smooth_min(face, slope * maxf(reach - HILLS, 0.0), 0.4 * face) + (size - face) * smoothstep(HILLS, FULL, reach)
	var h := lerpf(ditch, held * signf(natural), smoothstep(DITCH, HILLS + 3.0, reach))
	if reach > clearance(route, i, signf(offset)):
		h = minf(h, _below_other_roads(route, i, at))
	if reach >= HILLS:
		var caps := _caps_at(route, i, signf(offset))
		var k := mini(COLUMNS.bsearch(reach), COLUMNS.size() - 1)
		h = minf(h, caps[k] if reach >= COLUMNS[k] else minf(caps[k - 1], caps[k]))
		if beyond and cover(route, i) == 0.0:  # made-up hills past an end: under any road their wide triangles may span
			for j in route.by_run(0 if i == 0 else 1):
				if Vector2(route.pos[j].x - at.x, route.pos[j].z - at.z).length() < RUN_REACH:
					h = minf(h, route.pos[j].y - route.pos[i].y - GAP)
	return h


## Per ground column on one side of sample i, the highest the ground may be, relative to the road there, so that no
## triangle between this row of the mesh and the next ones passes over another part of the route (INF where none is near).
## _below_other_roads only looks around the columns themselves, which are up to 180 m apart.
static func _caps_at(route: Route, i: int, side: float) -> PackedFloat32Array:
	var key := Vector2i(i, int(side))
	if _caps.has(key):
		return _caps[key]
	var sides := {-1: PackedFloat32Array(), 1: PackedFloat32Array()}
	for s in sides:
		sides[s].resize(COLUMNS.size())
		sides[s].fill(INF)
	var here := route.pos[i]
	var origins: Array[Vector2] = []  # this row and its neighbours: a point on each, and its direction to the right
	var rights: Array[Vector2] = []
	for r in [maxi(i - 1, 0), i, mini(i + 1, route.pos.size() - 1)]:
		var right := Scenery.point(route, r, 1.0) - route.pos[r]
		origins.append(Vector2(route.pos[r].x, route.pos[r].z))
		rights.append(Vector2(right.x, right.z))
	# On a turn this sharp the quads sweep round beside both rows, so they are tested by their bounding boxes instead.
	var sharp: Array[int] = []
	for r in [0, 2]:
		if rights[r].dot(rights[1]) < 0.9:
			sharp.append(r)
	var cell := Vector2i(floori(here.x / WIDE_CELL), floori(here.z / WIDE_CELL))
	var span := ceili(COLUMNS[-1] / WIDE_CELL)
	for dx in range(-span, span + 1):
		for dz in range(-span, span + 1):
			for j: int in _wide_cells.get(cell + Vector2i(dx, dz), []):
				var cap := route.pos[j].y - here.y - GAP
				if absi(j - i) < OWN_SAMPLES:
					continue
				var p := Vector2(route.pos[j].x, route.pos[j].z)
				# Under our own road: this stretch a little further on, or the way back along the same road.
				if absf(rights[1].dot(p - origins[1])) < ROAD_REACH and absf(rights[1].cross(p - origins[1])) < 3.0 * route.step:
					continue
				for r in sharp:
					for turn_side in sides:
						var turn_caps: PackedFloat32Array = sides[turn_side]
						for k in range(FIRST_HILL + 1, COLUMNS.size()):
							var from: float = turn_side * COLUMNS[k - 1]
							var to: float = turn_side * COLUMNS[k]
							var box := Rect2(origins[1] + rights[1] * from, Vector2.ZERO).expand(origins[1] + rights[1] * to) \
								.expand(origins[r] + rights[r] * from).expand(origins[r] + rights[r] * to)
							if box.grow(ROAD_REACH).has_point(p):
								turn_caps[k - 1] = minf(turn_caps[k - 1], cap)
								turn_caps[k] = minf(turn_caps[k], cap)
						sides[turn_side] = turn_caps
				# Between this row and either neighbour, whichever way round they are (rows cross inside a bend).
				var ahead := rights[1].cross(p - origins[1])
				var between := absf(ahead) <= ROAD_REACH
				var low := rights[1].dot(p - origins[1])
				var high := low
				var fan := 1.0  # rows at an angle: the mesh's straight edges between them cut inside the columns' arcs
				for r in [0, 2]:
					if r in sharp:
						continue
					fan = maxf(fan, 2.0 / (1.0 + rights[r].dot(rights[1])))
					var beside := rights[r].cross(p - origins[r])
					if absf(beside) <= ROAD_REACH or beside * ahead <= 0.0:
						between = true
					var along := rights[r].dot(p - origins[r])
					low = minf(low, along)
					high = maxf(high, along)
				if not between:
					continue
				low = low * (fan if low < 0.0 else 1.0) - ROAD_REACH
				high = high * (fan if high > 0.0 else 1.0) + ROAD_REACH
				for s in sides:
					var near := low if s > 0 else -high
					var far := high if s > 0 else -low
					if far < HILLS or near > COLUMNS[-1]:
						continue
					var caps: PackedFloat32Array = sides[s]
					for k in range(maxi(COLUMNS.bsearch(near) - 1, FIRST_HILL), mini(COLUMNS.bsearch(far), COLUMNS.size() - 1) + 1):
						caps[k] = minf(caps[k], cap)
					sides[s] = caps
	for s in sides:
		_caps[Vector2i(i, s)] = sides[s]
	return _caps[key]


## The land at a point as it would be with no road, relative to the road at sample i: area hills from the noise n,
## or the real ground where map packs cover it.
static func _land(route: Route, areas: Array[String], i: int, reach: float, at: Vector3, n: float) -> float:
	var b := Areas.blend(areas, i)
	var rise := lerpf(Areas.DEFS[b.a].rise, Areas.DEFS[b.b].rise, b.t)
	var fall := 8.0 * Areas.hill(areas, i)
	var land := n * (rise if n > 0.0 else fall) * (1.0 + maxf(reach - NEAR, 0.0) / 200.0)
	if not _offset.is_empty() and _cover[i] > 0.0:
		var real := _real(route, i, at)
		if not is_nan(real):
			# Past NEAR, FarGround carries the real ground on and the strip dives under it: its wide columns, fanned
			# from one part of a hairpin climb, would otherwise span another part and pass over its road.
			if reach <= NEAR:
				var lake := Lakes.share(route, at)
				real += n * DETAIL * (1.0 - lake) - Lakes.BED * lake
			else:
				real -= FarGround.SINK
			land = lerpf(land, real, _cover[i])
	return land


## The smaller of a and b, with the corner between them rounded over about k.
static func _smooth_min(a: float, b: float, k: float) -> float:
	if k <= 0.0:
		return minf(a, b)
	var t := clampf(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
	return lerpf(b, a, t) - k * t * (1.0 - t)


## How far out from the centre at sample i, on one side, no other part of the route comes within OTHER_ROAD.
static func clearance(route: Route, i: int, side: float) -> float:
	_prepare(route)
	var key := Vector2i(i, int(side))
	if not _clear.has(key):
		var clear: float = COLUMNS[-1]
		for offset in COLUMNS:
			if offset >= HILLS and _below_other_roads(route, i, Scenery.point(route, i, side * offset)) < INF:
				clear = offset - 1.0
				break
		_clear[key] = clear
	return _clear[key]


## The highest the ground at a point may be, relative to the road at sample i, given the other roads around it.
static func _below_other_roads(route: Route, i: int, at: Vector3) -> float:
	var limit := INF
	var cell := Vector2i(floori(at.x / OTHER_ROAD), floori(at.z / OTHER_ROAD))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for j: int in _cells.get(cell + Vector2i(dx, dz), []):
				var off := Vector2(route.pos[j].x - at.x, route.pos[j].z - at.z).length()
				# Our own road is never nearer than the point's own offset; anything that is, is another part.
				if off < OTHER_ROAD and off < Vector2(route.pos[i].x - at.x, route.pos[i].z - at.z).length() - 1.0:
					limit = minf(limit, route.pos[j].y - route.pos[i].y - GAP + maxf(off - HILLS, 0.0))
	return limit


static func _prepare(route: Route) -> void:
	if route == _route:
		return
	_route = route
	_noise = FastNoiseLite.new()
	_noise.seed = hash(route.name)
	_noise.frequency = 1.0 / 160.0
	_noise.fractal_octaves = 2
	_cells = {}
	_clear = {}
	_wide_cells = {}
	_caps = {}
	for j in route.pos.size():
		var cell := Vector2i(floori(route.pos[j].x / OTHER_ROAD), floori(route.pos[j].z / OTHER_ROAD))
		if not _cells.has(cell):
			_cells[cell] = []
		_cells[cell].append(j)
		cell = Vector2i(floori(route.pos[j].x / WIDE_CELL), floori(route.pos[j].z / WIDE_CELL))
		if not _wide_cells.has(cell):
			_wide_cells[cell] = []
		_wide_cells[cell].append(j)
	_street = PackedFloat32Array()
	_street.resize(route.pos.size())
	for v in Areas.villages(route):
		for j in range(maxi(v.start - STREET_FADE, 0), mini(v.end + STREET_FADE + 1, route.pos.size())):
			_street[j] = maxf(_street[j], 1.0 - maxf(maxf(v.start - j, j - v.end), 0.0) / STREET_FADE)
	_prepare_real(route)


## The real ground at a local point, relative to the road at sample i; NAN where no pack has it.
static func _real(route: Route, i: int, at: Vector3) -> float:
	return pack_height(route, at) - _offset[i] - route.ele[i]


## The map packs' height at a local point (m above sea level); NAN where no pack has it.
static func pack_height(route: Route, at: Vector3) -> float:
	var metres_per_degree := Route.EARTH_RADIUS * PI / 180.0
	var lat := route.lat[0] - at.z / metres_per_degree
	var lon := route.lon[0] + at.x / (cos(deg_to_rad(route.lat[0])) * metres_per_degree)
	return RidePacks.height_at(lat, lon)


## True when map packs cover some of the route, so its ground follows real heights.
static func has_real(route: Route) -> bool:
	_prepare(route)
	return not _offset.is_empty()


## Rough altitude of the tree line at the route (m), lower away from the equator.
static func tree_line(route: Route) -> float:
	return maxf(3600.0 - 38.0 * absf(route.lat[0]), 600.0)


## Metres above the tree line of ground at a height above the road at sample i; NO_ALTITUDE where none is known.
static func above_tree_line(route: Route, i: int, h: float) -> float:
	if route.lat.is_empty() or not route.has_elevation:
		return NO_ALTITUDE
	return route.ele[i] + h - tree_line(route)


## Whether a tree grows this far above the tree line. Draws a random number only in the fade, so lower routes
## keep the same scenery.
static func tree_grows(above: float, rng: RandomNumberGenerator) -> bool:
	return above < -TREE_FADE or above < 0.0 and rng.randf() * TREE_FADE < -above


## How much of the ground at sample i follows map packs: 0 off them (or with none), 1 well inside them.
static func cover(route: Route, i: int) -> float:
	_prepare(route)
	return 0.0 if _cover.is_empty() else _cover[i]


## Add to a pack height to get local y, with the real ground fitted to the road at sample j (needs has_real).
static func real_base(route: Route, j: int) -> float:
	_prepare(route)
	return route.pos[j].y - route.ele[j] - _offset[j]


static func _prepare_real(route: Route) -> void:
	_offset = PackedFloat32Array()
	_cover = PackedFloat32Array()
	var count := route.pos.size()
	if route.lat.size() != count or count == 0:  # the generated road has no coordinates
		return
	var raw := PackedFloat32Array()
	var found := false
	for k in count:
		raw.append(RidePacks.height_at(route.lat[k], route.lon[k]) - route.ele[k])
		found = found or not is_nan(raw[k])
	if not found:
		return
	Lakes.prepare(route)
	_offset.resize(count)
	_cover.resize(count)
	# Running sums make both windows O(count), even on a 200 km route.
	var sum := PackedFloat64Array([0.0])
	var known := PackedInt32Array([0])
	for k in count:
		var ok := not is_nan(raw[k])
		sum.append(sum[k] + (raw[k] if ok else 0.0))
		known.append(known[k] + (1 if ok else 0))
	for k in count:
		var a := maxi(k - OFFSET_HALF, 0)
		var b := mini(k + OFFSET_HALF + 1, count)
		var n := known[b] - known[a]
		_offset[k] = (sum[b] - sum[a]) / n if n > 0 else 0.0
		var ca := maxi(k - COVER_HALF, 0)
		var cb := mini(k + COVER_HALF + 1, count)
		_cover[k] = smoothstep(0.0, 1.0, float(known[cb] - known[ca]) / (cb - ca))
