extends TestCase
## R8b: small dense room pack. For every new room: size, exits, spawn markers, and a reachability
## check (BFS over standable cells: jump reach 3 tiles up / 5 tiles across, drop through platforms)
## between all exits. Also: the big open rooms are rarer and the generator still builds 100 seeds.

const DIR := "res://scenes/rooms/templates/"
const NEW_ROOMS: Array[String] = [
	"warren", "warren_b", "climb_shaft", "climb_shaft_b", "burrow", "burrow_b", "crypt_steps",
	"crypt_steps_b", "cistern", "broken_stair", "broken_stair_b", "tight_cross", "ratline", "well_shaft",
]
const LOWERED: Array[String] = ["great_hall", "twin_level", "twin_level_b", "pit_room", "junction", "junction_b"]
const JUMP_UP := 3
const JUMP_ACROSS := 5
const SEEDS := 100

enum Cell { AIR, SOLID, PLATFORM }

var _grid: Array = [] # [y][x] -> Cell
var _w := 0
var _h := 0


func run() -> void:
	for n in NEW_ROOMS:
		_check_room(n)
	for n in LOWERED:
		var r := load(DIR + n + ".tscn").instantiate() as RoomTemplate
		check(is_equal_approx(r.weight, 0.4), "R8b: open room %s weight 0.4 (%.2f)" % [n, r.weight])
		r.free()
	await _check_levels()


func _check_room(n: String) -> void:
	var room := load(DIR + n + ".tscn").instantiate() as RoomTemplate
	var sz := room.size_tiles
	var shaft := sz == Vector2i(14, 24)
	check(shaft or (sz.x >= 18 and sz.x <= 28 and sz.y >= 12 and sz.y <= 20), "R8b: %s size %s" % [n, sz])
	check(room.room_type == RoomTemplate.RoomType.NORMAL and is_equal_approx(room.weight, 1.5), "R8b: %s NORMAL, weight 1.5" % n)
	var exits := room.get_exits()
	check(exits.size() >= 2 and exits.size() <= 4, "R8b: %s has 2-4 exits (%d)" % [n, exits.size()])
	_load_grid(room)
	var hole_cells: Array[Vector2i] = []
	for ex in exits:
		hole_cells.append_array(ex.opening_cells(sz))
		_open_passage(ex)
	# Markers
	var markers := room.get_markers("EnemySpawns")
	var air := markers.filter(func(m: Marker2D) -> bool: return m is EnemySpawn and m.kind == EnemySpawn.Kind.AIR).size()
	check(markers.size() >= 5 and markers.size() <= 8 and air >= 1 and air <= 2, "R8b: %s has 5-8 spawns, 1-2 air (%d/%d)" % [n, markers.size(), air])
	var bad_markers: Array[String] = []
	for i in markers.size():
		var m := markers[i]
		var c := Vector2i(floori(m.position.x / 16.0), floori((m.position.y - 1.0) / 16.0))
		var is_air: bool = m is EnemySpawn and m.kind == EnemySpawn.Kind.AIR
		if not is_air and not _stand(c):
			bad_markers.append("%s not on floor" % m.name)
		if is_air and _solid(c):
			bad_markers.append("%s in wall" % m.name)
		for j in range(i + 1, markers.size()):
			if m.position.distance_to(markers[j].position) < 48.0:
				bad_markers.append("%s close to %s" % [m.name, markers[j].name])
		for h in hole_cells:
			if maxi(absi(h.x - c.x), absi(h.y - c.y)) < 3:
				bad_markers.append("%s next to exit" % m.name)
				break
	check(bad_markers.is_empty(), "R8b: %s spawn markers ok %s" % [n, bad_markers])
	# Reachability between all exits
	var unreachable: Array[String] = []
	for a in exits:
		var starts := _exit_nodes(a)
		if starts.is_empty():
			unreachable.append("%s has no standing spot" % a.name)
			continue
		var reach := _bfs(starts)
		for b in exits:
			if b != a and not _exit_nodes(b).any(func(p: Vector2i) -> bool: return reach.has(p)):
				unreachable.append("%s->%s" % [a.name, b.name])
	check(unreachable.is_empty(), "R8b: %s all exits reachable %s" % [n, unreachable])
	# Slam/drop tests (and players) fall onto DOWN-exit ledges from above: keep 8 rows over them free of solids (and 6 rows free of platforms).
	var blocked := 0
	for ex in exits:
		if ex.dir == RoomExit.Dir.DOWN:
			for c in ex.opening_cells(sz):
				if c.y == _h - 1:
					for y in range(_h - 9, _h - 1):
						if _solid(Vector2i(c.x, y)) or (y >= _h - 7 and _grid[y][c.x] == Cell.PLATFORM):
							blocked += 1
	check(blocked == 0, "R8b: %s column over the DOWN exit is open (%d blocked cells)" % [n, blocked])
	room.free()


func _load_grid(room: RoomTemplate) -> void:
	var tiles := room.get_tiles()
	_w = room.size_tiles.x
	_h = room.size_tiles.y
	_grid = []
	for y in _h:
		var row: Array[int] = []
		for x in _w:
			var cell := Vector2i(x, y)
			if tiles.get_cell_source_id(cell) == -1:
				row.append(Cell.AIR)
			else:
				var atlas := tiles.get_cell_atlas_coords(cell)
				row.append(Cell.PLATFORM if atlas.x >= 2 else Cell.SOLID)
		_grid.append(row)


## Mirrors RoomExit.open_passage(): one-way platform under UP holes, ledge at the bottom of DOWN holes.
func _open_passage(ex: RoomExit) -> void:
	for c in ex.opening_cells(Vector2i(_w, _h)):
		if ex.dir == RoomExit.Dir.UP and c.y == 1 and _grid[2][c.x] == Cell.AIR:
			_grid[2][c.x] = Cell.PLATFORM
		if ex.dir == RoomExit.Dir.DOWN and c.y == _h - 1:
			_grid[c.y][c.x] = Cell.PLATFORM


func _solid(c: Vector2i) -> bool:
	return c.x < 0 or c.y < 0 or c.x >= _w or c.y >= _h or _grid[c.y][c.x] == Cell.SOLID


func _support(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < _w and c.y < _h and _grid[c.y][c.x] != Cell.AIR


## Player body = 1x2 cells (feet cell c, head c - 1), standing on solid or platform.
func _stand(c: Vector2i) -> bool:
	return c.y >= 1 and c.y <= _h - 2 and c.x >= 0 and c.x < _w and _grid[c.y][c.x] == Cell.AIR \
		and not _solid(c + Vector2i.UP) and _support(c + Vector2i.DOWN)


func _fall(c: Vector2i) -> Vector2i:
	while c.y + 1 < _h:
		if _support(c + Vector2i.DOWN):
			return c
		c.y += 1
	return Vector2i(-1, -1)


func _land(c: Vector2i, out: Dictionary) -> void:
	var f := _fall(c)
	if f.x >= 0 and _stand(f):
		out[f] = true


## Jump = rise k <= JUMP_UP cells straight up, move up to JUMP_ACROSS cells sideways, then fall.
## Platforms are passable from below and can be dropped through.
func _moves(p: Vector2i) -> Dictionary:
	var out := {}
	for k in JUMP_UP + 1:
		if k > 0 and (_solid(Vector2i(p.x, p.y - k)) or _solid(Vector2i(p.x, p.y - k - 1))):
			break
		var r := p.y - k
		if k > 0:
			_land(Vector2i(p.x, r), out)
		for d in [-1, 1]:
			for step in range(1, JUMP_ACROSS + 1):
				var x: int = p.x + d * step
				if _solid(Vector2i(x, r)) or _solid(Vector2i(x, r - 1)):
					break
				_land(Vector2i(x, r), out)
	if p.y + 1 < _h and _grid[p.y + 1][p.x] == Cell.PLATFORM:
		_land(Vector2i(p.x, p.y + 1), out)
	return out


func _bfs(starts: Array[Vector2i]) -> Dictionary:
	var seen := {}
	var queue: Array[Vector2i] = []
	for s in starts:
		seen[s] = true
		queue.append(s)
	while not queue.is_empty():
		var p: Vector2i = queue.pop_back()
		for m in _moves(p):
			if not seen.has(m):
				seen[m] = true
				queue.append(m)
	return seen


## Standing spots that count as "at this exit".
func _exit_nodes(ex: RoomExit) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c in ex.opening_cells(Vector2i(_w, _h)):
		var p := c
		match ex.dir:
			RoomExit.Dir.UP:
				p = Vector2i(c.x, 1)
			RoomExit.Dir.DOWN:
				p = Vector2i(c.x, _h - 2)
		if _stand(p) and not out.has(p):
			out.append(p)
	return out


func _check_levels() -> void:
	var failed := 0
	var used := {}
	for i in SEEDS:
		var rng := RandomNumberGenerator.new()
		rng.seed = 8200 + i * 13
		var lvl := Level.new()
		lvl.position = Vector2(0, 200000)
		add_child(lvl)
		lvl.build(rng, 1 + i % 6, i % 6, i % 2 == 0)
		var types := lvl.rooms.map(func(r: RoomTemplate) -> int: return r.room_type)
		if lvl.rooms.is_empty() or not RoomTemplate.RoomType.START in types or not RoomTemplate.RoomType.END in types:
			failed += 1
		for r in lvl.rooms:
			var key := r.scene_file_path.get_file().get_basename()
			if key in NEW_ROOMS:
				used[key] = true
		lvl.queue_free()
		await get_tree().process_frame
	check(failed == 0, "R8b: %d seeds build complete levels (%d failed)" % [SEEDS, failed])
	check(used.size() >= 10, "R8b: new rooms show up in generated levels (%d/%d used)" % [used.size(), NEW_ROOMS.size()])
