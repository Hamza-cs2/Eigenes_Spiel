extends TestCase
## R1: Shackled Ghoul chain pull, spike trap, hazard placer.

const SPIKE := preload("res://scenes/hazards/spike_trap.tscn")


func _floor(at: Vector2) -> StaticBody2D:
	var f := StaticBody2D.new()
	f.collision_layer = 1
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(800, 20)
	cs.shape = r
	f.add_child(cs)
	f.position = at
	add_child(f)
	return f


func run() -> void:
	var base := Vector2(7000, 0)
	var fl := _floor(base + Vector2(0, 10))
	# --- ghoul
	var g: GhoulEnemy = load("res://scenes/enemies/ghoul.tscn").instantiate()
	g.position = base
	add_child(g)
	check(g.max_hp == 40 and g.attack_damage == 8, "ghoul 40 hp / 8 dmg")
	var p: Player = load("res://scenes/player/player.tscn").instantiate()
	p.position = base + Vector2(100, 0)
	add_child(p)
	await wait(0.3)
	g.target = p
	g.facing = 1
	var x0 := p.global_position.x
	var hp0 := GameState.hp
	check(g._chain_ready(), "ghoul sees player in chain range")
	await g._pull_target(g._attack_id)
	var moved := x0 - p.global_position.x
	check(moved > 40.0 and moved <= 62.0, "chain pulls player toward ghoul (%.1f px)" % moved)
	check(GameState.hp < hp0, "chain pull deals damage")
	g.queue_free()
	p.queue_free()
	# --- spike trap
	var t: SpikeTrap = SPIKE.instantiate()
	t.position = base + Vector2(300, 0)
	add_child(t)
	var p2: Player = load("res://scenes/player/player.tscn").instantiate()
	p2.position = t.position
	add_child(p2)
	p2.set_physics_process(false) # no floor here: keep the test player on the trap
	# Count hits on this test player (GameState.hp is shared with any run going on elsewhere).
	var hits := [0]
	p2.hurtbox.hurt.connect(func(_i: DamageInfo) -> void: hits[0] += 1)
	var e: Enemy = load("res://scenes/enemies/walker.tscn").instantiate()
	e.position = t.position + Vector2(0, 0)
	add_child(e)
	e.uses_gravity = false
	e.set_physics_process(false)
	await wait(0.2)
	t._set_state(SpikeTrap.State.HIDDEN)
	t._t = 100.0
	var hp1 := GameState.hp
	await wait(0.4)
	check(hits[0] == 0 and e.hp == e.max_hp, "hidden trap does no damage")
	t._set_state(SpikeTrap.State.WARNING)
	t._t = 100.0
	await wait(0.4)
	check(hits[0] == 0, "warning trap does no damage")
	if p2.invincible_timer: p2.invincible_timer.stop()
	t._set_state(SpikeTrap.State.UP)
	t._t = 100.0
	await wait(0.3)
	check(hits[0] > 0, "up trap hurts player")
	check(e.hp < e.max_hp, "up trap hurts enemies (%d/%d, %s)" % [e.hp, e.max_hp, e.position])
	p2.queue_free()
	e.queue_free()
	t.queue_free()
	# --- placer
	var scene := load("res://scenes/rooms/templates/start_gate.tscn") as PackedScene
	var bad := 0
	var placed := 0
	var files := ResourceLoader.list_directory("res://scenes/rooms/templates/")
	for f in files:
		if not f.ends_with(".tscn") or f.begins_with("_"):
			continue
		var room := (load("res://scenes/rooms/templates/" + f) as PackedScene).instantiate() as RoomTemplate
		add_child(room)
		var avoid: Array[Vector2] = []
		for ex in room.get_exits():
			avoid.append(ex.position)
		for m in room.get_markers("EnemySpawns"):
			avoid.append(m.position)
		var ps := room.get_node_or_null("PlayerSpawn") as Node2D
		if ps:
			avoid.append(ps.position)
		for seed_i in 6:
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_i
			var hz: Array[PackedScene] = [SPIKE]
			for h in HazardPlacer.place(room, hz, rng):
				placed += 1
				for a in avoid:
					if h.position.distance_to(a) < 32.0:
						bad += 1
				h.get_parent().queue_free()
		room.queue_free()
	check(scene != null and placed > 0, "placer placed hazards (%d)" % placed)
	check(bad == 0, "no hazard within 2 tiles of exit/spawn (%d bad)" % bad)
	fl.queue_free()
