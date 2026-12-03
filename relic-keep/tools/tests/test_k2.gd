extends TestCase
## K2: Fire Bomb, Bear Trap, Frost Nova.


func _spawn(room: Node2D, scene: String, off: Vector2) -> Enemy:
	var e: Enemy = load(scene).instantiate()
	room.add_child(e)
	e.global_position = room.global_position + off
	return e


func run() -> void:
	for id in ["fire_bomb", "bear_trap", "frost_nova"]:
		var d := ItemDB.skill_by_id(id)
		check(d != null and d.scene != null and d.icon != null, "%s data loads" % id)
		check(d.lootable, "%s lootable" % id)
	check(ItemDB.skill_by_id("fire_bomb").rarity == ItemData.Rarity.COMMON, "bomb common")
	check(ItemDB.skill_by_id("frost_nova").rarity == ItemData.Rarity.RARE, "nova rare")
	check(not ItemDB.skill_by_id("test_pulse").lootable, "test_pulse not lootable")
	for i in 20:
		var r := ItemDB.random_skill(ItemData.Rarity.COMMON)
		check(r != null and r.id != "test_pulse", "random_skill skips test_pulse")
		if r == null or r.id == "test_pulse":
			break
	GameState.start_new_run()
	var room := Node2D.new()
	room.position = Vector2(5000, 5000)
	add_child(room)
	var floor_body := StaticBody2D.new()
	var fs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(800, 16)
	fs.shape = rect
	floor_body.add_child(fs)
	floor_body.position = Vector2(0, 8)
	room.add_child(floor_body)
	var player: Player = load("res://scenes/player/player.tscn").instantiate()
	room.add_child(player)
	player.global_position = room.global_position + Vector2(-100, -1)
	var caster := player.get_node("SkillCaster") as SkillCaster
	await wait(0.2)

	# Frost Nova
	var e1 := _spawn(room, "res://scenes/enemies/walker.tscn", Vector2(-100 + 40, -1))
	var far := _spawn(room, "res://scenes/enemies/walker.tscn", Vector2(-100 + 150, -1))
	await wait(0.05)
	var hp1 := e1.hp
	var hpf := far.hp
	GameState.equip_skill(0, ItemDB.skill_by_id("frost_nova"))
	check(caster.cast(0), "nova casts")
	await wait(0.4)
	check(e1.hp == hp1 - 10, "nova dmg 10 (%d->%d)" % [hp1, e1.hp])
	check(e1.status.stacks_of(&"freeze") >= 2 or e1.status.is_stunned(), "nova freeze stacks")
	check(far.hp == hpf, "nova out of range")
	check(is_equal_approx(GameState.skill_cd[0], 12.0) or GameState.skill_cd[0] > 11.0, "nova cd 12")
	e1.queue_free()
	far.queue_free()

	# Fire Bomb (thrown right, hits the enemy)
	var e2 := _spawn(room, "res://scenes/enemies/walker.tscn", Vector2(-100 + 90, -1))
	await wait(0.05)
	var hp2 := e2.hp
	GameState.equip_skill(1, ItemDB.skill_by_id("fire_bomb"))
	player.facing = 1
	check(caster.cast(1), "bomb casts")
	await wait(1.6)
	check(e2.hp <= hp2 - 20, "bomb dmg >= 20 (%d->%d)" % [hp2, e2.hp])
	check(e2.status.has_status(&"burn") or e2.dead or e2.hp < hp2 - 20, "bomb burn")
	check(GameState.skill_cd[1] > 6.0 and GameState.skill_cd[1] <= 8.0, "bomb cd 8")
	e2.queue_free()

	# Bear Trap
	GameState.equip_skill(0, ItemDB.skill_by_id("bear_trap"))
	GameState.skill_cd[0] = 0.0
	var e3 := _spawn(room, "res://scenes/enemies/walker.tscn", Vector2(-100 + 80, -1))
	e3.set_physics_process(false)
	var hp3 := e3.hp
	check(caster.cast(0), "trap casts")
	var trap: BearTrapSkill = null
	for c in room.get_children():
		if c is BearTrapSkill:
			trap = c
	check(trap != null, "trap placed")
	await wait(0.1)
	check(not trap.armed, "trap not armed before 0.3 s")
	await wait(0.4)
	check(trap.armed, "trap armed")
	e3.set_physics_process(true)
	e3.global_position = trap.global_position + Vector2(0, -2)
	await wait(0.4)
	check(e3.hp <= hp3 - 15, "trap dmg 15 (%d->%d)" % [hp3, e3.hp])
	check(e3.status.is_stunned(), "trap roots")
	check(e3.status.has_status(&"bleed"), "trap bleed")
	check(trap.triggered, "trap triggered once")
	e3.queue_free()
	room.queue_free()
