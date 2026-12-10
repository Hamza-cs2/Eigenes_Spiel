class_name GearDecorator
extends RefCounted
## R5 Clock Tower (RegionData.decorator_script): replaces ~`Balance.gear_ratio` of the one-way platform
## RUNS (horizontal strips of atlas-x-2 tiles) in NORMAL rooms with moving GearPlatforms.
## A run is only used when its whole travel path (3-5 tiles, horizontal or vertical) plus 2 tiles of
## head room is empty in the finished level, it is away from every exit opening / UP-DOWN exit column,
## and nothing (spawn marker, enemy, pickup) stands on it. The platform always returns to its home
## position, so the original route stays possible.

const SCENE := preload("res://scenes/hazards/gear_platform.tscn")
const PLATFORM_ATLAS_X := 2
const TILE := 16
const MAX_RUN := 5
const MIN_TRAVEL := 3
const MAX_TRAVEL := 5
const HEADROOM := 2
## Tiles kept free around exits.
const EXIT_MARGIN := 2


func decorate(_level: Node, rooms: Array, rng: RandomNumberGenerator) -> void:
	var ratio := Balance.get_default().gear_ratio
	for r in rooms:
		var room := r as RoomTemplate
		if room and room.room_type == RoomTemplate.RoomType.NORMAL:
			replace_in_room(room, ratio, rng, rooms)


## Horizontal runs of platform tiles: Array of [first_cell: Vector2i, length: int].
static func platform_runs(tiles: TileMapLayer) -> Array:
	var cells: Array[Vector2i] = []
	for c in tiles.get_used_cells():
		if tiles.get_cell_atlas_coords(c).x == PLATFORM_ATLAS_X:
			cells.append(c)
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	var runs: Array = []
	for c in cells:
		if not runs.is_empty():
			var last: Array = runs[-1]
			var first: Vector2i = last[0]
			if first.y == c.y and first.x + int(last[1]) == c.x:
				last[1] = int(last[1]) + 1
				continue
		runs.append([c, 1])
	return runs


## Returns the spawned platforms (holder node "Gears" under the room).
static func replace_in_room(room: RoomTemplate, ratio: float, rng: RandomNumberGenerator, all_rooms: Array = []) -> Array[GearPlatform]:
	var out: Array[GearPlatform] = []
	if all_rooms.is_empty():
		all_rooms = [room]
	var tiles := room.get_tiles()
	var runs := platform_runs(tiles)
	var want := roundi(runs.size() * ratio)
	if want <= 0:
		return out
	for i in range(runs.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = runs[i]
		runs[i] = runs[j]
		runs[j] = tmp
	var blocked := _blocked_rects(room)
	var occupied := _occupied_points(room)
	var holder: Node2D = null
	for run in runs:
		if out.size() >= want:
			break
		var first: Vector2i = run[0]
		var length: int = run[1]
		if length > MAX_RUN:
			continue
		var run_rect := Rect2i(first, Vector2i(length, 1))
		if _hits_blocked(run_rect.grow(EXIT_MARGIN), blocked) or _has_occupant(tiles, run_rect, occupied):
			continue
		var travel := _pick_travel(room, tiles, run_rect, blocked, occupied, all_rooms, rng)
		if travel == Vector2i.ZERO:
			continue
		if holder == null:
			holder = Node2D.new()
			holder.name = "Gears"
			room.add_child(holder)
		var g: GearPlatform = SCENE.instantiate()
		var left := tiles.map_to_local(first)
		g.position = tiles.position + Vector2(left.x + (length - 1) * TILE * 0.5, left.y - TILE * 0.5)
		g.width_tiles = length
		g.travel = Vector2(travel * TILE)
		holder.add_child(g)
		for dx in length:
			tiles.erase_cell(first + Vector2i(dx, 0))
		out.append(g)
	return out


static func _pick_travel(room: RoomTemplate, tiles: TileMapLayer, run: Rect2i, blocked: Array[Rect2i],
		occupied: Array[Vector2], all_rooms: Array, rng: RandomNumberGenerator) -> Vector2i:
	var dirs: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
	for i in range(dirs.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := dirs[i]
		dirs[i] = dirs[j]
		dirs[j] = tmp
	var start := rng.randi_range(MIN_TRAVEL, MAX_TRAVEL)
	for d in dirs:
		for k in range(start, MIN_TRAVEL - 1, -1):
			if _path_free(room, tiles, run, d * k, blocked, occupied, all_rooms):
				return d * k
	return Vector2i.ZERO


## Every cell swept by the platform (plus HEADROOM above it) is empty, inside the interior, away from exits.
static func _path_free(room: RoomTemplate, tiles: TileMapLayer, run: Rect2i, travel: Vector2i,
		blocked: Array[Rect2i], occupied: Array[Vector2], all_rooms: Array) -> bool:
	var swept := run.merge(Rect2i(run.position + travel, run.size))
	var with_head := Rect2i(swept.position - Vector2i(0, HEADROOM), swept.size + Vector2i(0, HEADROOM))
	var b := HazardPlacer.BORDER
	var interior := Rect2i(b, b, room.size_tiles.x - 2 * b, room.size_tiles.y - 2 * b)
	if not interior.encloses(with_head):
		return false
	if _hits_blocked(swept.grow(EXIT_MARGIN), blocked) or _has_occupant(tiles, swept, occupied):
		return false
	for x in range(with_head.position.x, with_head.end.x):
		for y in range(with_head.position.y, with_head.end.y):
			var c := Vector2i(x, y)
			if run.has_point(c):
				continue
			if HazardPlacer.tile_kind_at(all_rooms, tiles.to_global(tiles.map_to_local(c))) != 0:
				return false
	return true


## Exit openings (grown) and the full column above/below UP/DOWN exits, in tile coords.
static func _blocked_rects(room: RoomTemplate) -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	for e in room.get_exits():
		var cells := e.opening_cells(room.size_tiles)
		if cells.is_empty():
			continue
		var r := Rect2i(cells[0], Vector2i.ONE)
		for c in cells:
			r = r.expand(c).merge(Rect2i(c, Vector2i.ONE))
		if e.dir == RoomExit.Dir.UP or e.dir == RoomExit.Dir.DOWN:
			r = Rect2i(r.position.x, 0, r.size.x, room.size_tiles.y)
		else:
			r = r.grow(1)
		out.append(r)
	return out


static func _hits_blocked(r: Rect2i, blocked: Array[Rect2i]) -> bool:
	return blocked.any(func(b: Rect2i) -> bool: return b.intersects(r))


## Room-local points of things that stand on floors: spawn markers, enemies, pickups.
static func _occupied_points(room: RoomTemplate) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for holder in ["EnemySpawns", "ItemSpawns"]:
		for m in room.get_markers(holder):
			out.append(m.position)
	for n in ["PlayerSpawn", "LevelExit", "RelicSpawn", "BossSpawn"]:
		var m := room.get_node_or_null(n) as Node2D
		if m:
			out.append(m.position)
	for c in room.find_children("*", "Node2D", true, false):
		if c is Enemy or (c is CollisionObject2D and (c as CollisionObject2D).collision_layer & 32):
			out.append(room.to_local((c as Node2D).global_position))
	return out


## Anything standing on (up to 3 tiles above) the given tile rect?
static func _has_occupant(tiles: TileMapLayer, r: Rect2i, points: Array[Vector2]) -> bool:
	var px := Rect2(tiles.position + Vector2(r.position * TILE) - Vector2(4, 3 * TILE), Vector2(r.size * TILE) + Vector2(8, 3 * TILE + 4))
	return points.any(func(p: Vector2) -> bool: return px.has_point(p))
