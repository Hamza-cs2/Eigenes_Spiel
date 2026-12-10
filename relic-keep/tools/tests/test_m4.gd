extends TestCase
## M4: perm upgrades + blacksmith.


func run() -> void:
	var all := PermUpgradeData.load_all()
	check(all.size() == 8, "8 perm upgrades loaded")
	for u in all:
		check(u.costs.size() >= u.max_level and tr(u.name_key) != u.name_key, "data+text ok " + String(u.id))
	var saved_shards := MetaState.shards
	var saved_perm := MetaState.perm_upgrades.duplicate()
	var saved_path := MetaState.save_path
	MetaState.save_path = "user://test_m4.json"
	MetaState.perm_upgrades = {}
	MetaState.shards = 0

	var hp := PermUpgradeData.by_id(&"max_hp")
	check(not hp.can_buy(), "unaffordable with 0 shards")
	MetaState.shards = 1000
	check(hp.buy() and hp.level() == 1 and MetaState.shards == 980, "buy deducts cost")
	for i in 4:
		hp.buy()
	check(hp.is_maxed() and hp.next_cost() == -1 and not hp.buy(), "maxed can't buy")

	MetaState.perm_upgrades = {}
	GameState.start_new_run()
	var base_hp := GameState.get_max_hp()
	MetaState.set_perm_level(&"max_hp", 3)
	MetaState.set_perm_level(&"start_coins", 2)
	GameState.start_new_run()
	check(GameState.get_max_hp() == base_hp + 30 and GameState.hp == GameState.get_max_hp(), "max_hp applied, full hp")
	MetaState.set_perm_level(&"starting_relic", 1)
	MetaState.set_perm_level(&"shop_reroll", 1)
	GameState.start_new_run()
	check(GameState.coins == 100, "start coins")
	check(GameState.items.size() == 1 and GameState.items[0].rarity == ItemData.Rarity.COMMON, "starting relic common")
	check(GameState.shop_free_reroll, "reroll flag")
	MetaState.perm_upgrades = {}
	GameState.start_new_run()
	check(GameState.coins == 0 and GameState.items.is_empty() and not GameState.shop_free_reroll, "no perms = no bonus")

	# menu
	MetaState.shards = 50
	var menu: BlacksmithMenu = load("res://scenes/ui/blacksmith_menu.tscn").instantiate()
	get_tree().root.add_child.call_deferred(menu)
	await wait(0.1)
	check(get_tree().paused, "menu pauses")
	check(menu.buttons.size() == 8, "8 rows")
	check(menu.buttons[&"shop_reroll"].disabled and not menu.buttons[&"max_hp"].disabled, "affordability disables")
	menu.buttons[&"max_hp"].pressed.emit()
	await wait(0.1)
	check(MetaState.get_perm_level(&"max_hp") == 1 and MetaState.shards == 30 and menu.shards_label.text.contains("30"), "menu buy works")
	menu.close()
	await wait(0.1)
	check(not get_tree().paused, "unpaused after close")

	# hub npc
	var hub: Node = load("res://scenes/hub/hub.tscn").instantiate()
	get_tree().root.add_child.call_deferred(hub)
	await wait(0.1)
	var bs := hub.get_node_or_null("Blacksmith") as Blacksmith
	check(bs != null and bs.global_position.distance_to(hub.get_node("BlacksmithSpot").global_position) < 1.0, "blacksmith at spot")
	if bs:
		check(bs.talk(), "talk opens menu")
		await wait(0.1)
		check(is_instance_valid(bs.menu) and get_tree().paused, "menu open from npc")
		bs.menu.close()
		await wait(0.1)
	hub.queue_free()

	MetaState.shards = saved_shards
	MetaState.perm_upgrades = saved_perm
	MetaState.save_path = saved_path
	DirAccess.remove_absolute("user://test_m4.json")
	get_tree().paused = false
