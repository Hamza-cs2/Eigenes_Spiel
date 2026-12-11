extends Node
## S1: counts how many weapons a normal run (act 1-3, 9 levels, loop 0) offers. Builds every level like
## Run does and counts weapon pickups in vaults, weapon offers in shops, and simulates the mini-boss drop roll.
## godot --headless --path . res://tools/qa/weapon_drop_sim.tscn -- [--seeds=10] [--unlock_all]

const LEVEL_SCRIPT := preload("res://scripts/level/level.gd")


func _ready() -> void:
	var seeds := 10
	var unlock_all := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seeds="):
			seeds = int(a.trim_prefix("--seeds="))
		elif a == "--unlock_all":
			unlock_all = true
	var saved_unlocks := MetaState.unlocked.duplicate()
	MetaState.unlocked.clear()
	if unlock_all:
		for w in ItemDB.weapons:
			MetaState.unlocked.append(StringName(w.id))
	var tot := {"vault_rooms": 0, "vault_w": 0, "shops": 0, "shop_w": 0, "minibosses": 0, "mb_w": 0, "other_w": 0}
	var per_run: Array[int] = []
	for s in seeds:
		var r := await _sim_run(1000 + s * 7919)
		for k in r:
			tot[k] += r[k]
		per_run.append(r.vault_w + r.shop_w + r.mb_w + r.other_w)
		print("seed %d: %s" % [s, r])
	MetaState.unlocked.clear()
	MetaState.unlocked.append_array(saved_unlocks)
	var n := float(seeds)
	print("=== %d runs (%s) per run avg: vault rooms %.1f -> weapons %.2f | shops %.1f -> weapon offers %.2f | mini bosses %.1f -> weapon drops %.2f | other %.2f | total %.2f (min %d, max %d)" % [
		seeds, "all unlocked" if unlock_all else "fresh save", tot.vault_rooms / n, tot.vault_w / n, tot.shops / n, tot.shop_w / n,
		tot.minibosses / n, tot.mb_w / n, tot.other_w / n, per_run.reduce(func(a, b): return a + b, 0) / n, per_run.min(), per_run.max()])
	get_tree().quit(0)


func _sim_run(seed_value: int) -> Dictionary:
	var out := {"vault_rooms": 0, "vault_w": 0, "shops": 0, "shop_w": 0, "minibosses": 0, "mb_w": 0, "other_w": 0}
	GameState.start_new_run()
	GameState.rng.seed = seed_value
	var mb_rng := RandomNumberGenerator.new()
	mb_rng.seed = seed_value + 1
	var bal := Balance.get_default()
	for lvl_i in GameState.ACTS * GameState.ACT_LENGTH:
		GameState.advance_level()
		var boss_stage := GameState.is_boss_level()
		var with_defense := not boss_stage and GameState.should_spawn_defense()
		GameState.enter_region(GameState.next_region_id if GameState.next_region_id != "" else RouteData.get_default().first_region(1))
		var level: Level = LEVEL_SCRIPT.new()
		add_child(level)
		level.position = Vector2(60000, 60000)
		level.region_id = GameState.region_id
		level.exit_options = RouteData.get_default().exit_options(GameState.act, GameState.act_level, GameState.visited_regions, GameState.rng)
		GameState.set_route_doors(level.exit_options)
		level.build(GameState.rng, GameState.depth, 0, with_defense, boss_stage)
		if level.has_defense:
			GameState.levels_since_defense = 0
		else:
			GameState.levels_since_defense += 1
		await get_tree().process_frame
		await get_tree().process_frame
		for room in level.rooms:
			var weapons := 0
			for c in room.find_children("*", "", true, false):
				if c is EquipmentPickup and c.equipment is WeaponData:
					weapons += 1
				elif c is ShopPedestal and c.offer is WeaponData:
					out.shop_w += 1
			if room.vault:
				out.vault_rooms += 1
				out.vault_w += weapons
			else:
				out.other_w += weapons
			if room.room_type == RoomTemplate.RoomType.SHOP:
				out.shops += 1
			if room.room_type == RoomTemplate.RoomType.MINIBOSS:
				out.minibosses += 1
				# same roll as BossArena._on_boss_dead (needs a kill, so simulated here)
				var rarity := ItemData.Rarity.LEGENDARY if mb_rng.randf() < 0.2 else ItemData.Rarity.RARE
				if mb_rng.randf() < bal.miniboss_equipment_chance and EquipmentPickup.roll(rarity, mb_rng) is WeaponData:
					out.mb_w += 1
		if not level.exit_options.is_empty():
			var normal := level.exit_options.filter(func(id: String) -> bool: return RegionData.by_id(id) == null or not RegionData.by_id(id).is_hard)
			var opts: Array = normal if not normal.is_empty() else level.exit_options
			GameState.next_region_id = opts[GameState.rng.randi_range(0, opts.size() - 1)]
		level.queue_free()
		await get_tree().process_frame
	GameState.run_active = false
	return out
