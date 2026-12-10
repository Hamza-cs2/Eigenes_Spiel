extends TestCase
## K3: Crossbow Turret, Relic Barrier, Shadow Step.


func _spawn(room: Node2D, off: Vector2) -> Enemy:
	var e: Enemy = load("res://scenes/enemies/walker.tscn").instantiate()
	room.add_child(e)
	e.global_position = room.global_position + off
	return e


func _info(p: Player, amount: int) -> DamageInfo:
	var info := DamageInfo.new()
	info.amount = amount
	info.origin = p.global_position + Vector2(40, 0)
	return info


func _box(room: Node2D, pos: Vector2, size: Vector2) -> StaticBody2D:
	var b := StaticBody2D.new()
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = size
	cs.shape = r
	b.add_child(cs)
	b.position = pos
	room.add_child(b)
	return b


func run() -> void:
	for id in ["crossbow_turret", "relic_barrier", "shadow_step"]:
		var d := ItemDB.skill_by_id(id)
		check(d != null and d.scene != null and d.icon != null and d.lootable, "%s data loads" % id)
		if d:
			check(d.icon.get_width() == 16 and d.icon.get_height() == 16, "%s icon 16x16" % id)
	check(tr("SKILL_SHADOW_STEP") != "SKILL_SHADOW_STEP", "k3 text keys registered")
	GameState.start_new_run()
	GameState.set_mp(1000.0)
	var room := Node2D.new()
	room.position = Vector2(6000, 5000)
	add_child(room)
	_box(room, Vector2(0, 8), Vector2(900, 16))
	var player: Player = load("res://scenes/player/player.tscn").instantiate()
	room.add_child(player)
	player.global_position = room.global_position + Vector2(-200, -1)
	var caster := player.get_node("SkillCaster") as SkillCaster
	await wait(0.2)

	# --- Crossbow Turret
	var e := _spawn(room, Vector2(-200 + 100, -1))
	e.set_physics_process(false)
	var far := _spawn(room, Vector2(-200 + 400, -1))
	far.set_physics_process(false)
	await wait(0.05)
	var hp := e.hp
	var hpf := far.hp
	GameState.equip_skill(0, ItemDB.skill_by_id("crossbow_turret"))
	check(caster.cast(0), "turret casts")
	var turret: CrossbowTurretSkill = null
	for c in room.get_children():
		if c is CrossbowTurretSkill:
			turret = c
	check(turret != null, "turret placed")
	if turret:
		check(is_equal_approx(turret.lifetime, 8.0), "turret lasts 8 s")
		check(turret.nearest_target() == e, "turret targets nearest enemy")
		await wait(1.5)
		check(turret.shots >= 1, "turret fired (%d)" % turret.shots)
		check(e.hp < hp, "turret bolt hits (%d->%d)" % [hp, e.hp])
		check(far.hp == hpf, "out of range enemy untouched")
		turret.lifetime = turret._age + 0.1
		await wait(0.6)
		check(not is_instance_valid(turret), "turret expires")
	e.queue_free()
	far.queue_free()
	await wait(0.05)

	# --- Relic Barrier
	GameState.equip_skill(1, ItemDB.skill_by_id("relic_barrier"))
	GameState.set_mp(GameState.get_max_mp())
	check(caster.cast(1), "barrier casts")
	var barriers := get_tree().get_nodes_in_group("player_barrier")
	check(barriers.size() == 1, "one barrier active")
	var hp0 := GameState.hp
	player._on_hurt(_info(player, 20))
	check(GameState.hp == hp0, "barrier absorbs 20 (%d->%d)" % [hp0, GameState.hp])
	if barriers.size() == 1:
		check((barriers[0] as RelicBarrierSkill).remaining == 10, "barrier 10 left")
	player._on_hurt(_info(player, 25))
	check(GameState.hp == hp0 - 15, "overflow damage goes through (%d)" % GameState.hp)
	check(get_tree().get_nodes_in_group("player_barrier").is_empty(), "barrier breaks at 30")
	player.invincible_timer.stop()

	# --- Shadow Step
	GameState.equip_skill(0, ItemDB.skill_by_id("shadow_step"))
	GameState.skill_cd[0] = 0.0
	GameState.set_mp(GameState.get_max_mp())
	player.facing = 1
	player.next_hit_crit = false
	var x0 := player.global_position.x
	check(caster.cast(0), "shadow step casts")
	check(player.global_position.x > x0 + 60.0, "teleported forward (%.1f)" % (player.global_position.x - x0))
	check(player.next_hit_crit, "next hit crits")
	check(player._roll_crit() and not player.next_hit_crit, "crit consumed once")
	await wait(0.1)
	# wall stops the step
	var wall := _box(room, room.to_local(player.global_position) + Vector2(40, -16), Vector2(16, 64))
	await wait(0.05)
	GameState.skill_cd[0] = 0.0
	GameState.set_mp(GameState.get_max_mp())
	var x1 := player.global_position.x
	check(caster.cast(0), "shadow step casts again")
	check(player.global_position.x < wall.global_position.x - 8.0 + 0.5, "does not pass the wall (%.1f)" % (player.global_position.x - x1))
	room.queue_free()
	await wait(0.05)
