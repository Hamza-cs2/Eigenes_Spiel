extends TestCase
## R10: Collapsing Mine twist: critical path, collapse front, damage zone, sapper bomb.


func _floor(at: Vector2, world: Node) -> void:
	var f := StaticBody2D.new()
	f.collision_layer = 1
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(800, 20)
	cs.shape = r
	f.add_child(cs)
	f.position = at
	world.add_child(f)


func run() -> void:
	# --- level + critical path
	var rd := RegionData.by_id("collapsing_mine")
	check(rd != null and rd.twist_script != null, "collapsing_mine has twist_script")
	check(rd.enemy_weights.has("sapper"), "sapper weighted in collapsing_mine")
	var lv := Level.new()
	runner.add_child(lv)
	lv.region_id = "collapsing_mine"
	lv.build(RandomNumberGenerator.new(), 1, 0, false)
	lv.position = Vector2(50000, 50000)
	await wait(0.2)
	var twist := lv.get_node_or_null("Twist") as CollapseTwist
	check(twist != null, "level has Twist child")
	var path := CollapseTwist.critical_path(lv.rooms)
	check(path.size() >= 2, "path found (%d rooms)" % path.size())
	check(path[0].room_type == RoomTemplate.RoomType.START and path.back().room_type == RoomTemplate.RoomType.END, "path goes start -> exit")
	check(twist.front != null and twist.front.rooms == path, "front built on path")
	lv.queue_free()

	# --- front advances + damages (own front, short delay)
	var world := Node2D.new()
	add_child(world)
	var base := Vector2(9000, 0)
	var rooms: Array[RoomTemplate] = []
	for i in 3:
		var r := RoomTemplate.new()
		r.size_tiles = Vector2i(20, 10)
		r.position = base + Vector2(i * 320, -160)
		world.add_child(r)
		rooms.append(r)
	_floor(base + Vector2(320, 10), world)
	var front: CollapseFront = load("res://scenes/level/collapse_front.tscn").instantiate()
	front.delay = 0.2
	front.speed = 400.0
	front.tick = 0.3
	front.damage = 7
	front.set_path(rooms)
	world.add_child(front)
	var x0 := front.global_position.x
	await wait(0.1)
	check(not front.active and front.collapsed.is_empty(), "front waits for delay")
	await wait(0.5)
	check(front.active and front.global_position.x > x0, "front advanced along path")
	check(front.collapsed.has(rooms[0]), "first room collapsed")
	await wait(1.2)
	check(front.collapsed.size() == 3 and is_equal_approx(front.progress, front.total_length()), "front reached the end, all rooms collapsed")
	GameState.hp = GameState.get_max_hp()
	var p: Player = load("res://scenes/player/player.tscn").instantiate()
	p.position = base + Vector2(320, 0)
	world.add_child(p)
	await wait(0.2)
	var hp0 := GameState.hp
	await wait(1.0)
	check(GameState.hp < hp0, "collapsed room damages player (%d -> %d)" % [hp0, GameState.hp])
	p.queue_free()

	# --- sapper bomb
	var s: SapperEnemy = load("res://scenes/enemies/sapper.tscn").instantiate()
	s.position = base + Vector2(100, 0)
	world.add_child(s)
	check(s.max_hp == 28, "sapper 28 hp")
	await wait(0.1)
	var bomb := s.plant_bomb()
	var t0 := Engine.get_physics_frames()
	await wait(0.6)
	check(not bomb.has_exploded, "bomb not yet exploded at 0.6 s")
	var ok := false
	for i in 80:
		await wait(0.02)
		if bomb.has_exploded:
			ok = true
			break
	var dt := (Engine.get_physics_frames() - t0) / float(Engine.physics_ticks_per_second)
	check(ok and dt > 1.0 and dt < 1.6, "bomb explodes after ~1.2 s (%.2f)" % dt)
	world.queue_free()
