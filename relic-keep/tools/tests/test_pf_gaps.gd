extends TestCase
## Playtest fix: no spot in a built level where the player can't fit by a few pixels.
## The player body is 20 px tall, a tile 16 px: an air cell with ground/platform/ledge under it and
## solid world right above it is a 1-tile-high slot the player can never stand in or walk through.
## Builds levels for every normal region (templates + exits + ledges + props) and scans the real physics.

const SEEDS := 12
const TILE := 16


func run() -> void:
	_check_layouts()
	var bad := 0
	var examples: Array[String] = []
	var region_count := Level.regions().size()
	for i in SEEDS:
		var rng := RandomNumberGenerator.new()
		rng.seed = 5000 + i * 17
		GameState.depth = 1 + i % 9
		var lvl := Level.new()
		lvl.position = Vector2(0, 200000 + i * 20000)
		add_child(lvl)
		lvl.build(rng, GameState.depth, i % region_count, i % 2 == 0)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var space := lvl.get_world_2d().direct_space_state
		for room in lvl.rooms:
			for y in range(1, room.size_tiles.y - 1):
				for x in room.size_tiles.x:
					var c := room.global_position + Vector2(x * TILE + 8, y * TILE + 8)
					if _hit(space, c, 1) or _hit(space, c + Vector2(0, -TILE), 1) == false:
						continue
					# Floor below: solid tile, or a one-way platform/ledge (thin, at the top of its tile).
					var below := c + Vector2(0, TILE)
					if _hit(space, below, 1) or _hit(space, below + Vector2(0, -6), 64 | 128):
						bad += 1
						if examples.size() < 8:
							examples.append("%s (%s) tile %d,%d above=%s below=%s" % [room.name, room.scene_file_path.get_file(), x, y,
									_what(space, c + Vector2(0, -TILE), 1), _what(space, below, 1) + "/" + _what(space, below + Vector2(0, -6), 64 | 128)])
		lvl.queue_free()
		await get_tree().process_frame
	check(bad == 0, "no 1-tile-high slots in built levels (%d found) %s" % [bad, ", ".join(examples)])


## Same rule on the text layouts (tools/room_layouts.json): "." under "#" with "#"/"=" below.
func _check_layouts() -> void:
	var bad: Array[String] = []
	for layout: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://tools/room_layouts.json")):
		var rows: Array = layout.rows
		for y in range(1, rows.size() - 1):
			for x in (rows[y] as String).length():
				if rows[y][x] != "#" and rows[y - 1][x] == "#" and rows[y + 1][x] in ["#", "="]:
					bad.append("%s %d,%d" % [layout.name, x, y])
	check(bad.is_empty(), "room layouts have no 1-tile-high slots %s" % [bad.slice(0, 8)])


func _hit(space: PhysicsDirectSpaceState2D, p: Vector2, mask: int) -> bool:
	# Small box instead of a point: merged tile polygons can miss a point that sits on a seam.
	var q := PhysicsShapeQueryParameters2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(6, 4)
	q.shape = r
	q.transform = Transform2D(0.0, p)
	q.collision_mask = mask
	q.collide_with_areas = false
	return not space.intersect_shape(q, 1).is_empty()


func _what(space: PhysicsDirectSpaceState2D, p: Vector2, mask: int) -> String:
	var q := PhysicsPointQueryParameters2D.new()
	q.position = p
	q.collision_mask = mask
	var r := space.intersect_point(q, 1)
	return "-" if r.is_empty() else str((r[0].collider as Node).get_path()).get_slice("/", 4) + ":" + (r[0].collider as Node).name
