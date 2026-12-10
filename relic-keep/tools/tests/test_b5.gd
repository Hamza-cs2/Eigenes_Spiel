extends TestCase
## B5: Ash King spawns as Act 3 boss, pillars burn the player, dive lands near the player, phase 2 triggers.


func run() -> void:
	GameState.start_new_run()
	GameState.depth = 9
	GameState.act = 3
	GameState.act_level = GameState.ACT_LENGTH
	var lv := Level.new()
	runner.add_child(lv)
	lv.region_id = "throne_of_ash"
	lv.build(GameState.rng, GameState.depth, 0, false, true)
	lv.position = Vector2(50000, 50000)
	var arena: BossArena
	for r in lv.rooms:
		if r is BossArena:
			arena = r
	check(arena != null and arena.boss is AshKing, "act 3 arena spawns Ash King")
	if arena == null or not arena.boss is AshKing:
		lv.queue_free()
		return
	var boss: AshKing = arena.boss
	check(boss.max_hp >= 1500 and boss.boss_title != "BOSS_ASH_KING" and boss.boss_title != "", "1500 HP, title translated")
	var root := boss.get_parent()
	var player: Player = load("res://scenes/player/player.tscn").instantiate()
	player.position = root.to_local(boss.global_position + Vector2(-80, -20))
	root.add_child(player)
	var hidden: Array[Node] = []
	for other in get_tree().get_nodes_in_group("player"): # leftover players from other tests would steal the boss's target
		if other != player:
			other.remove_from_group("player")
			hidden.append(other)
	await wait(0.3)
	boss.active = true
	boss.target = player
	boss._pause = 9999.0 # keep the AI from starting its own attacks
	# pillars
	var pillars := boss.spawn_pillars(4)
	check(pillars.size() == 4, "4 pillars spawned")
	var under: FirePillar = pillars[0]
	check(absf(under.global_position.x - player.global_position.x) < 2.0, "one pillar under the player")
	await wait(1.3)
	check(player.status.has_status(&"burn"), "pillar applies burn")
	# dive
	boss.busy = false
	boss._pause = 9999.0
	var floor_y := boss.global_position.y
	player.global_position.x = boss.global_position.x + 70.0
	boss._attack_dive()
	await wait(0.6)
	player.global_position.x = boss.global_position.x - 60.0
	var last_x := player.global_position.x
	await wait(2.2)
	check(absf(boss.global_position.x - last_x) < 50.0, "dive lands near player's last position (%.0f vs %.0f)" % [boss.global_position.x, last_x])
	check(boss.sprite.visible and boss.uses_gravity and boss.collision_layer == 4, "boss restored after dive")
	await wait(1.0)
	# phase 2
	boss.busy = false
	check(boss.phase == 1, "starts in phase 1")
	boss.hp = int(boss.max_hp * 0.4)
	boss._ai(0.016)
	check(boss.phase == 2, "phase 2 at 50%")
	player.queue_free()
	lv.queue_free()
	for other in hidden:
		if is_instance_valid(other):
			other.add_to_group("player")
