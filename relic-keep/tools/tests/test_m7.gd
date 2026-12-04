extends TestCase
## M7: healing flask.

func _press(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	Input.parse_input_event(e)
	await wait(0.05)
	e.pressed = false
	Input.parse_input_event(e)


func run() -> void:
	MetaState.set_perm_level("flask_charges", 0)
	MetaState.set_perm_level("flask_heal", 0)
	for o in get_tree().get_nodes_in_group("player"):
		o.queue_free()
	await wait(0.1)
	GameState.start_new_run()
	check(GameState.flask_charges == 2 and GameState.flask_charges_max() == 2, "run starts with 2 charges")
	var p: Player = load("res://scenes/player/player.tscn").instantiate()
	p.position = Vector2(5000, 5000)
	add_child(p)
	await wait(0.2)
	var f: Flask = p.get_node("Flask")
	GameState.hp = 20
	var max_hp := GameState.get_max_hp()
	await _press("flask")
	check(f.drinking and GameState.flask_charges == 1, "drinking starts, charge used")
	await wait(0.4)
	check(GameState.hp == 20, "no heal before end")
	await wait(0.6)
	check(GameState.hp == 20 + roundi(max_hp * 0.4), "heals 40%% after 0.8s (hp %d)" % GameState.hp)
	# cancel by hit
	GameState.hp = 20
	await _press("flask")
	await wait(0.2)
	p.hurtbox.hurt.emit(DamageInfo.new())
	await wait(0.8)
	check(not f.drinking and GameState.hp < 21 and GameState.flask_charges == 0, "hit cancels, charge lost")
	check(not f.start_drink(), "no charges left")
	GameState.advance_level()
	check(GameState.flask_charges == 2, "refilled on next level")
	# perm levels
	MetaState.set_perm_level("flask_charges", 1)
	MetaState.set_perm_level("flask_heal", 2)
	check(GameState.flask_charges_max() == 3, "perm raises max")
	check(is_equal_approx(GameState.flask_heal_pct(), 0.6), "perm raises heal")
	# disabled
	GameState.flask_disabled = true
	GameState.hp = 20
	check(not f.start_drink(), "disabled blocks")
	GameState.flask_disabled = false
	MetaState.set_perm_level("flask_charges", 0)
	MetaState.set_perm_level("flask_heal", 0)
	p.queue_free()
