extends TestCase
## W8-W10: 1H / 2H / status weapon packs (data, equip rules, damage on a dummy, statuses).

const MELEE := ["broadsword", "hand_axe", "rapier", "mace", "greatsword", "war_hammer", "spear", "ember_blade", "frost_spear"]
const ALL := MELEE + ["venom_dagger", "serrated_bow"]

var room: Node2D
var player: Player


func _spawn(off: Vector2) -> Enemy:
	var e: Enemy = load("res://scenes/enemies/walker.tscn").instantiate()
	room.add_child(e)
	e.global_position = room.global_position + off
	e.hp = 5000
	return e


func _setup_room() -> void:
	room = Node2D.new()
	room.position = Vector2(5000, 5000)
	add_child(room)
	var floor_body := StaticBody2D.new()
	var fs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(800, 16)
	fs.shape = rect
	floor_body.add_child(fs)
	floor_body.position = Vector2(0, 8)
	room.add_child(floor_body)
	player = load("res://scenes/player/player.tscn").instantiate()
	room.add_child(player)
	player.global_position = room.global_position + Vector2(0, -1)


func _place_player() -> void:
	player.global_position = room.global_position + Vector2(0, -1)
	player.velocity = Vector2.ZERO
	player.facing = 1


func run() -> void:
	var old_m: WeaponData = GameState.main_hand
	var old_o: WeaponData = GameState.off_hand
	var dagger: WeaponData = ItemDB.weapon_by_id("parry_dagger")
	# --- data
	var locked := 0
	var rarities := {}
	for id in ALL:
		var w := ItemDB.weapon_by_id(id)
		check(w != null, "%s loads" % id)
		if w == null:
			continue
		check(w.lootable and w.price > 0 and w.icon != null and w.sprite != null, "%s lootable, price, art" % id)
		var sz := w.icon.get_size()
		check(int(sz.x) == 16 and int(sz.y) == 16, "%s icon 16x16" % id)
		if not w.unlocked_by_default:
			locked += 1
			check(w.unlock_cost > 0, "%s unlock_cost" % id)
		rarities[w.rarity] = true
		if id in MELEE:
			check(w.light_combo.size() >= 3 and w.heavy != null, "%s has combo + heavy" % id)
	check(locked >= 4, "at least 4 locked (%d)" % locked)
	check(rarities.size() == 3, "all rarities used")
	check(ItemDB.weapon_by_id("rapier").light_combo.size() == 4, "rapier 4-hit combo")
	check(ItemDB.weapon_by_id("rapier").light_combo[0].crit_bonus > 0.0, "rapier crit bonus")
	check(ItemDB.weapon_by_id("venom_dagger").type == WeaponData.Type.OFF_HAND, "venom dagger off-hand")
	check(ItemDB.weapon_by_id("serrated_bow").type == WeaponData.Type.RANGED, "serrated bow ranged")
	for id in ["greatsword", "war_hammer", "spear", "frost_spear"]:
		var w := ItemDB.weapon_by_id(id)
		check(w.type == WeaponData.Type.TWO_HANDED and w.light_combo[0].hitbox_size.x >= 34.0, "%s 2H with long/wide hitbox" % id)

	# --- equip rules
	for id in ALL:
		var w := ItemDB.weapon_by_id(id)
		GameState.main_hand = ItemDB.weapon_by_id("rusty_sword")
		GameState.off_hand = dagger
		GameState.equip_weapon(w)
		if w.type == WeaponData.Type.OFF_HAND:
			check(GameState.off_hand == w, "%s equips off-hand" % id)
		else:
			check(GameState.main_hand == w, "%s equips main hand" % id)
			if w.is_two_handed():
				check(GameState.off_hand == null, "%s clears off-hand" % id)
				check(GameState.equip_weapon(ItemDB.weapon_by_id("venom_dagger")) != null and GameState.off_hand == null, "%s refuses venom dagger" % id)
	GameState.off_hand = null

	# --- dummy hits
	GameState.main_hand = ItemDB.weapon_by_id("rusty_sword")
	_setup_room()
	await wait(0.2)
	for id in MELEE:
		GameState.main_hand = ItemDB.weapon_by_id(id)
		_place_player()
		var e := _spawn(Vector2(20, -1))
		await wait(0.05)
		var hp0 := e.hp
		player.combo_index = 0
		player._swing()
		await wait(0.3)
		check(e.hp < hp0, "%s light hit damages dummy (%d->%d)" % [id, hp0, e.hp])
		if id == "ember_blade":
			check(e.status.has_status(&"burn"), "ember blade burns")
		if id == "frost_spear":
			check(e.status.has_status(&"freeze"), "frost spear freezes")
		e.queue_free()
		await wait(0.5)

	# hand axe: only 3rd hit bleeds; mace heavy stun is a chance
	var axe := ItemDB.weapon_by_id("hand_axe")
	player._apply_attack_data(player.hitbox, axe.light_combo[0], axe)
	check(player.hitbox.statuses.is_empty(), "axe hit 1 no bleed")
	player._apply_attack_data(player.hitbox, axe.light_combo[2], axe)
	check(player.hitbox.statuses.size() == 1 and player.hitbox.statuses[0].id == &"bleed", "axe hit 3 bleeds")
	var mace := ItemDB.weapon_by_id("mace")
	var stuns := 0
	seed(8)
	for i in 400:
		player._apply_attack_data(player.heavy_hitbox, mace.heavy, mace)
		stuns += player.heavy_hitbox.statuses.size()
	check(stuns > 80 and stuns < 200, "mace heavy stun chance ~35%% (%d/400)" % stuns)
	check(player._roll_crit(1.0), "crit bonus raises crit chance")

	# war hammer heavy: stun + shockwave hits an enemy behind the swing
	GameState.main_hand = ItemDB.weapon_by_id("war_hammer")
	_place_player()
	var front := _spawn(Vector2(20, -1))
	var back := _spawn(Vector2(-10, -1))
	var spawned: Array = []
	var rec := func(n: Node) -> void:
		if n is AttackShockwave:
			spawned.append(n)
	room.child_entered_tree.connect(rec)
	await wait(0.05)
	var back_hp := back.hp
	player._heavy_swing()
	await wait(0.75)
	room.child_entered_tree.disconnect(rec)
	check(spawned.size() == 1, "hammer heavy spawns shockwave")
	check(front.status.is_stunned(), "hammer heavy stuns")
	check(back.hp < back_hp and back.status.is_stunned(), "shockwave hits + stuns behind (%d->%d)" % [back_hp, back.hp])
	front.queue_free()
	back.queue_free()
	await wait(0.6)

	# serrated bow: bleed arrows
	GameState.main_hand = ItemDB.weapon_by_id("serrated_bow")
	_place_player()
	var target := _spawn(Vector2(50, -1))
	await wait(0.05)
	var arrow := player.bow.fire(3, Vector2.RIGHT)
	check(arrow.statuses.size() == 1 and arrow.statuses[0].id == &"bleed", "serrated arrow carries bleed")
	await wait(0.4)
	check(target.status.has_status(&"bleed"), "serrated arrow bleeds target")
	target.queue_free()

	# venom dagger: quick poisoned stab
	GameState.main_hand = ItemDB.weapon_by_id("rusty_sword")
	GameState.equip_weapon(ItemDB.weapon_by_id("venom_dagger"))
	_place_player()
	await wait(0.1)
	var vd := player.get_node("OffHandUser").current as VenomDagger
	check(vd != null, "venom dagger instantiated")
	var victim := _spawn(Vector2(14, -1))
	await wait(0.05)
	if vd != null:
		var vhp := victim.hp
		vd.on_press(player)
		await wait(0.15)
		check(victim.hp < vhp, "venom stab damages (%d->%d)" % [vhp, victim.hp])
		check(victim.status.has_status(&"poison"), "venom stab poisons")
	victim.queue_free()

	room.queue_free()
	GameState.main_hand = old_m
	GameState.off_hand = old_o
	await wait(0.1)
