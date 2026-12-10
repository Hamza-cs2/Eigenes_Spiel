extends TestCase
## R2: Sludge Spitter, glob puddle, poison pool.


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
	var world := Node2D.new()
	add_child(world)
	GameState.hp = GameState.get_max_hp()
	var base := Vector2(9000, 0)
	_floor(base + Vector2(0, 10), world)
	var s: SludgeSpitterEnemy = load("res://scenes/enemies/sludge_spitter.tscn").instantiate()
	s.position = base
	world.add_child(s)
	check(s.max_hp == 26, "spitter 26 hp")
	var p: Player = load("res://scenes/player/player.tscn").instantiate()
	p.position = base + Vector2(90, 0)
	world.add_child(p)
	await wait(0.3)
	var tx := p.global_position
	var g := s.fire_at(tx)
	var y0 := g.global_position.y
	await wait(0.15)
	check(g.global_position.y < y0, "glob arcs upward first")
	var peak := false
	for i in 150:
		await wait(0.02)
		if not is_instance_valid(g) or g._burst_done:
			break
	check(g._burst_done or not is_instance_valid(g), "glob burst on impact")
	await wait(0.2)
	var pools := get_tree().get_nodes_in_group("hazards").filter(func(n): return n is PoisonPool)
	check(pools.size() >= 1, "puddle spawned (%d)" % pools.size())
	var gone := false
	for i in 40:
		await wait(0.1)
		if not get_tree().get_nodes_in_group("hazards").any(func(n): return n is PoisonPool and is_instance_valid(n) and not n.is_queued_for_deletion()):
			gone = true
			break
	check(gone, "puddle expires on its own")
	s.queue_free()
	# --- pool
	var pool: PoisonPool = load("res://scenes/hazards/poison_pool.tscn").instantiate()
	pool.position = base + Vector2(250, 0)
	world.add_child(pool)
	GameState.hp = GameState.get_max_hp()
	var p2: Player = load("res://scenes/player/player.tscn").instantiate()
	p2.position = pool.position
	world.add_child(p2)
	var e: Enemy = load("res://scenes/enemies/walker.tscn").instantiate()
	e.position = pool.position + Vector2(8, 0)
	world.add_child(e)
	e.set_physics_process(false)
	await wait(1.3)
	var ps := p2.status.stacks_of(&"poison")
	var es := (e.get_node("StatusComponent") as StatusComponent).stacks_of(&"poison")
	check(ps >= 2, "pool poisons player (%d stacks)" % ps)
	check(es >= 2, "pool poisons enemy (%d stacks)" % es)
	check(pool.is_in_group("hazards") and pool.lifetime == 0.0, "pool is permanent hazard")
	p.queue_free()
	p2.queue_free()
	e.queue_free()
	pool.queue_free()
	world.queue_free()
	# --- data
	var r := load("res://data/regions/toxic_sewers.tres") as RegionData
	check(r.enemy_weights.has("sludge_spitter") and r.hazards.size() == 1, "region lists spitter + pool")
	check(RoomTemplate.ENEMY_SCENES.has("sludge_spitter"), "ENEMY_SCENES has spitter")
