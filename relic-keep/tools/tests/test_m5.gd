extends TestCase
## M5: unlock system, blueprints, collector.


func run() -> void:
	var saved_shards := MetaState.shards
	var saved_unlocked := MetaState.unlocked.duplicate()
	var saved_flags := MetaState.flags.duplicate()
	var saved_path := MetaState.save_path
	MetaState.save_path = "user://test_m5.json"
	MetaState.unlocked = []
	MetaState.flags = {}
	MetaState.shards = 0

	var locked := ItemDB.locked_items()
	check(locked.size() >= 7, ">= 7 locked items by default (got %d)" % locked.size())
	var rng := RandomNumberGenerator.new()
	var seen := false
	for i in 300:
		for r in [ItemData.Rarity.RARE, ItemData.Rarity.LEGENDARY]:
			if ItemDB.random_relic(r, rng).resource_path.get_file() in ["blade_of_ages.tres", "wings_of_dawn.tres", "vampire_fang.tres"]:
				seen = true
		var w := ItemDB.random_weapon(ItemData.Rarity.RARE, rng)
		if w and w.id in ["iron_shield", "parry_dagger"]:
			seen = true
		var k := ItemDB.random_skill(ItemData.Rarity.RARE, rng)
		if k and k.id == &"frost_nova":
			seen = true
	check(not seen, "locked items never roll")

	var bp := BlueprintPickup.drop(self, Vector2(5000, 5000), &"blade_of_ages")
	await wait(0.1)
	check(bp != null and is_instance_valid(bp), "blueprint spawned")
	bp.collect()
	check(MetaState.get_flag(&"blueprint_blade_of_ages") == true, "pickup sets blueprint flag")
	check(not MetaState.is_unlocked(&"blade_of_ages"), "found != unlocked")

	check(not CollectorMenu.try_unlock(&"blade_of_ages"), "not enough shards fails")
	check(not CollectorMenu.try_unlock(&"iron_shield"), "no blueprint fails")
	MetaState.shards = 200
	check(CollectorMenu.try_unlock(&"blade_of_ages") and MetaState.shards == 60, "unlock pays cost")
	var rolled := false
	for i in 300:
		if ItemDB.random_relic(ItemData.Rarity.LEGENDARY, rng).resource_path.get_file() == "blade_of_ages.tres":
			rolled = true
	check(rolled, "unlocked item rolls")

	var menu := (load("res://scenes/ui/collector_menu.tscn") as PackedScene).instantiate() as CollectorMenu
	get_tree().root.add_child(menu)
	await wait(0.1)
	check(menu.buttons.is_empty(), "menu lists only found+locked")
	menu.close()
	get_tree().paused = false

	MetaState.shards = saved_shards
	MetaState.unlocked = saved_unlocked
	MetaState.flags = saved_flags
	MetaState.save_path = saved_path
