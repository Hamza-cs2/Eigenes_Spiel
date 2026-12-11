extends TestCase
## S1: start kits (data/run/start_kits.tres), worn starter weapons, held weapon sprites, HUD names + pickup toast.

const WORN := ["worn_sword", "worn_hand_axe", "worn_mace", "worn_rapier", "worn_greatsword", "worn_spear",
		"worn_war_hammer", "worn_shield", "worn_throwing_knives", "worn_hand_crossbow"]


func run() -> void:
	var old_m: WeaponData = GameState.main_hand
	var old_o: WeaponData = GameState.off_hand
	_check_data()
	_check_kit_rolls()
	await _check_held_sprites()
	await _check_hud()
	await _check_real_run()
	GameState.start_kits_enabled = false
	GameState.main_hand = old_m
	GameState.off_hand = old_o


func _combo_dps(w: WeaponData) -> float:
	var dmg := 0.0
	var t := 0.0
	for a in w.light_combo:
		dmg += a.damage_mult
		t += a.windup + a.active + a.recovery
	return dmg / (t / w.attack_speed_mult)


func _check_data() -> void:
	var rusty := ItemDB.weapon_by_id("rusty_sword")
	for id in WORN:
		var w := ItemDB.weapon_by_id(id)
		check(w != null, "%s auto-loaded" % id)
		if w == null:
			continue
		check(not w.lootable and w.rarity == ItemData.Rarity.COMMON and w.price <= 20, "%s: common, not lootable, cheap" % id)
		check(w.weapon_name.begins_with("Worn"), "%s named Worn" % id)
		if not w.light_combo.is_empty():
			check(_combo_dps(w) <= _combo_dps(rusty) * 1.1, "%s not stronger than Rusty Sword (%.2f vs %.2f)" % [id, _combo_dps(w), _combo_dps(rusty)])
			check(w.heavy.statuses.is_empty() and w.light_combo.all(func(a: AttackData) -> bool: return a.statuses.is_empty()), "%s has no status effects" % id)
		else:
			check(w.type == WeaponData.Type.OFF_HAND and w.offhand_scene != null, "%s is an off-hand with a scene" % id)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var leaked := false
	for i in 200:
		var r := ItemDB.random_weapon(ItemData.Rarity.COMMON, rng)
		if r and r.id.begins_with("worn_"):
			leaked = true
	check(not leaked, "worn weapons never roll as loot")
	var kits := StartKits.get_default()
	check(kits != null and kits.kits.size() == 3, "start_kits.tres has 3 kits")
	if kits == null:
		return
	for k in kits.kits:
		check(not k.main_pool.is_empty(), "kit %s has a main pool" % k.id)
	var by_id := {}
	for k in kits.kits:
		by_id[k.id] = k
	var sk: StartKit = by_id.get("shield_1h")
	check(sk != null and sk.main_pool.all(func(w: WeaponData) -> bool: return w.type == WeaponData.Type.ONE_HANDED)
			and sk.off_pool.all(func(w: WeaponData) -> bool: return w.offhand_scene and w.offhand_scene.resource_path.contains("shield")), "shield kit = 1H + shield")
	var tk: StartKit = by_id.get("two_handed")
	check(tk != null and tk.main_pool.all(func(w: WeaponData) -> bool: return w.is_two_handed()) and tk.off_pool.is_empty(), "2H kit = two-handers only")
	var rk: StartKit = by_id.get("ranged_offhand")
	check(rk != null and rk.off_pool.size() >= 2 and rk.off_pool.all(func(w: WeaponData) -> bool: return w.type == WeaponData.Type.OFF_HAND and not w.offhand_scene.resource_path.contains("shield")),
			"ranged kit = 1H + knives/crossbow")


func _check_kit_rolls() -> void:
	GameState.start_kits_enabled = false
	GameState.start_new_run()
	GameState.apply_start_kit()
	check(GameState.main_hand.id == "rusty_sword" and GameState.off_hand == null and GameState.start_kit_id == "", "kits off: plain Rusty Sword start")
	GameState.start_kits_enabled = true
	var seen_kits := {}
	var seen_main := {}
	var seen_off := {}
	var ok := true
	for i in 60:
		GameState.start_new_run()
		GameState.rng.seed = 1000 + i
		GameState.apply_start_kit()
		var m := GameState.main_hand
		var o := GameState.off_hand
		seen_kits[GameState.start_kit_id] = true
		seen_main[m.id] = true
		if o:
			seen_off[o.id] = true
		match GameState.start_kit_id:
			"shield_1h": ok = ok and m.type == WeaponData.Type.ONE_HANDED and o != null and o.id == "worn_shield"
			"two_handed": ok = ok and m.is_two_handed() and o == null
			"ranged_offhand": ok = ok and m.type == WeaponData.Type.ONE_HANDED and o != null and o.id != "worn_shield"
			_: ok = false
	check(ok, "every rolled kit matches its slot rules")
	check(seen_kits.size() == 3, "all 3 kits roll over 60 runs %s" % [seen_kits.keys()])
	check(seen_main.size() >= 6 and seen_off.size() == 3, "random pick from each pool (%d mains, %d off-hands)" % [seen_main.size(), seen_off.size()])
	GameState.start_kits_enabled = false


func _check_held_sprites() -> void:
	var p: Player = load("res://scenes/player/player.tscn").instantiate()
	p.position = Vector2(9000, 9000)
	GameState.main_hand = ItemDB.weapon_by_id("worn_greatsword")
	GameState.off_hand = null
	add_child(p)
	var held := p.get_node_or_null("AttackPivot/HeldWeapons") as HeldWeapons
	check(held != null, "HeldWeapons hangs on AttackPivot")
	if held == null:
		p.queue_free()
		return
	for w in ItemDB.weapons:
		var path: String = held.held_dir + w.id + ".png"
		var ok := ResourceLoader.exists(path)
		check(ok, "held sprite exists for %s" % w.id)
		if ok:
			var tex: Texture2D = load(path)
			check(PlaceholderMaker.is_pow2(tex.get_width()) and PlaceholderMaker.is_pow2(tex.get_height()), "%s held sprite pow2" % w.id)
	await wait(0.1)
	check(held.main_sprite.visible and held.main_sprite.texture == load(held.held_dir + "worn_greatsword.png"), "main-hand sprite shows the equipped weapon")
	check(not held.off_sprite.visible, "no off-hand sprite when empty")
	var unknown := WeaponData.new()
	unknown.id = "s1_no_art"
	unknown.type = WeaponData.Type.TWO_HANDED
	check(held.texture_for(unknown) == held.fallback_two_handed, "missing art falls back to the type texture")
	# facing flip
	p.facing = -1
	await wait(0.05)
	check(held.main_sprite.get_global_transform().x.x < 0.0, "weapon flips with facing")
	p.facing = 1
	await wait(0.05)
	check(held.main_sprite.get_global_transform().x.x > 0.0, "weapon faces right again")
	# swing rotation
	var idle := held.main_sprite.rotation
	var lo := idle
	var hi := idle
	p._swing()
	for i in 40:
		await get_tree().process_frame
		lo = minf(lo, held.main_sprite.rotation)
		hi = maxf(hi, held.main_sprite.rotation)
	check(lo < idle - 0.8 and hi > idle + 0.8, "weapon swings during an attack (%.2f..%.2f, idle %.2f)" % [lo, hi, idle])
	await wait(0.5)
	check(absf(held.main_sprite.rotation - idle) < 0.1, "weapon returns to idle after the attack")
	# off-hands
	GameState.main_hand = ItemDB.weapon_by_id("worn_sword")
	GameState.off_hand = ItemDB.weapon_by_id("worn_shield")
	await wait(0.1)
	check(held.off_sprite.visible and held.off_sprite.texture == load(held.held_dir + "worn_shield.png"), "shield drawn in the off hand")
	GameState.off_hand = ItemDB.weapon_by_id("worn_throwing_knives")
	await wait(0.1)
	check(held.off_sprite.visible and held.off_sprite.texture == load(held.held_dir + "worn_throwing_knives.png"), "knives drawn in the off hand")
	GameState.off_hand = ItemDB.weapon_by_id("worn_hand_crossbow")
	await wait(0.1)
	check(not held.off_sprite.visible, "hand crossbow draws itself (no double sprite)")
	GameState.off_hand = null
	p.queue_free()
	await wait(0.05)


func _check_hud() -> void:
	var hud: Node = load("res://scenes/ui/hud.tscn").instantiate()
	add_child(hud)
	GameState.main_hand = ItemDB.weapon_by_id("worn_sword")
	GameState.off_hand = null
	await wait(0.1)
	var widget := hud.find_child("WeaponsWidget", true, false)
	check(widget != null, "weapons widget auto-loaded into the HUD")
	if widget:
		var main_l: Label = widget.get_node("Main")
		var off_l: Label = widget.get_node("Off")
		check(main_l.visible and main_l.text.contains("Worn Sword"), "HUD shows main-hand name (%s)" % main_l.text)
		check(not off_l.visible, "off-hand name hidden when empty")
		GameState.equip_weapon(ItemDB.weapon_by_id("wooden_shield"))
		await wait(0.1)
		check(off_l.visible and off_l.text.contains("Wooden Shield"), "HUD shows off-hand name (%s)" % off_l.text)
		var toast: Label = hud.get_node("%Toast")
		check(toast.text == tr("S1_PICKED_UP") % "Wooden Shield" and toast.text.contains("Wooden Shield"), "equip shows 'Picked up' toast (%s)" % toast.text)
	check(tr("S1_PICKED_UP") != "S1_PICKED_UP", "translation keys loaded")
	hud.queue_free()
	GameState.off_hand = null
	await wait(0.05)


func _check_real_run() -> void:
	GameState.start_kits_enabled = true
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	await wait(0.2)
	main.start_run()
	await wait(0.5)
	check(GameState.start_kit_id != "" and GameState.main_hand.id.begins_with("worn_"), "a real run starts with a kit (%s: %s)" % [GameState.start_kit_id, GameState.main_hand.id])
	var player: Player = main.current.player
	var held := player.get_node("AttackPivot/HeldWeapons") as HeldWeapons
	check(held.main_sprite.visible and held.main_sprite.texture != null, "player holds the kit weapon in the run")
	main.queue_free()
	GameState.start_kits_enabled = false
	await wait(0.2)
