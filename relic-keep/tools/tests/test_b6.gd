extends TestCase
## B6/B7: Ash King phases 2/3 at 60%/25% (roar, embers, burning floor, edges, fire wave), death sequence drops loot;
## ending screen typewriter -> loop + 1 keeps inventory, MetaState best loop / fastest clear.


func run() -> void:
	await _test_boss()
	await _test_ending()


func _hurt(boss: Enemy, amount: int) -> void:
	var info := DamageInfo.new()
	info.amount = amount
	info.origin = boss.global_position + Vector2(-20, 0)
	boss._on_hurt(info)


func _test_boss() -> void:
	GameState.start_new_run()
	GameState.depth = 9
	GameState.act = 3
	GameState.act_level = GameState.ACT_LENGTH
	var lv := Level.new()
	runner.add_child(lv)
	lv.region_id = "throne_of_ash"
	lv.build(GameState.rng, GameState.depth, 0, false, true)
	lv.position = Vector2(60000, 50000)
	var arena: BossArena
	for r in lv.rooms:
		if r is BossArena:
			arena = r
	check(arena != null and arena.boss is AshKing, "act 3 arena spawns Ash King")
	if arena == null or not arena.boss is AshKing:
		lv.queue_free()
		return
	var boss: AshKing = arena.boss
	var root := boss.get_parent()
	var player: Player = load("res://scenes/player/player.tscn").instantiate()
	player.position = root.to_local(boss.global_position + Vector2(-80, -20))
	root.add_child(player)
	var hidden: Array[Node] = []
	for other in get_tree().get_nodes_in_group("player"):
		if other != player:
			other.remove_from_group("player")
			hidden.append(other)
	await wait(0.4)
	arena.started = true # no doors / music needed
	boss.activate()
	boss.target = player
	boss._pause = 9999.0
	var died := [false]
	boss.died.connect(func(_e: Enemy) -> void: died[0] = true)
	var phb := player.get_node_or_null("Hurtbox") as Area2D
	if phb: # keep the test player alive (embers / fires)
		phb.set_deferred("monitoring", false)
		phb.set_deferred("monitorable", false)
	# --- phase 2 at 60%
	boss.hp = int(boss.max_hp * 0.65)
	boss._ai(0.016)
	check(boss.phase == 1, "still phase 1 at 65%")
	boss.hp = int(boss.max_hp * 0.59)
	boss._ai(0.016)
	check(boss.phase == 2, "phase 2 at 60%")
	check(boss.invulnerable and boss.busy, "phase 2 roar: invulnerable + busy")
	var hp_before := boss.hp
	_hurt(boss, 50)
	check(boss.hp == hp_before, "no damage during roar")
	check(boss.embers_alive() == 2, "phase 2 summons 2 embers (%d)" % boss.embers_alive())
	var span := boss.arena_span()
	check(span.y - span.x > 100.0 and span.x < boss.global_position.x and span.y > boss.global_position.x, "arena span measured (%.0f)" % (span.y - span.x))
	await wait(boss.roar_time + 0.2)
	check(not boss.invulnerable and not boss.busy, "roar ends")
	boss._pause = 9999.0
	# burning floor pattern
	var fires := boss.ignite_floor(0)
	check(fires.size() == boss.floor_sections / 2, "every other floor section ignites")
	var all_hazard := true
	for f in fires:
		all_hazard = all_hazard and f.is_in_group("hazards") and not f.is_burning()
	check(all_hazard, "floor fires are hazards and telegraph first")
	await wait(fires[0].telegraph + 0.1)
	check(is_instance_valid(fires[0]) and fires[0].is_burning(), "floor fire burns after telegraph")
	# --- phase 3 at 25%
	boss.hp = int(boss.max_hp * 0.24)
	boss._ai(0.016)
	check(boss.phase == 3 and boss.invulnerable, "phase 3 at 25% with roar")
	check(boss._speed() < 0.7, "phase 3 is faster")
	var edges := 0
	for f in get_tree().get_nodes_in_group("floor_fires"):
		if f.burn_time < 0.0:
			edges += 1
	check(edges == 2, "arena edges burn in phase 3 (%d)" % edges)
	await wait(boss.roar_time + 0.2)
	boss._pause = 9999.0
	var wave := boss.spawn_fire_wave()
	check(wave != null and wave.is_in_group("hazards"), "fire wave spawned")
	var x0 := wave.global_position.x
	await wait(0.3)
	check(is_instance_valid(wave) and absf(wave.global_position.x - x0) > 20.0, "fire wave sweeps")
	# --- death
	var shards_before := GameState.run_shards
	boss.hp = 5
	_hurt(boss, 50)
	check(boss.dying and not boss.dead and Engine.time_scale < 1.0, "death sequence: slow-mo")
	await wait(1.5)
	check(died[0] and is_equal_approx(Engine.time_scale, 1.0), "boss dead, time scale restored")
	await wait(0.2)
	# shards may already have flown into the nearby player (magnet) -> count those too
	var shards := 1 if GameState.run_shards > shards_before else 0
	var items := 0
	for c in arena.get_children():
		if c is LootPickup and c.kind == LootPickup.Kind.SHARD:
			shards += 1
		elif c is ItemPickup:
			items += 1
	check(shards > 0 and items > 0, "death drops shards (%d) + item (%d)" % [shards, items])
	var edges_left := 0
	for f in get_tree().get_nodes_in_group("floor_fires"):
		if not f.is_queued_for_deletion() and f.burn_time < 0.0:
			edges_left += 1
	check(edges_left == 0, "edge fires removed on death")
	Engine.time_scale = 1.0
	player.queue_free()
	lv.queue_free()
	for other in hidden:
		if is_instance_valid(other):
			other.add_to_group("player")
	GameState.run_active = false


func _test_ending() -> void:
	var saved_path := MetaState.save_path
	MetaState.save_path = "user://test_b6_meta.json"
	var saved_stats: Dictionary = MetaState.stats.duplicate()
	MetaState.stats["best_loop"] = 0
	MetaState.stats["fastest_clear"] = 0.0
	GameState.start_new_run()
	GameState.add_coins(40)
	var relic := ItemDB.random_relic(ItemData.Rarity.COMMON, GameState.rng)
	GameState.add_item(relic)
	GameState.loop_start_msec = Time.get_ticks_msec() - 300000 # 5 min loop
	var t := GameState.clear_loop()
	check(t >= 299.0 and absf(float(MetaState.stats["fastest_clear"]) - t) < 0.01, "fastest clear recorded (%.0f)" % t)
	GameState.loop_start_msec = Time.get_ticks_msec() - 600000
	GameState.clear_loop()
	check(float(MetaState.stats["fastest_clear"]) < 400.0, "slower clear keeps the fastest")
	var screen: EndingScreen = load("res://scenes/ui/ending_screen.tscn").instantiate()
	screen.clear_time = t
	runner.add_child(screen)
	await wait(0.1)
	check(screen.text_label.text == tr("LORE_ENDING_1") and screen.text_label.text != "LORE_ENDING_1", "ending shows lore line 1")
	check(screen.is_typing(), "typewriter running")
	check(not screen.buttons.visible, "choices hidden while text runs")
	var ev := InputEventAction.new()
	ev.action = &"interact"
	ev.pressed = true
	Input.parse_input_event(ev)
	await wait(0.05)
	var ev_up := InputEventAction.new()
	ev_up.action = &"interact"
	Input.parse_input_event(ev_up)
	check(not screen.is_typing() and screen.line == 0, "E completes the line")
	for i in 6:
		screen.advance()
	check(screen.finished and screen.buttons.visible, "after 3 lines: choices shown")
	check(screen.continue_button.text == tr("END_CONTINUE_LOOP") % 1, "continue button says loop 1")
	var pressed := [false, false]
	screen.continue_pressed.connect(func() -> void: pressed[0] = true)
	screen.hub_pressed.connect(func() -> void: pressed[1] = true)
	screen.continue_button.pressed.emit()
	screen.hub_button.pressed.emit()
	check(pressed[0] and pressed[1], "continue / hub signals")
	screen.queue_free()
	GameState.start_next_loop()
	GameState.advance_level()
	check(GameState.loop == 1 and GameState.act == 1, "ending -> loop 1, act 1")
	check(GameState.coins == 40 and GameState.items.has(relic), "inventory kept on loop")
	check(int(MetaState.stats["best_loop"]) == 1, "MetaState best loop updated")
	GameState.run_active = false
	MetaState.stats = saved_stats
	MetaState.save_path = saved_path
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_b6_meta.json"))
