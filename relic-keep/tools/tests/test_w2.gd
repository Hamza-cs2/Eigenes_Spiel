extends TestCase
## W2: off-hand framework.


func run() -> void:
	var old_m: WeaponData = GameState.main_hand
	var old_o: WeaponData = GameState.off_hand
	var buck: WeaponData = load("res://data/weapons/test_buckler.tres")
	var two := WeaponData.new()
	two.type = WeaponData.Type.TWO_HANDED
	GameState.main_hand = old_m
	GameState.off_hand = null
	check(InputMap.has_action("offhand"), "offhand action exists")
	var p: Player = load("res://scenes/player/player.tscn").instantiate()
	p.position = Vector2(7000, 7000)
	add_child(p)
	await wait(0.1)
	var u: OffHandUser = p.get_node("OffHandUser")
	check(u.current == null, "no off-hand scene initially")
	GameState.equip_weapon(buck)
	await wait(0.1)
	check(u.current != null, "scene instantiated on equip")
	var ev := InputEventAction.new()
	ev.action = "offhand"
	ev.pressed = true
	Input.parse_input_event(ev)
	await wait(0.1)
	check(u.current.held, "on_press forwarded")
	p.facing = 1
	var info := DamageInfo.new()
	info.amount = 10
	info.origin = p.global_position + Vector2(50, 0)
	check(u.modify_incoming_damage(info).amount == 5, "front damage halved")
	info = DamageInfo.new()
	info.amount = 10
	info.origin = p.global_position + Vector2(-50, 0)
	check(u.modify_incoming_damage(info).amount == 10, "rear damage unchanged")
	ev = InputEventAction.new()
	ev.action = "offhand"
	ev.pressed = false
	Input.parse_input_event(ev)
	await wait(0.1)
	check(not u.current.held, "on_release forwarded")
	GameState.equip_weapon(two)
	await wait(0.1)
	check(GameState.off_hand == null and u.current == null, "2H unequips off-hand")
	check(GameState.equip_weapon(buck) == buck and GameState.off_hand == null, "off-hand refused while 2H")
	p.queue_free()
	GameState.main_hand = old_m
	GameState.off_hand = old_o
