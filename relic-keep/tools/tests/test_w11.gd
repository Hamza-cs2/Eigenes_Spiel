extends TestCase
## W11: guaranteed shop weapons, power-based weapon prices, enemy weapon drops, falling drops.

const SHOP := "res://scenes/rooms/templates/shop.tscn"
const ORB := "res://scenes/items/health_orb.tscn"

var room: Node2D


func run() -> void:
	GameState.start_new_run()
	room = Node2D.new()
	room.position = Vector2(7000, 7000)
	add_child(room)
	_test_prices()
	await _test_shops()
	await _test_enemy_drop()
	await _test_falling()
	room.queue_free()
	await wait(0.05)


func _test_prices() -> void:
	var rusty := ItemDB.weapon_by_id("rusty_sword")
	check(absf(rusty.power_score() - 1.0) < 0.15, "rusty sword power ~1 (%.2f)" % rusty.power_score())
	var strong: WeaponData = rusty.duplicate(true)
	for a in strong.light_combo:
		a.damage_mult *= 2.0
	strong.heavy.damage_mult *= 2.0
	check(GameState.weapon_price(strong) > GameState.weapon_price(rusty), "better weapon costs more")
	var burning: WeaponData = rusty.duplicate(true)
	burning.statuses = ["burn"]
	check(GameState.weapon_price(burning) > GameState.weapon_price(rusty), "status effect raises price")
	var rare: WeaponData = rusty.duplicate(true)
	rare.rarity = ItemData.Rarity.RARE
	check(GameState.weapon_price(rare) > GameState.weapon_price(rusty), "rarity raises price")
	var d := GameState.depth
	GameState.depth = 1
	var p1 := GameState.weapon_price(rusty)
	GameState.depth = 5
	check(GameState.weapon_price(rusty) > p1, "depth raises price")
	GameState.depth = d
	for w in ItemDB.weapons:
		if w.lootable:
			check(GameState.weapon_price(w) >= 5, "%s has a price" % w.id)


func _test_shops() -> void:
	var all_ok := true
	var price_ok := true
	for s in 12:
		var shop: RoomTemplate = load(SHOP).instantiate()
		shop.position = Vector2(0, -600)
		room.add_child(shop)
		var rng := RandomNumberGenerator.new()
		rng.seed = 100 + s
		shop.populate(1, rng)
		var weapons := 0
		for c in shop.get_children():
			if c is ShopPedestal and c.offer is WeaponData:
				weapons += 1
				if c.price != GameState.weapon_price(c.offer):
					price_ok = false
		if weapons < 1:
			all_ok = false
		shop.queue_free()
	await wait(0.05)
	check(all_ok, "every shop has a guaranteed weapon pedestal")
	check(price_ok, "shop weapons use the power-based price")


func _test_enemy_drop() -> void:
	var bal := Balance.get_default()
	var old := bal.elite_weapon_drop_chance
	bal.elite_weapon_drop_chance = 1.0
	var p := EquipmentPickup.maybe_drop_weapon(room, Vector2(300, 0), true)
	bal.elite_weapon_drop_chance = old
	check(p != null and p.equipment is WeaponData and p.equipment.lootable, "elite drops a lootable weapon")
	var none := 0
	var old_n := bal.enemy_weapon_drop_chance
	bal.enemy_weapon_drop_chance = 0.0
	for i in 20:
		if EquipmentPickup.maybe_drop_weapon(room, Vector2.ZERO, false) != null:
			none += 1
	bal.enemy_weapon_drop_chance = old_n
	check(none == 0, "zero chance -> no weapon drop")
	await wait(0.05)
	if p:
		p.queue_free()


func _body(pos: Vector2, size: Vector2, layer: int, one_way := false) -> StaticBody2D:
	var b := StaticBody2D.new()
	b.collision_layer = layer
	b.collision_mask = 0
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = size
	cs.shape = r
	cs.one_way_collision = one_way
	b.add_child(cs)
	b.position = pos
	room.add_child(b)
	return b


func _orb(pos: Vector2) -> Node2D:
	var o: Node2D = load(ORB).instantiate()
	o.position = pos
	room.add_child(o)
	return o


func _test_falling() -> void:
	# Floor top at y = 0 (local), a one-way platform top at y = -60 further right, a solid block.
	_body(Vector2(0, 8), Vector2(800, 16), 1)
	_body(Vector2(200, -56), Vector2(48, 8), 64, true)
	_body(Vector2(-200, -16), Vector2(32, 32), 1)
	var orb := _orb(Vector2(0, -120))
	var plat_orb := _orb(Vector2(200, -150))
	var wall_orb := _orb(Vector2(-200, -10)) # spawned inside the block
	var below_orb := _orb(Vector2(200, -40)) # under the one-way platform: must fall through to the floor
	var eq := EquipmentPickup.spawn(room, ItemDB.weapon_by_id("rusty_sword"), Vector2(100, -90))
	await wait(0.2)
	check(orb.position.y > -110, "orb falls")
	await wait(1.6)
	check(absf(orb.position.y - (-4.0)) < 1.0, "orb lands on the floor (y=%.1f)" % orb.position.y)
	check(absf(plat_orb.position.y - (-64.0)) < 1.0, "orb lands on a one-way platform (y=%.1f)" % plat_orb.position.y)
	check(absf(wall_orb.position.y - (-36.0)) < 1.0, "orb inside a wall pops out on top (y=%.1f)" % wall_orb.position.y)
	check(absf(below_orb.position.y - (-4.0)) < 1.0, "orb under a platform falls to the floor (y=%.1f)" % below_orb.position.y)
	check(is_instance_valid(eq) and absf(eq.position.y) < 1.0, "weapon pickup lands on the floor")
	var spr: Sprite2D = orb.get_node("Sprite")
	var y0 := spr.position.y
	await wait(0.4)
	check(not is_equal_approx(spr.position.y, y0) and spr.position.y <= 0.0, "landed orb bobs above the floor")
	for n in [orb, plat_orb, wall_orb, below_orb, eq]:
		if is_instance_valid(n):
			n.queue_free()
