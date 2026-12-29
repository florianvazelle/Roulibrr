extends RefCounted
## Lakes found in a map pack's heights (Lakes), and their water on the ground around a route.

const TerrainTests := preload("res://tests/test_terrain.gd")


## A route east along 45.5 N past a 40 x 40 sample (2.5 x 3.7 km) level patch at 446 m, 500 m or so north of it.
## The land around is at `land` m on the west side and 460 m elsewhere.
func _route(land: int) -> Route:
	RidePacks._changed()
	var data := PackedInt32Array()
	data.resize(1200 * 1200)
	for i in 1200:
		for j in 1200:
			var patch := i >= 555 and i < 595 and j >= 600 and j < 640
			data[i * 1200 + j] = 446 if patch else (land if j < 600 else 460) + (i + j) % 2
	RidePacks._tiles[Vector2i(45, 6)] = {"w": 1200, "h": 1200, "data": data}
	var route := Route.from_points([[45.5, 6.49, 460.0], [45.5, 6.54, 460.0]], "Lake %d" % land)
	Terrain._prepare(route)
	return route


func test_lake(t) -> void:
	var route := _route(460)
	var middle := Vector3(route.pos[-1].x / 2.0, 0, -1500)  # 6.515 E, 45.5135 N
	t.check(Lakes.share(route, middle) == 1.0 and Lakes.level(route, middle) == 446.0, "a level patch with banks is a lake")
	t.check(Lakes.share(route, route.pos[5]) == 0.0 and is_nan(Lakes.level(route, route.pos[5])), "the road is on land")
	var key := Vector2i((Vector2(middle.x, middle.z) / FarGround.TILE).floor())
	var tile := FarGround.build(route, TerrainTests.areas_of(route, "fields"), key, null)
	t.check(tile.get_child_count() == 1, "the tile has water")
	if tile.get_child_count() == 1:
		var box: AABB = tile.get_child(0).mesh.get_aabb()
		t.check(box.size.y < 1.0 and box.end.y < route.pos[0].y - FarGround.LAKE_BELOW + 0.01, "level, and below the road: %s" % box)
		for p: Vector3 in tile.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			if Lakes.share(route, p) == 1.0:
				t.check(p.y < box.position.y - 1.0, "the ground dips under it")
	tile.free()
	RidePacks._changed()


func test_no_lake(t) -> void:
	var route := _route(440)
	t.check(not Lakes._any, "a level patch the land falls away from is a plain")
	var tile := FarGround.build(route, TerrainTests.areas_of(route, "fields"), Vector2i(0, -1), null)
	t.check(tile.get_child_count() == 0, "so it has no water")
	tile.free()
	RidePacks._changed()
