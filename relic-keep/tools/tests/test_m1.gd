extends TestCase
## M1: shards.


func run() -> void:
	GameState.start_new_run()
	var meta := MetaState
	var old_shards: int = meta.shards
	var old_lvl: int = meta.get_perm_level(&"shard_keep")
	meta.set_perm_level(&"shard_keep", 0)
	var s: LootPickup = load("res://scenes/items/shard.tscn").instantiate()
	s.value = 4
	s.position = Vector2(5000, 0)
	add_child(s)
	s._collect()
	check(GameState.run_shards == 4, "pickup adds shards")
	GameState.in_hard_region = true
	GameState.add_shards(3)
	check(GameState.run_shards == 10, "hard region x2")
	GameState.in_hard_region = false
	GameState.run_shards = 100
	GameState.end_run()
	check(meta.shards == old_shards + 50, "death keeps 50%")
	check(GameState.last_run["shards_kept"] == 50, "last_run kept")
	GameState.start_new_run()
	meta.set_perm_level(&"shard_keep", 1)
	GameState.run_shards = 100
	check(is_equal_approx(GameState.shard_keep_pct(), 0.6), "60% at level 1")
	meta.set_perm_level(&"shard_keep", 20)
	check(is_equal_approx(GameState.shard_keep_pct(), 0.9), "capped at 90%")
	meta.set_perm_level(&"shard_keep", old_lvl)
	GameState.run_shards = 7
	GameState.start_next_loop()
	check(GameState.run_shards == 7, "loop keeps run_shards")
	GameState.run_active = false
	meta.shards = old_shards
