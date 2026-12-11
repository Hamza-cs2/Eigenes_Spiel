extends TestCase
## R7: region tilesets + parallax backgrounds; logical tile collision unchanged; levels still build.

const LOGIC := "res://assets/tiles/tileset.tres"
const FULL := [Vector2(-8, -8), Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8)]
const THIN := [Vector2(-8, -8), Vector2(8, -8), Vector2(8, -2), Vector2(-8, -2)]


func run() -> void:
	_check_logic_tileset()
	var regions := RegionData.load_all()
	check(regions.size() >= 9, "9 regions loaded")
	var sheet_size := Vector2i.ZERO
	for rd in regions:
		check(rd.tileset != null, "%s has tileset" % rd.id)
		check(rd.background_scene != null, "%s has background" % rd.id)
		if rd.tileset == null or rd.background_scene == null:
			continue
		var ts := rd.tileset
		check(ts.get_physics_layers_count() == 0, "%s tileset is render-only" % rd.id)
		var src := ts.get_source(0) as TileSetAtlasSource
		var tex_size := Vector2i(src.texture.get_size())
		if sheet_size == Vector2i.ZERO:
			sheet_size = tex_size
		check(tex_size == Vector2i(128, 64) and tex_size == sheet_size, "%s sheet 128x64 (same layout)" % rd.id)
		check(src.get_tiles_count() == 32, "%s has all 32 atlas tiles" % rd.id)
		var bg := rd.background_scene.instantiate()
		var layers := bg.get_children().filter(func(c: Node) -> bool: return c is Parallax2D)
		check(layers.size() >= 2 and layers.size() <= 3, "%s background has 2-3 Parallax2D layers" % rd.id)
		for l: Parallax2D in layers:
			var sp := l.get_node_or_null("Sprite") as Sprite2D
			var s := Vector2i(sp.texture.get_size()) if sp and sp.texture else Vector2i(3, 3)
			check(_pow2(s.x) and _pow2(s.y) and s.x <= 512 and s.y <= 512, "%s %s texture pow2 <= 512" % [rd.id, l.name])
		bg.free()
	await _check_levels(regions)


func _check_logic_tileset() -> void:
	var ts: TileSet = load(LOGIC)
	check(ts.get_physics_layers_count() == 3, "logic tileset: 3 physics layers")
	check(ts.get_physics_layer_collision_layer(0) == 1 and ts.get_physics_layer_collision_layer(1) == 64 \
			and ts.get_physics_layer_collision_layer(2) == 128, "logic tileset: layers World/Platforms/Ledges")
	var src := ts.get_source(0) as TileSetAtlasSource
	var expect := {Vector2i(0, 0): [0, FULL, false], Vector2i(1, 0): [0, FULL, false],
		Vector2i(2, 0): [1, THIN, true], Vector2i(3, 0): [2, THIN, true]}
	for c: Vector2i in expect:
		var e: Array = expect[c]
		var td := src.get_tile_data(c, 0)
		var ok: bool = td.get_collision_polygons_count(e[0]) == 1 \
				and Array(td.get_collision_polygon_points(e[0], 0)) == e[1] \
				and td.is_collision_polygon_one_way(e[0], 0) == e[2]
		check(ok, "logic tile %s collision unchanged" % c)


func _check_levels(regions: Array[RegionData]) -> void:
	GameState.start_new_run()
	var x := 60000.0
	for rd in regions:
		var lv := Level.new()
		lv.region_id = rd.id
		lv.position = Vector2(x, 60000)
		x += 40000.0
		runner.add_child(lv)
		lv.build(GameState.rng, 1, 0, false, false)
		var ok := lv.rooms.size() > 0
		for room in lv.rooms:
			var vis := room.get_node_or_null(RegionTiles.NODE_NAME) as RegionTiles
			var logic := room.get_tiles()
			ok = ok and vis != null and vis.tile_set == rd.tileset and vis.get_child_count() == 0 \
					and vis.get_used_cells().size() > 0 and not logic.visible and logic.get_used_cells().size() > 0
		check(ok, "%s level builds with region tiles in every room" % rd.id)
		var bg := lv.get_node_or_null("Background")
		check(bg != null and lv.get_child(0) == bg, "%s background added behind rooms" % rd.id)
		if rd.id == regions[0].id:
			await _check_runtime(lv)
		lv.queue_free()
		await wait(0.05)


## Collision still comes from the hidden logical layer; runtime tile changes reach the visual layer.
func _check_runtime(lv: Level) -> void:
	var room: RoomTemplate = lv.rooms[0]
	var logic := room.get_tiles()
	var vis := room.get_node(RegionTiles.NODE_NAME) as RegionTiles
	var solid := Vector2i(-1, -1)
	for c in logic.get_used_cells():
		if logic.get_cell_atlas_coords(c).x <= 1:
			solid = c
			break
	await wait(0.1)
	var q := PhysicsPointQueryParameters2D.new()
	q.position = logic.to_global(logic.map_to_local(solid))
	q.collision_mask = 1
	var hits := room.get_world_2d().direct_space_state.intersect_point(q)
	check(not hits.is_empty(), "hidden logical layer still collides (World)")
	# free cell inside the room -> becomes solid -> visual follows after a frame
	var free := Vector2i(-1, -1)
	for y in range(2, room.size_tiles.y - 2):
		for xx in range(2, room.size_tiles.x - 2):
			if logic.get_cell_source_id(Vector2i(xx, y)) == -1:
				free = Vector2i(xx, y)
				break
		if free.x >= 0:
			break
	logic.set_cell(free, 0, Vector2i(0, 0))
	await wait(0.05)
	var a := vis.get_cell_atlas_coords(free)
	check(a.y <= 2, "visual updates when a logical cell becomes solid")
	logic.erase_cell(free)
	await wait(0.05)
	a = vis.get_cell_atlas_coords(free)
	check(a == Vector2i(-1, -1) or a.y == 3, "visual updates when a logical cell is erased")


func _pow2(v: int) -> bool:
	return v > 0 and (v & (v - 1)) == 0
