class_name CrumbleDecorator
extends RefCounted
## R3 Ossuary (RegionData.decorator_script): replaces a random `Balance.crumble_ratio` share of the
## one-way platform tiles (atlas x 2) in NORMAL rooms with crumbling platform pieces.

const SCENE := preload("res://scenes/hazards/crumbling_platform.tscn")
const PLATFORM_ATLAS_X := 2


func decorate(_level: Node, rooms: Array, rng: RandomNumberGenerator) -> void:
	var ratio := Balance.get_default().crumble_ratio
	for r in rooms:
		var room := r as RoomTemplate
		if room and room.room_type == RoomTemplate.RoomType.NORMAL:
			replace_in_room(room, ratio, rng)


## Returns the spawned pieces (holder node "Crumbling" under the room).
static func replace_in_room(room: RoomTemplate, ratio: float, rng: RandomNumberGenerator) -> Array[Node2D]:
	var out: Array[Node2D] = []
	var tiles := room.get_tiles()
	var cells: Array[Vector2i] = []
	for cell in tiles.get_used_cells():
		if tiles.get_cell_atlas_coords(cell).x == PLATFORM_ATLAS_X:
			cells.append(cell)
	if cells.is_empty():
		return out
	# Shuffle with the level rng (deterministic per seed), then take the first `ratio` share.
	for i in range(cells.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := cells[i]
		cells[i] = cells[j]
		cells[j] = tmp
	var holder := Node2D.new()
	holder.name = "Crumbling"
	room.add_child(holder)
	for i in roundi(cells.size() * ratio):
		var cell := cells[i]
		var piece: Node2D = SCENE.instantiate()
		piece.position = tiles.position + tiles.map_to_local(cell) + Vector2(0, -tiles.tile_set.tile_size.y * 0.5)
		holder.add_child(piece)
		tiles.erase_cell(cell)
		out.append(piece)
	return out
