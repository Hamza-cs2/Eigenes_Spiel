class_name HazardPlacer
extends RefCounted
## Places 0-2 hazards from RegionData.hazards on floor cells of a room, away from exits and spawn points.

const TILE := 16
const MIN_DIST_TILES := 2
const MAX_HAZARDS := 2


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
	for n in ["PlayerSpawn", "LevelExit", "RelicSpawn", "BossSpawn"]:
		var m := room.get_node_or_null(n) as Node2D
		if m:
			avoid.append(m.position)
	var out: Array[Vector2i] = []
	for cell in tiles.get_used_cells():
		if tiles.get_cell_atlas_coords(cell).x > WORLD_ATLAS_MAX:
			continue # platforms / ledges are not floor for hazards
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


## Adds hazards under room.enemies_root's sibling "Hazards" node. Returns the spawned nodes.
static func place(room: RoomTemplate, hazards: Array[PackedScene], rng: RandomNumberGenerator, all_rooms: Array = []) -> Array[Node2D]:
	var out: Array[Node2D] = []
	if hazards.is_empty():
		return out
	var cells := candidate_cells(room, all_rooms)
	var count := mini(rng.randi_range(0, MAX_HAZARDS), cells.size())
	var used: Array[Vector2] = []
	var holder := Node2D.new()
	holder.name = "Hazards"
	room.add_child(holder)
	var tries := 0
	while out.size() < count and not cells.is_empty() and tries < 20:
		tries += 1
		var cell := cells[rng.randi_range(0, cells.size() - 1)]
		var p := spot(room.get_tiles(), cell)
		if used.any(func(u: Vector2) -> bool: return u.distance_to(p) < TILE * 3.0):
			continue
		var h: Node2D = hazards[rng.randi_range(0, hazards.size() - 1)].instantiate()
		h.position = p
		holder.add_child(h)
		used.append(p)
		out.append(h)
	return out
