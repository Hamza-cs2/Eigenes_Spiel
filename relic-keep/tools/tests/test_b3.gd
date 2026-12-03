extends TestCase
## B3/B4: Frost Colossus spawns as Act 2 boss, ice slam leaves ice patches, icicle applies freeze, phase 2 triggers.


func run() -> void:
	GameState.start_new_run()
	GameState.depth = 6 # act 2 boss level
	GameState.act = 2
	GameState.act_level = GameState.ACT_LENGTH
	check(GameState.is_boss_level(), "act 2 boss level")
	var lv := Level.new()
	runner.add_child(lv)
	lv.region_id = "ossuary"
	lv.build(GameState.rng, GameState.depth, 0, false, true)
	lv.position = Vector2(50000, 50000)
	var arena: BossArena
	for r in lv.rooms:
		if r is BossArena:
			arena = r
	check(arena != null and arena.boss is FrostColossus, "act 2 arena spawns Frost Colossus")
	if arena == null or not arena.boss is FrostColossus:
		lv.queue_free()
		return
	var boss: FrostColossus = arena.boss
	check(boss.max_hp >= 1000 and boss.boss_title == tr("BOSS_FROST_COLOSSUS") and boss.boss_title != "BOSS_FROST_COLOSSUS", "boss title translated")
	var root := boss.get_parent()
	var before := get_tree().get_nodes_in_group("ice_patches").size()
	boss._attack_ice_slam()
	await wait(1.0)
	check(get_tree().get_nodes_in_group("ice_patches").size() > before, "ice slam creates ice patches")
	# player slippery on ice
	var player: Player = load("res://scenes/player/player.tscn").instantiate()
	player.position = root.to_local(boss.global_position + Vector2(60, -20))
	root.add_child(player)
	await wait(0.5)
	check(player.ice_contacts > 0, "player ice contact counter works")
	# icicle freeze
	boss.busy = false
	var ic: Icicle = boss.icicle_scene.instantiate()
	ic.setup_at(player.position + Vector2(0, 30), 60.0, 5, boss)
	ic.telegraph = 0.1
	root.add_child(ic)
	await wait(1.2)
	check(player.status.has_status(&"freeze"), "icicle applies freeze")
	# phase 2
	check(boss.phase == 1, "starts in phase 1")
	boss.active = true
	boss.target = player
	boss.hp = int(boss.max_hp * 0.4)
	boss._ai(0.016)
	check(boss.phase == 2, "phase 2 at 50%")
	check("summon" in boss.attacks and boss.summon_kinds.has("flyer"), "phase 2 summons flyers")
	player.queue_free()
	lv.queue_free()
