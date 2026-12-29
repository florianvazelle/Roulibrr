class_name Lakes
## Lakes around a route, found in the map packs' heights: their source flattens every water body, so a lake is a large
## area of exactly one height with banks all round. FarGround draws the water; the ground dips under it.
## shortcut: the sea (height 0, also "no data") and water under about 0.6 km2 are left out, until packs carry water.

const SMALLEST := 100  # grid samples
const LARGEST := 200000  # stop counting there: larger than Lac Leman
const LOWER := 0.05  # at most this share of the shore may be lower than the water: a plain has far more
const BANKS := 1.5  # m, the least mean height of the shore above the water; flat fields have about 1
const AROUND := 0.025  # degrees around the route searched, about the far plane
const DRY := [0.0, NAN]
const BED := 6.0  # m the ground dips below the water

static var _water := {}  # Vector2i of a RidePacks tile -> PackedByteArray, 2 where there is a lake, 1 where there is none
static var _any := false


## Finds the lakes around a route. Called by Terrain once the packs' tiles are read.
static func prepare(route: Route) -> void:
	_water = {}
	_any = false
	var looked := {}
	for k in range(0, route.lat.size(), 25):
		var tile := Vector2i(floori(route.lat[k]), floori(route.lon[k]))
		var t = RidePacks._tile(tile.x, tile.y)
		if t == null:
			continue
		var row := int((tile.x + 1 - route.lat[k]) * t.h) / 4
		var column := int((route.lon[k] - tile.y) * t.w) / 4
		var rows := ceili(AROUND * t.h / 4)
		var columns := ceili(AROUND / cos(deg_to_rad(route.lat[k])) * t.w / 4)
		for i in range(row - rows, row + rows + 1):
			for j in range(column - columns, column + columns + 1):
				var at := _wrap(tile, i * 4, j * 4)
				if at.is_empty() or looked.has(at):
					continue
				looked[at] = true
				_fill(at)


## How much of a point is lake: 1 on the water, 0 on land, blended over one step of the 90 m grid.
static func share(route: Route, at: Vector3) -> float:
	return _look(route, at)[0]


## The water's height above sea level by a point (within a grid step), or NAN away from any lake.
static func level(route: Route, at: Vector3) -> float:
	return _look(route, at)[1]


static func _look(route: Route, at: Vector3) -> Array:
	if not _any:
		return DRY
	var metres := Route.EARTH_RADIUS * PI / 180.0
	var lat := route.lat[0] - at.z / metres
	var lon := route.lon[0] + at.x / (cos(deg_to_rad(route.lat[0])) * metres)
	var tile := Vector2i(floori(lat), floori(lon))
	if not _water.has(tile):
		return DRY
	var t: Dictionary = RidePacks._tiles[tile]
	var fi: float = (tile.x + 1 - lat) * t.h
	var fj: float = (lon - tile.y) * t.w
	var i := floori(fi)
	var j := floori(fj)
	var width: int = t.w
	if i + 1 < t.h and j + 1 < width:  # nearly always: all on land, or all on the water
		var marks: PackedByteArray = _water[tile]
		var k := i * width + j
		var wet := int(marks[k] == 2) + int(marks[k + 1] == 2) + int(marks[k + width] == 2) + int(marks[k + width + 1] == 2)
		if wet == 0:
			return DRY
		if wet == 4:
			return [1.0, float(t.data[k])]
	var sum := 0.0
	var found := NAN
	for corner in [[0, 0, (1.0 - fi + i) * (1.0 - fj + j)], [0, 1, (1.0 - fi + i) * (fj - j)], [1, 0, (fi - i) * (1.0 - fj + j)], [1, 1, (fi - i) * (fj - j)]]:
		var c := _wrap(tile, i + corner[0], j + corner[1])
		if c and _water.has(c[0]) and _water[c[0]][c[1]] == 2:
			sum += corner[2]
			found = RidePacks._tiles[c[0]].data[c[1]]
	return [sum, found]


## [tile, index] of a grid sample counted from a tile's corner, stepping into the tiles beside it; [] where none is read.
static func _wrap(tile: Vector2i, i: int, j: int) -> Array:
	var t = RidePacks._tiles.get(tile)
	if t == null:
		return []
	if i >= 0 and j >= 0 and i < t.h and j < t.w:
		return [tile, i * t.w + j]
	var beside := tile + Vector2i(-1 if i >= t.h else 1 if i < 0 else 0, 1 if j >= t.w else -1 if j < 0 else 0)
	var other = RidePacks._tiles.get(beside)
	if other == null or other.w != t.w or other.h != t.h:
		return []
	return [beside, posmod(i, t.h) * t.w + posmod(j, t.w)]


## Marks the area of one height a sample is in as lake or not.
static func _fill(start: Array) -> void:
	var height: int = RidePacks._tiles[start[0]].data[start[1]]
	if height == 0 or _water.has(start[0]) and _water[start[0]][start[1]]:
		return
	var stack := [start]
	var cells := [start]
	_mark(start, 1)
	var shore := 0
	var lower := 0
	var rise := 0
	while stack and cells.size() < LARGEST:
		var at: Array = stack.pop_back()
		var t: Dictionary = RidePacks._tiles[at[0]]
		var i: int = at[1] / t.w
		var j: int = at[1] % t.w
		for step in [[0, 1], [1, 0], [0, -1], [-1, 0]]:
			var next := _wrap(at[0], i + step[0], j + step[1])
			if next.is_empty():
				continue
			var there: int = RidePacks._tiles[next[0]].data[next[1]]
			if there != height:
				shore += 1
				rise += there - height
				lower += 1 if there < height else 0
			elif not _water.has(next[0]) or _water[next[0]][next[1]] == 0:
				_mark(next, 1)
				stack.append(next)
				cells.append(next)
	if cells.size() < SMALLEST or shore == 0 or lower > shore * LOWER or rise < shore * BANKS:
		return
	_any = true
	for at in cells:
		_mark(at, 2)


static func _mark(at: Array, value: int) -> void:
	if not _water.has(at[0]):
		var marks := PackedByteArray()
		marks.resize(RidePacks._tiles[at[0]].data.size())
		_water[at[0]] = marks
	_water[at[0]][at[1]] = value
