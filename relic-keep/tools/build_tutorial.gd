extends Node
## U7: (re)builds scenes/tutorial/tutorial.tscn (5 rooms in one TileMapLayer + signs, dummies, pickups).
##   godot --headless --path . res://tools/build_tutorial.tscn
## WARNING: overwrites the scene. After that, edit tutorial.tscn in the editor like any room.

const OUT := "res://scenes/tutorial/tutorial.tscn"
const TILE := 16
const W := 120
const H := 18
const FLOOR_ROW := 14 ## first floor row (surface y = 224)
const ROOM_W := 24

var root: Node2D
var solid := {}
var platforms := {}


func _ready() -> void:
	_layout()
	root = Node2D.new()
	root.name = "Tutorial"
	root.set_script(load("res://scripts/tutorial/tutorial.gd"))
	_build_tiles()
	_marker(root, "PlayerSpawn", _feet(5))
	_inst(root, "res://scenes/player/player.tscn", "Player", _feet(5))
	var skip := _inst(root, "res://scenes/hub/portal.tscn", "SkipPortal", Vector2(40, 224))
	skip.title_key = "TUT_PORTAL_SKIP"
	skip.tint = Color(0.6, 0.6, 0.7)
	var exit := _inst(root, "res://scenes/hub/portal.tscn", "ExitPortal", _feet(116))
	exit.title_key = "TUT_PORTAL_EXIT"
	exit.tint = Color(0.4, 1.0, 0.6)

	var signs := _node(root, "Signs")
	_sign(signs, "SignMove", "TUT_MOVE", [&"move_left", &"move_right", &"jump"], "", _feet(6))
	_sign(signs, "SignDrop", "TUT_DROP", [&"move_down", &"jump"], "+", Vector2(18 * TILE + 8, 9 * TILE))
	_sign(signs, "SignDash", "TUT_DASH", [&"jump", &"dash"], "+", _feet(28))
	_sign(signs, "SignAttack", "TUT_ATTACK", [&"attack"], "", _feet(52))
	_sign(signs, "SignHeavy", "TUT_HEAVY", [&"heavy_attack"], "", _feet(68))
	_sign(signs, "SignOffhand", "TUT_OFFHAND", [&"offhand"], "", _feet(75))
	_sign(signs, "SignSkill", "TUT_SKILL", [&"skill_1"], "", _feet(82))
	_sign(signs, "SignFlask", "TUT_FLASK", [&"flask"], "", _feet(93))
	_sign(signs, "SignRelic", "TUT_RELIC", [&"interact"], "", _feet(99))
	_sign(signs, "SignCoins", "TUT_COINS", [], "", _feet(106))
	_sign(signs, "SignShop", "TUT_SHOP", [&"interact"], "", _feet(111))

	var dummies := _node(root, "Dummies")
	_inst(dummies, "res://scenes/tutorial/training_dummy.tscn", "Dummy1", _feet(57))
	_inst(dummies, "res://scenes/tutorial/training_dummy.tscn", "Dummy2", _feet(63))
	_inst(dummies, "res://scenes/tutorial/training_dummy.tscn", "Dummy3", _feet(87))

	var pits := _node(root, "PitResets")
	var pit := _area(pits, "DashPit", Rect2(32 * TILE, FLOOR_ROW * TILE + 4, 11 * TILE, 2 * TILE - 4))
	_marker(pit, "Respawn", _feet(28) - pit.position)

	_area(root, "RefillZone", Rect2(74 * TILE, 2 * TILE, 22 * TILE, 12 * TILE))

	var pickups := _node(root, "Pickups")
	var relic := _inst(pickups, "res://scenes/items/item_pickup.tscn", "Relic", _feet(101))
	relic.item = load("res://data/relics/iron_ring.tres")
	for i in 6:
		var c := _inst(pickups, "res://scenes/items/coin.tscn", "Coin%d" % (i + 1), Vector2(106 * TILE + i * 6 - 8, 220))
		c.value = 5
	var ped := _inst(pickups, "res://scenes/items/shop_pedestal.tscn", "ShopPedestal", _feet(113))
	ped.offer = load("res://data/relics/leather_vest.tres")
	ped.price = 25

	_inst(root, "res://scenes/ui/hud.tscn", "HUD", Vector2.ZERO)
	_inst(root, "res://scenes/ui/pause_menu.tscn", "PauseMenu", Vector2.ZERO)

	var ps := PackedScene.new()
	var err := ps.pack(root)
	if err == OK:
		err = ResourceSaver.save(ps, OUT)
	print("build_tutorial: ", OUT, " -> ", error_string(err))
	root.free()
	get_tree().quit(0 if err == OK else 1)


func _layout() -> void:
	_fill(0, 0, W - 1, 1)                      # ceiling
	_fill(0, FLOOR_ROW, W - 1, H - 1)          # floor
	_fill(0, 0, 1, H - 1)                      # outer walls
	_fill(W - 2, 0, W - 1, H - 1)
	for i in range(1, 5):                      # inner walls, 4-tile door at the floor
		_fill(i * ROOM_W, 0, i * ROOM_W + 1, FLOOR_ROW - 5)
	# Room 1: steps up to a one-way platform; the door is only reachable by dropping through it.
	_fill(7, 12, 8, 13)
	_fill(10, 10, 11, 13)
	_fill(12, 9, 13, 13)
	for x in range(14, ROOM_W):
		platforms[Vector2i(x, 9)] = true
	# Room 2: an 11-tile gap (jump ~10 tiles, jump + dash ~13).
	for x in range(32, 43):
		for y in range(FLOOR_ROW, FLOOR_ROW + 2):
			solid.erase(Vector2i(x, y))


func _fill(x0: int, y0: int, x1: int, y1: int) -> void:
	for x in range(x0, x1 + 1):
		for y in range(y0, y1 + 1):
			solid[Vector2i(x, y)] = true


func _build_tiles() -> void:
	var tiles := TileMapLayer.new()
	tiles.name = "Tiles"
	tiles.tile_set = load("res://assets/tiles/tileset.tres")
	for c: Vector2i in solid:
		var above_open := c.y > 0 and not solid.has(c + Vector2i.UP)
		tiles.set_cell(c, 0, Vector2i(1, 0) if above_open else Vector2i(0, 0))
	for c: Vector2i in platforms:
		tiles.set_cell(c, 0, Vector2i(2, 0))
	_own(root, tiles)


func _feet(col: int) -> Vector2:
	return Vector2(col * TILE + TILE / 2.0, FLOOR_ROW * TILE)


func _own(parent: Node, n: Node) -> Node:
	parent.add_child(n)
	n.owner = root
	return n


func _node(parent: Node, n: String) -> Node2D:
	var node := Node2D.new()
	node.name = n
	return _own(parent, node)


func _marker(parent: Node, n: String, pos: Vector2) -> Marker2D:
	var m := Marker2D.new()
	m.name = n
	m.position = pos
	return _own(parent, m)


func _inst(parent: Node, path: String, n: String, pos: Vector2) -> Node:
	var node: Node = (load(path) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	node.name = n
	if node is Node2D:
		node.position = pos
	return _own(parent, node)


func _sign(parent: Node, n: String, key: String, actions: Array[StringName], joiner: String, pos: Vector2) -> void:
	var s := _inst(parent, "res://scenes/tutorial/tutorial_sign.tscn", n, pos)
	s.text_key = key
	s.actions = actions
	s.joiner = joiner


func _area(parent: Node, n: String, rect: Rect2) -> Area2D:
	var a := Area2D.new()
	a.name = n
	a.collision_layer = 0
	a.collision_mask = 2
	a.monitorable = false
	a.position = rect.get_center()
	_own(parent, a)
	var shape := CollisionShape2D.new()
	shape.name = "CollisionShape2D"
	var r := RectangleShape2D.new()
	r.size = rect.size
	shape.shape = r
	_own(a, shape)
	return a
