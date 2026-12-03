extends TestCase
## W5: projectile + bow.


func _key(action: String, pressed: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = pressed
	Input.parse_input_event(ev)


func run() -> void:
	Input.flush_buffered_events()
	for a in ["jump", "move_down", "move_left", "move_right", "attack", "heavy_attack"]:
		Input.action_release(a)
	var old_m: WeaponData = GameState.main_hand
	var old_o: WeaponData = GameState.off_hand
	var bow: WeaponData = load("res://data/weapons/hunting_bow.tres")
	check(bow.is_two_handed() and bow.type == WeaponData.Type.RANGED, "bow is ranged 2H")
	var root := Node2D.new()
	root.position = Vector2(9000, 9000)
	add_child(root)
	var floor_body := StaticBody2D.new()
	var fcs := CollisionShape2D.new()
	var fshape := RectangleShape2D.new()
	fshape.size = Vector2(600, 20)
	fcs.shape = fshape
	floor_body.add_child(fcs)
	floor_body.position = Vector2(100, 10)
	root.add_child(floor_body)
	var p: Player = load("res://scenes/player/player.tscn").instantiate()
	root.add_child(p)
	var e: Enemy = load("res://scenes/enemies/walker.tscn").instantiate()
	e.position = Vector2(80, 0)
	root.add_child(e)
	var e2: Enemy = load("res://scenes/enemies/walker.tscn").instantiate()
	e2.position = Vector2(110, 0)
	root.add_child(e2)
	await wait(0.2)
	e.set_physics_process(false)
	e2.set_physics_process(false)
	GameState.equip_weapon(bow)
	await wait(0.1)
	check(p.bow.is_active(), "bow active when equipped")
	check(p.bow.charge_level() == 0, "no charge initially")
	# Charging via real input
	p.facing = 1
	_key("attack", true)
	await wait(0.35)
	check(p.bow.charging and p.bow.charge_level() == 1, "level 1 after 0.35s")
	check(p.bow.get_node("ChargeBar").visible, "charge bar visible")
	await wait(0.2)
	check(p.bow.charge_level() == 2, "level 2 after ~0.55s")
	await wait(0.35)
	check(p.bow.charge_level() == 3, "level 3 after ~0.9s")
	var hp1 := e.hp
	var hp2 := e2.hp
	_key("attack", false)
	await wait(0.05)
	var arrows := get_tree().get_nodes_in_group("player").size()  # sanity: tree alive
	check(arrows > 0 and not p.bow.charging, "released, no longer charging")
	await wait(1.0)
	var dmg := roundi(GameState.get_stat("damage") * 1.6)
	check(hp1 - e.hp == dmg and hp2 - e2.hp == dmg, "full charge pierces and deals x1.6 (%d, %d)" % [hp1 - e.hp, hp2 - e2.hp])
	# Direct API checks
	var a := p.bow.fire(1, Vector2.RIGHT)
	var b := p.bow.fire(3, Vector2.UP)
	check(a.max_hits == 1 and b.max_hits == 3, "pierce only on full charge")
	check(a.collision_layer == 8 and a.damage == roundi(GameState.get_stat("damage") * 0.6), "player arrow layer 4, x0.6")
	a.queue_free()
	b.queue_free()
	var s := p.bow.fire_spread(Vector2.RIGHT)
	check(s.size() == 3 and not s[0].direction.is_equal_approx(s[2].direction), "heavy spread = 3 arrows")
	for x in s:
		x.queue_free()
	# archer arrow still enemy layer
	var ps: Projectile = load("res://scenes/combat/projectile.tscn").instantiate()
	check(ps.collision_layer == 16, "default projectile is enemy layer 5")
	ps.free()
	# melee disabled with bow: no swing
	p.attacking = false
	_key("attack", true)
	await wait(0.05)
	check(not p.attacking, "no melee swing with bow")
	_key("attack", false)
	root.queue_free()
	GameState.main_hand = old_m
	GameState.off_hand = old_o
