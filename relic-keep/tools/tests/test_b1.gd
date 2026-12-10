extends TestCase
## B1: act route (RouteData), exits never repeat, boss exit offers next act + hard, hard portal start.


func _build(opts: Array[String]) -> Level:
	var lv := Level.new()
	runner.add_child(lv)
	lv.region_id = GameState.region_id
	lv.exit_options = opts
	lv.build(GameState.rng, GameState.depth, 0, false, GameState.is_boss_level())
	lv.position = Vector2(50000, 50000)
	return lv


func _step(next_id: String) -> void:
	GameState.advance_level()
	GameState.enter_region(next_id)


func run() -> void:
	var route := RouteData.get_default()
	check(route != null and route.acts.size() == 3, "route.tres has 3 acts")
	GameState.start_new_run()
	check(GameState.next_region_id == "prison_depths", "act 1 starts in prison_depths")
	_step(GameState.next_region_id)
	check(GameState.act == 1 and GameState.act_level == 1 and GameState.region_id == "prison_depths", "L1 = Prison Depths")
	var opts := route.exit_options(1, 1, GameState.visited_regions, GameState.rng)
	check(opts.size() == 2 and not opts.has("prison_depths"), "L1 exits offer 2 unvisited")
	var lv := _build(opts)
	var labels: Array[String] = []
	for r in lv.rooms:
		for c in r.get_children():
			if c is ExitDoor:
				labels.append(c.prompt.text)
	check(labels.size() == 2 and labels.any(func(t: String) -> bool: return t.contains(tr(RegionData.by_id(opts[0]).name_key))), "exit prompt shows region name " + str(labels))
	lv.queue_free()
	_step(opts[0])
	opts = route.exit_options(1, 2, GameState.visited_regions, GameState.rng)
	check(not opts.is_empty() and not GameState.visited_regions.has(opts[0]), "L2 exits skip visited")
	_step(opts[0])
	check(GameState.is_boss_level(), "L3 boss")
	check(MetaState.get_flag(&"hard_act1_unlocked"), "reaching act 1 boss sets hard flag")
	opts = route.exit_options(1, 3, GameState.visited_regions, GameState.rng)
	check(opts.size() == 3 and opts[2] == "collapsing_mine", "boss exit: 2 next-act options + hard")
	lv = _build(opts)
	var arena: BossArena
	for r in lv.rooms:
		if r is BossArena:
			arena = r
	check(arena != null and arena.exit_doors.size() == 3, "boss arena has 3 doors")
	if arena:
		check(arena.exit_doors[2].prompt.text == "Sealed - defeat the boss", "doors sealed")
		var skull: ExitDoor = arena.exit_doors[2]
		skull.set_locked(false)
		skull.prompt.text = skull.get_meta("open_text")
		check(skull.prompt.text.contains("☠ "), "skull door marked")
	lv.queue_free()
	# take hard in act 2
	var depth_before := GameState.depth
	_step("collapsing_mine")
	check(GameState.act == 2 and GameState.act_level == 1 and GameState.region_hard, "hard region is act 2 level 1")
	var mult_hard := GameState.enemy_hp_mult()
	GameState.region_hard = false
	check(mult_hard > GameState.enemy_hp_mult(), "hard region scales deeper")
	GameState.region_hard = true
	GameState.advance_level()
	check(GameState.act == 2 and GameState.is_boss_level() and GameState.depth == depth_before + 3, "after hard: next is boss")
	# normal route in act 2 not hard
	GameState.run_active = false
	# hard portal start
	GameState.start_new_run(true)
	check(GameState.next_region_id == "sunken_catacombs", "hard start = sunken_catacombs")
	GameState.run_active = false
