extends TestCase
## W3: shield block / parry / reflect.


func _press(down: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = "offhand"
	ev.pressed = down
	Input.parse_input_event(ev)


func _hit(p: Player, amount: int, src: Node2D = null) -> DamageInfo:
	var info := DamageInfo.new()
	info.amount = amount
	info.origin = p.global_position + Vector2(50, 0)
	info.source = src
	return info


func run() -> void:
	var old_o: WeaponData = GameState.off_hand
	var wood: WeaponData = load("res://data/weapons/wooden_shield.tres")
	var iron: WeaponData = load("res://data/weapons/iron_shield.tres")
	check(wood != null and iron != null and wood.rarity == ItemData.Rarity.COMMON and iron.rarity == ItemData.Rarity.RARE, "shield data + rarity")
	var p: Player = load("res://scenes/player/player.tscn").instantiate()
	p.position = Vector2(7000, 7000)
	add_child(p)
	await wait(0.1)
	GameState.equip_weapon(wood)
	await wait(0.1)
	var u: OffHandUser = p.get_node("OffHandUser")
	var sh := u.current as Shield
	check(sh != null, "shield instantiated")
	check(u.speed_mult() == 1.0, "no slow when not held")
	var foe: Enemy = load("res://scenes/enemies/walker.tscn").instantiate()
	foe.position = Vector2(7050, 7000)
	add_child(foe)
	p.facing = 1
	_press(true)
	await wait(0.05)
	check(sh.is_parrying(), "parry window active")
	check(is_equal_approx(u.speed_mult(), 0.6), "speed x0.6 held")
	var info := u.modify_incoming_damage(_hit(p, 10, foe))
	check(info.amount == 0, "parry negates")
	check(foe.stun_time >= 1.4, "attacker stunned")
	check(p.next_hit_crit and p._roll_crit() and not p.next_hit_crit, "next hit crits once")
	# reflect
	var proj: Projectile = load("res://scenes/enemies/projectiles/arrow.tscn").instantiate() if ResourceLoader.exists("res://scenes/enemies/projectiles/arrow.tscn") else null
	if proj == null:
		proj = Projectile.new()
		var cs := CollisionShape2D.new()
		cs.shape = RectangleShape2D.new()
		proj.add_child(cs)
	proj.collision_layer = 16
	proj.position = p.global_position + Vector2(14, -10)
	proj.launch(Vector2.LEFT, 0.0, 10, foe)
	add_child(proj)
	await wait(0.15)
	if is_instance_valid(proj) and sh.is_parrying():
		check(proj.direction == Vector2.RIGHT and proj.get_collision_layer_value(4), "projectile reflected")
	await wait(0.2)
	check(not sh.is_parrying(), "window closed")
	info = u.modify_incoming_damage(_hit(p, 10, foe))
	check(info.amount == 3, "block x0.3 after window")
	info = DamageInfo.new()
	info.amount = 10
	info.origin = p.global_position + Vector2(-50, 0)
	check(u.modify_incoming_damage(info).amount == 10, "rear unchanged")
	_press(false)
	await wait(0.1)
	check(u.speed_mult() == 1.0, "speed restored")
	GameState.equip_weapon(iron)
	await wait(0.1)
	var sh2 := u.current as Shield
	_press(true)
	await wait(0.05)
	check(sh2.parry_left > 0.0 and is_equal_approx(u.speed_mult(), 0.75), "iron: better numbers")
	await wait(0.3)
	check(u.modify_incoming_damage(_hit(p, 10)).amount == 2, "iron block x0.2")
	_press(false)
	await wait(0.1)
	foe.queue_free()
	p.queue_free()
	GameState.off_hand = old_o
