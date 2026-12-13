extends TestCase
## R12: hub + tutorial use the R7 look (own render-only TileSet + Parallax2D background); collision unchanged.

const SCENES := {"hub": "res://scenes/hub/hub.tscn", "tutorial": "res://scenes/tutorial/tutorial.tscn"}
const LOGIC := "res://assets/tiles/tileset.tres"


func run() -> void:
	for id: String in SCENES:
		var root: Node2D = load(SCENES[id]).instantiate()
		var ts: TileSet = root.get("tileset")
		var bg_scene: PackedScene = root.get("background_scene")
		check(ts != null and bg_scene != null, "%s has tileset + background_scene exports set" % id)
		if ts == null or bg_scene == null:
			root.free()
			continue
		_check_assets(id, ts, bg_scene)
		runner.add_child(root)
		await wait(0.3)
		var tiles := root.get_node("Tiles") as TileMapLayer
		var visual := root.get_node_or_null(RegionTiles.NODE_NAME) as RegionTiles
		check(tiles.tile_set.resource_path == LOGIC and tiles.collision_enabled, "%s logical Tiles keep collision" % id)
		check(not tiles.visible, "%s logical Tiles hidden" % id)
		check(visual != null and visual.get_used_cells().size() >= tiles.get_used_cells().size() / 2,
				"%s TilesVisual auto-tiled" % id)
		check(visual != null and visual.tile_set == ts, "%s TilesVisual uses its own tileset" % id)
		var bg := root.get_child(0)
		check(bg.name == &"Background" and bg.get_children().any(func(c: Node) -> bool: return c is Parallax2D),
				"%s Parallax2D background is the first child" % id)
		var player := root.get_node("Player") as Player
		check(player.is_on_floor(), "%s player stands on the floor" % id)
		root.queue_free()
		await wait(0.1)
	GameState.start_new_run()
	GameState.run_active = false


func _check_assets(id: String, ts: TileSet, bg_scene: PackedScene) -> void:
	check(ts.get_physics_layers_count() == 0, "%s tileset is render-only" % id)
	var src := ts.get_source(0) as TileSetAtlasSource
	check(Vector2i(src.texture.get_size()) == Vector2i(128, 64) and src.get_tiles_count() == 32,
			"%s sheet 128x64 with 32 tiles (R7 layout)" % id)
	var bg := bg_scene.instantiate()
	for l in bg.get_children():
		var sp := l.get_node_or_null("Sprite") as Sprite2D
		var s := Vector2i(sp.texture.get_size()) if sp and sp.texture else Vector2i(3, 3)
		check(_pow2(s.x) and _pow2(s.y), "%s %s texture pow2" % [id, l.name])
	bg.free()


func _pow2(n: int) -> bool:
	return n > 0 and (n & (n - 1)) == 0
