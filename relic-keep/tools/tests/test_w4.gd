extends TestCase
## W4: parry dagger.


func _press(down: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = "offhand"
	ev.pressed = down
	Input.parse_input_event(ev)


func run() -> void:
	var old_o: WeaponData = GameState.off_hand
	var pd: WeaponData = load("res://data/weapons/parry_dagger.tres")
	check(pd != null and pd.rarity == ItemData.Rarity.RARE and pd.offhand_scene != null, "parry_dagger data")
	GameState.off_hand = null
	var p: Player = load("res://scenes/player/player.tscn").instantiate()
	p.position = Vector2(7000, 7000)
	add_child(p)
	await wait(0.1)
	GameState.equip_weapon(pd)
	await wait(0.1)
	var u: OffHandUser = p.get_node("OffHandUser")
	var d := u.current as ParryDagger
	check(d != null, "dagger instantiated")
	p.facing = 1
	var src := Node2D.new()
	src.position = p.position + Vector2(40, 0)
	add_child(src)
	# no tap: damage unchanged
	var info := DamageInfo.new()
	info.amount = 10
	info.source = src
	info.origin = src.global_position
	check(u.modify_incoming_damage(info).amount == 10, "no parry outside window")
	# tap + parry
	_press(true)
	await wait(0.05)
	_press(false)
	check(d.state == ParryDagger.State.PARRY, "parry window open")
	info = DamageInfo.new()
	info.amount = 10
	info.source = src
	info.origin = src.global_position
	check(u.modify_incoming_damage(info).amount == 0, "parried hit negated")
	check(d.state == ParryDagger.State.RIPOSTE and d.riposte_hitbox.active, "riposte active")
	check(d.riposte_hitbox.damage == roundi(GameState.get_stat("damage") * 3.0) and d.riposte_hitbox.is_crit, "riposte x3 crit")
	check(not p.invincible_timer.is_stopped(), "i-frames started")
	await wait(0.3)
	check(d.state == ParryDagger.State.IDLE and not d.riposte_hitbox.active, "riposte ends")
	# cooldown, then miss -> stab
	_press(true)
	await wait(0.05)
	_press(false)
	check(d.state == ParryDagger.State.IDLE, "cooldown blocks tap")
	await wait(0.6)
	_press(true)
	await wait(0.05)
	_press(false)
	check(d.state == ParryDagger.State.PARRY, "second parry after cooldown")
	await wait(0.27)
	check(d.state == ParryDagger.State.STAB and d.stab_hitbox.active, "whiff -> stab")
	check(d.stab_hitbox.damage == roundi(GameState.get_stat("damage") * 0.6), "stab 0.6x")
	await wait(0.2)
	check(d.state == ParryDagger.State.IDLE, "stab ends")
	src.queue_free()
	p.queue_free()
	GameState.off_hand = old_o
