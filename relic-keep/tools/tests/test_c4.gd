extends TestCase
## C4: acts, act_level, loop.


func run() -> void:
	GameState.start_new_run()
	var expect_act := [1, 1, 1, 2, 2, 2, 3, 3, 3]
	var ok := true
	var boss_ok := true
	for i in 9:
		GameState.advance_level()
		ok = ok and GameState.depth == i + 1 and GameState.act == expect_act[i] and GameState.act_level == i % 3 + 1
		boss_ok = boss_ok and (GameState.is_boss_level() == ((i + 1) % 3 == 0))
	check(ok, "act/act_level advance over 9 levels")
	check(boss_ok, "boss on levels 3/6/9")
	var hp0 := GameState.enemy_hp_mult()
	var dmg0 := GameState.enemy_damage_mult()
	GameState.add_coins(50)
	GameState.add_key()
	var relic := ItemDB.random_relic(ItemData.Rarity.COMMON, GameState.rng)
	GameState.add_item(relic)
	var depth_before := GameState.depth
	GameState.start_next_loop()
	check(GameState.loop == 1, "loop is 1")
	GameState.advance_level()
	check(GameState.act == 1 and GameState.act_level == 1, "back to act 1 level 1")
	check(GameState.depth == depth_before + 1, "depth continues")
	check(GameState.coins == 50 and GameState.keys == 1 and GameState.items.size() == 1, "inventory kept")
	# same act_level (1), loop 1 vs loop 0 (depth 1)
	check(GameState.enemy_hp_mult() > 1.0 * GameState.LOOP_HP_MULT - 0.001 and GameState.enemy_hp_mult() > hp0, "loop hp scaling higher")
	check(GameState.enemy_damage_mult() > dmg0, "loop damage scaling higher")
	GameState.run_active = false
