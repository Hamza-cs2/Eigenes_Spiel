extends TestCase
## W7 + K4: weapons and skills as loot.


func run() -> void:
	GameState.start_new_run()
	for id in ["wooden_shield", "iron_shield", "parry_dagger", "hunting_bow"]:
		check(ItemDB.weapon_by_id(id).lootable, "%s lootable" % id)
	check(not ItemDB.weapon_by_id("test_buckler").lootable, "buckler not lootable")
	check(not ItemDB.skill_by_id("test_pulse").lootable, "test_pulse not lootable")
	var bal := Balance.get_default()
	check(is_equal_approx(bal.shop_weapon_chance, 0.25) and is_equal_approx(bal.shop_skill_chance, 0.2), "loot balance")

	var room := Node2D.new()
	room.position = Vector2(6000, 6000)
	add_child(room)
	var rusty := GameState.main_hand
	var bow := ItemDB.weapon_by_id("hunting_bow")
	var shield := ItemDB.weapon_by_id("wooden_shield")
	var fb := ItemDB.skill_by_id("fire_bomb")
	var bt := ItemDB.skill_by_id("bear_trap")
	var fn := ItemDB.skill_by_id("frost_nova")

	# Weapon pickup: 2H bow replaces rusty sword, rusty drops.
	var p := EquipmentPickup.spawn(room, bow, Vector2(10, 0))
	await wait(0.1)
	check(p.is_inside_tree(), "pickup spawned")
	check(p.prompt.text.contains("Hunting") or p.prompt.text.contains(bow.weapon_name), "prompt shows name")
	check(p.take(), "take bow")
	await wait(0.1)
	check(GameState.main_hand == bow, "bow equipped")
	check(_count(room) == 1 and _has(room, rusty), "rusty sword dropped as pickup")
	# Shield refused while 2H.
	var sp := EquipmentPickup.spawn(room, shield, Vector2(40, 0))
	await wait(0.1)
	check(not sp.take() and GameState.off_hand == null, "off-hand refused with 2H")
	# Back to 1H, then shield, then 2H drops the off-hand.
	GameState.equip_weapon(rusty)
	check(sp.take() and GameState.off_hand == shield, "shield to off-hand")
	await wait(0.1)
	var bp := EquipmentPickup.spawn(room, bow, Vector2(80, 0))
	await wait(0.1)
	bp.take()
	await wait(0.1)
	check(GameState.off_hand == null and _has(room, shield) and _has(room, rusty), "2H drops main + off-hand")

	# Skills: first empty slot, then slot 0 swap.
	var s1 := EquipmentPickup.spawn(room, fb, Vector2(120, 0))
	var s2 := EquipmentPickup.spawn(room, bt, Vector2(140, 0))
	var s3 := EquipmentPickup.spawn(room, fn, Vector2(160, 0))
	await wait(0.1)
	s1.take()
	check(GameState.skills[0] == fb and GameState.skills[1] == null, "skill into slot 1")
	s2.take()
	check(GameState.skills[1] == bt, "skill into slot 2")
	s3.take()
	await wait(0.1)
	check(GameState.skills[0] == fn and GameState.skills[1] == bt and _has(room, fb), "full: swap slot 1, old drops")

	# Sell
	var sellp := EquipmentPickup.spawn(room, fb, Vector2(200, 0))
	await wait(0.1)
	check(sellp.sell() > 0, "sell value > 0")
	check(EquipmentPickup.stats_text(bow).contains("2H") and EquipmentPickup.stats_text(fb).contains("cooldown"), "stats text")

	# Shop pedestal selling equipment
	GameState.coins = 1000
	var ped: ShopPedestal = load("res://scenes/items/shop_pedestal.tscn").instantiate()
	ped.offer = bt
	ped.price = 10
	ped.position = Vector2(-50, 0)
	room.add_child(ped)
	await wait(0.1)
	check(ped.buy() and GameState.skills[0] == bt, "pedestal sells a skill")
	check(ped._offer_name() == bt.skill_name, "pedestal name")

	# Roll helper
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var seen := {}
	for i in 40:
		var r := EquipmentPickup.roll(ItemData.Rarity.COMMON, rng)
		check(r != null and EquipmentPickup.is_equipment(r), "roll gives equipment")
		seen[r is WeaponData] = true
	check(seen.size() == 2, "roll gives both weapons and skills")

	# Inventory panel shows equipment
	var panel: InventoryPanel = load("res://scenes/ui/inventory_panel.tscn").instantiate()
	add_child(panel)
	panel.refresh()
	var txt := ""
	for l in panel.find_children("*", "Label", true, false):
		txt += l.text + "\n"
	check(txt.contains("Main hand") and txt.contains(bow.weapon_name) and txt.contains("Skill Q"), "inventory lists equipment")
	panel.queue_free()
	room.queue_free()
	GameState.start_new_run()


func _count(room: Node) -> int:
	var n := 0
	for c in room.get_children():
		if c is EquipmentPickup and not c.is_queued_for_deletion():
			n += 1
	return n


func _has(room: Node, res: Resource) -> bool:
	for c in room.get_children():
		if c is EquipmentPickup and c.equipment == res and not c.is_queued_for_deletion():
			return true
	return false
