extends TestCase
## R11: Cursed Cathedral twist + Penitent.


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
	var base := Vector2(11000, 0)
	_floor(base + Vector2(0, 10), world)
	# --- twist
	GameState.enter_region("cursed_cathedral")
	var rd := RegionData.by_id("cursed_cathedral")
	check(rd.twist_script != null and rd.enemy_weights.has("penitent"), "region has twist + penitent weight")
	var w: Enemy = load("res://scenes/enemies/walker.tscn").instantiate()
	w.position = base + Vector2(-200, 0)
	w.health_orb_chance = 1.0
	world.add_child(w)
	var tw := Node.new()
	tw.set_script(rd.twist_script)
	world.add_child(tw)
	tw.setup(world)
	check(GameState.force_elite, "force_elite set")
	check(w.get_node_or_null("EliteModifier") != null, "existing enemy made elite")
	check(GameState.no_health_orbs and GameState.flask_disabled, "orbs + flask disabled")
	check(not GameState.use_flask_charge(), "flask unusable")
	var s0 := GameState.run_shards
	GameState.add_shards(2)
	check(GameState.run_shards - s0 == 6, "shards x3 (%d)" % (GameState.run_shards - s0))
	w._die()
	await wait(0.2)
	check(world.get_children().filter(func(n): return n.scene_file_path.ends_with("health_orb.tscn")).is_empty(), "no health orb dropped")
	# --- penitent explosion
	var pen: PenitentEnemy = load("res://scenes/enemies/penitent.tscn").instantiate()
	pen.position = base
	world.add_child(pen)
	check(pen.max_hp == 40, "penitent 40 hp")
	var p: Player = load("res://scenes/player/player.tscn").instantiate()
	p.position = base + Vector2(20, 0)
	world.add_child(p)
	await wait(0.3)
	GameState.hp = GameState.get_max_hp()
	var hp0 := GameState.hp
	pen._die()
	await wait(0.3)
	check(GameState.hp == hp0, "no damage during telegraph")
	await wait(0.6)
	check(GameState.hp < hp0, "explosion damaged player")
	# --- reset on next normal level
	GameState.enter_region("prison_depths")
	check(not GameState.force_elite and not GameState.no_health_orbs and not GameState.flask_disabled, "flags reset on next level")
	var s1 := GameState.run_shards
	GameState.add_shards(2)
	check(GameState.run_shards - s1 == 2, "normal shards unscaled")
	world.queue_free()
