class_name HazardPlacer
extends RefCounted
## Places 0-2 hazards from RegionData.hazards on floor (or, R4, ceiling) cells of a room, away from exits and spawn points.

const TILE := 16
const MIN_DIST_TILES := 2
const MAX_HAZARDS := 2
## Rooms have a 2-tile solid border.
const BORDER := 2


## Tile kinds in the shared tileset (atlas x): 0/1 = solid world, 2 = one-way platform, 3 = ledge.
const WORLD_ATLAS_MAX := 1


## What occupies a world position across ALL rooms of the level (neighbouring rooms and
## corridors can fill cells that look empty in this room's own TileMapLayer):
## 0 = nothing, 1 = solid world tile, 2 = platform/ledge.
static func tile_kind_at(rooms: Array, world_pos: Vector2) -> int:
	for r in rooms:
		var room := r as RoomTemplate
		if room == null or not room.get_rect_px().grow(1).has_point((room.get_parent() as Node2D).to_local(world_pos) if room.get_parent() is Node2D else world_pos):
			continue
		var t := room.get_tiles()
		var cell := t.local_to_map(t.to_local(world_pos))
		if t.get_cell_source_id(cell) == -1:
			continue
		return 1 if t.get_cell_atlas_coords(cell).x <= WORLD_ATLAS_MAX else 2
	return 0


## Floor cells (tile coords): a SOLID world tile (not a platform/ledge) whose 2 cells above are empty
## in the finished level (all rooms), far from exits and spawn markers.
static func candidate_cells(room: RoomTemplate, all_rooms: Array = []) -> Array[Vector2i]:
	if all_rooms.is_empty():
		all_rooms = [room]
	var tiles := room.get_tiles()
	var avoid: Array[Vector2] = []
	var min_px := float(MIN_DIST_TILES * TILE)
	for e in room.get_exits():
		avoid.append(e.position)
	for holder in ["EnemySpawns", "ItemSpawns"]:
		for m in room.get_markers(holder):
			avoid.append(m.position)
	# Enemies already spawned (also on generated spawn points) and the guarded key: no hazard under them.
	if room.guarded_key_spot != Vector2.INF:
		avoid.append(room.guarded_key_spot)
	if room.enemies_root:
		for e in room.enemies_root.get_children():
			if e is Node2D:
				avoid.append(room.to_local((e as Node2D).global_position))
	for n in ["PlayerSpawn", "LevelExit", "RelicSpawn", "BossSpawn"]:
		var m := room.get_node_or_null(n) as Node2D
		if m:
			avoid.append(m.position)
	var out: Array[Vector2i] = []
	var span := walk_span(room)
	for cell in tiles.get_used_cells():
		if tiles.get_cell_atlas_coords(cell).x > WORLD_ATLAS_MAX:
			continue # platforms / ledges are not floor for hazards
		# Only floors INSIDE the room (never the outer border / on top of the ceiling = out of bounds)
		# and only where the player walks: between the room's exits, not in dead corners.
		if cell.x < BORDER or cell.x > room.size_tiles.x - 1 - BORDER or cell.y - 2 < BORDER:
			continue
		if not span.has_point(Vector2(cell)):
			continue
		var top := tiles.to_global(tiles.map_to_local(cell)) # cell centre in world space
		if tile_kind_at(all_rooms, top + Vector2(0, -TILE)) != 0 or tile_kind_at(all_rooms, top + Vector2(0, -2 * TILE)) != 0:
			continue
		var p := spot(tiles, cell)
		var ok := true
		for a in avoid:
			if p.distance_to(a) < min_px + TILE * 0.5:
				ok = false
				break
		if ok:
			for e in room.get_exits(): # whole opening, not just its centre
				if absf(p.x - e.position.x) < (e.width_tiles * 0.5 + MIN_DIST_TILES) * TILE \
						and absf(p.y - e.position.y) < (e.width_tiles * 0.5 + MIN_DIST_TILES) * TILE:
					ok = false
		if ok:
			out.append(cell)
	return out


## Room-local position of the top centre of a floor cell (where a hazard's feet go).
static func spot(tiles: TileMapLayer, cell: Vector2i) -> Vector2:
	return tiles.position + tiles.map_to_local(cell) + Vector2(0, -TILE * 0.5)


## Room-local position of the bottom centre of a ceiling cell (where a ceiling hazard hangs from).
static func ceiling_spot(tiles: TileMapLayer, cell: Vector2i) -> Vector2:
	return tiles.position + tiles.map_to_local(cell) + Vector2(0, TILE * 0.5)


## R4 ceiling mode: SOLID world tiles with CEILING_FREE empty cells below (all rooms), inside the room
## interior, over the walk path, never above an exit or a spawn marker.
const CEILING_FREE := 3
static func ceiling_cells(room: RoomTemplate, all_rooms: Array = []) -> Array[Vector2i]:
	if all_rooms.is_empty():
		all_rooms = [room]
	var tiles := room.get_tiles()
	var span := walk_span(room)
	var columns_avoid: Array[Vector2] = [] # x = centre, y = half-width (px)
	for e in room.get_exits():
		columns_avoid.append(Vector2(e.position.x, (e.width_tiles * 0.5 + MIN_DIST_TILES) * TILE))
	for n in ["PlayerSpawn", "LevelExit", "RelicSpawn", "BossSpawn"]:
		var m := room.get_node_or_null(n) as Node2D
		if m:
			columns_avoid.append(Vector2(m.position.x, MIN_DIST_TILES * TILE))
	var out: Array[Vector2i] = []
	for cell in tiles.get_used_cells():
		if tiles.get_cell_atlas_coords(cell).x > WORLD_ATLAS_MAX:
			continue
		if cell.x < BORDER or cell.x > room.size_tiles.x - 1 - BORDER:
			continue
		if cell.y < BORDER - 1 or cell.y + CEILING_FREE > room.size_tiles.y - 1 - BORDER:
			continue
		if cell.x < span.position.x or cell.x > span.end.x or cell.y > span.end.y or cell.y + CEILING_FREE < span.position.y:
			continue
		var centre := tiles.to_global(tiles.map_to_local(cell))
		var free := true
		for k in range(1, CEILING_FREE + 1):
			if tile_kind_at(all_rooms, centre + Vector2(0, k * TILE)) != 0:
				free = false
				break
		if not free:
			continue
		var p := ceiling_spot(tiles, cell)
		if columns_avoid.any(func(a: Vector2) -> bool: return absf(p.x - a.x) < a.y + TILE * 0.5):
			continue
		out.append(cell)
	return out


## Floor cells wide enough for a hazard `width` tiles wide (centred on the returned cell).
static func wide_cells(cells: Array[Vector2i], width: int) -> Array[Vector2i]:
	if width <= 1:
		return cells
	var out: Array[Vector2i] = []
	var half := int(width / 2.0)
	for c in cells:
		var ok := true
		for dx in range(-half, width - half):
			if not cells.has(c + Vector2i(dx, 0)):
				ok = false
				break
		if ok:
			out.append(c)
	return out


## Adds hazards under the room's "Hazards" node. Floor hazards sit on floor cells; hazards with
## `placement == "ceiling"` hang from ceiling cells; `width_tiles` (> 1) needs that much flat floor.
static func place(room: RoomTemplate, hazards: Array[PackedScene], rng: RandomNumberGenerator, all_rooms: Array = []) -> Array[Node2D]:
	var out: Array[Node2D] = []
	if hazards.is_empty():
		return out
	var floor_cells := candidate_cells(room, all_rooms)
	var ceil_cells: Array[Vector2i] = []
	var ceil_done := false
	var count := rng.randi_range(0, MAX_HAZARDS)
	var used: Array[Vector2] = []
	var holder := Node2D.new()
	holder.name = "Hazards"
	room.add_child(holder)
	var tries := 0
	while out.size() < count and tries < 20:
		tries += 1
		var h: Node2D = hazards[rng.randi_range(0, hazards.size() - 1)].instantiate()
		var ceiling: bool = h.get("placement") == "ceiling"
		var width: int = h.get("width_tiles") if h.get("width_tiles") != null else 1
		if ceiling and not ceil_done:
			ceil_cells = ceiling_cells(room, all_rooms)
			ceil_done = true
		var cells := ceil_cells if ceiling else wide_cells(floor_cells, width)
		if cells.is_empty():
			h.free()
			continue
		var cell := cells[rng.randi_range(0, cells.size() - 1)]
		var p := ceiling_spot(room.get_tiles(), cell) if ceiling else spot(room.get_tiles(), cell)
		var min_d := TILE * (2.0 + width)
		if used.any(func(u: Vector2) -> bool: return u.distance_to(p) < min_d):
			h.free()
			continue
		h.position = p
		holder.add_child(h)
		used.append(p)
		out.append(h)
	return out


## Tile-space rect the player crosses in this room: horizontally between the outermost exits,
## vertically from the highest exit down to 4 tiles below the lowest one (floors under the
## exits). Rooms with < 2 exits use the whole interior.
static func walk_span(room: RoomTemplate) -> Rect2:
	var exits := room.get_exits()
	var interior := Rect2(BORDER, BORDER, room.size_tiles.x - 2 * BORDER, room.size_tiles.y - 2 * BORDER)
	if exits.size() < 2:
		return interior
	var min_p := Vector2(INF, INF)
	var max_p := Vector2(-INF, -INF)
	for e in exits:
		var t := Vector2(e.tile_pos())
		min_p = min_p.min(t)
		max_p = max_p.max(t)
	var r := Rect2(min_p, max_p - min_p).grow_individual(1, 2, 1, 5)
	# Vertical-only rooms (exits stacked): keep the full width.
	if r.size.x < 6:
		r.position.x = interior.position.x
		r.size.x = interior.size.x
	return r.intersection(interior.grow(1))
