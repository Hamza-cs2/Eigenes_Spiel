extends TestCase
## U7: first Play -> tutorial, sign prompts follow rebinds, main-menu Tutorial button, skip works, finishing sets the flag, next run starts clean.

const FLAG := &"tutorial_done"


func _press_interact(portal: Portal) -> void:
	portal.player_inside = true
	var ev := InputEventAction.new()
	ev.action = &"interact"
	ev.pressed = true
	Input.parse_input_event(ev)
	await wait(0.1)
	var up := InputEventAction.new()
	up.action = &"interact"
	up.pressed = false
	Input.parse_input_event(up)
	await wait(0.4)


func _tap(k: Key) -> void:
	for p in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = p
		Input.parse_input_event(e)
		for i in 2:
			await get_tree().process_frame


func run() -> void:
	var had: bool = MetaState.get_flag(FLAG)
	var had_perm: Dictionary = MetaState.perm_upgrades.duplicate()
	MetaState.perm_upgrades = {}
	MetaState.set_flag(FLAG, false)

	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	runner.add_child(main)
	await wait(0.2)
	# --- first Play (main menu signal) goes to the tutorial
	main.current.start_pressed.emit()
	await wait(0.4)
	var tut := main.current as Tutorial
	check(tut != null, "first Play opens the tutorial")
	if tut == null:
		_cleanup(main, had, had_perm)
		return
	check(tut.player.is_on_floor(), "player stands on the floor at the tutorial start")
	check(GameState.off_hand != null and GameState.off_hand.id == tut.offhand_id, "tutorial equips the wooden shield")
	check(GameState.skills[0] != null and GameState.skills[0].id == tut.skill_id, "tutorial equips the fire bomb")
	check(tut.get_node("Signs").get_child_count() >= 5, "tutorial has signs")
	var dummies := get_tree().get_nodes_in_group("training_dummies")
	check(dummies.size() >= 2, "training dummies exist")
	# sign shows text + prompts when the player is near
	var sign: TutorialSign = tut.get_node("Signs/SignAttack")
	check(not sign.panel.visible, "sign text hidden while the player is far")
	tut.player.teleport(sign.global_position + Vector2(0, -2), tut.bounds())
	await wait(0.3)
	check(sign.panel.visible and sign.prompts.get_child_count() == 1 and sign.text_label.text != "TUT_ATTACK",
			"sign shows translated text + InputPrompt near the player")
	# sign prompt follows a rebind (U2)
	var prompt := sign.prompts.get_child(0) as InputPrompt
	var orig: Array[InputEvent] = InputMap.action_get_events(&"attack").duplicate()
	var k := InputEventKey.new()
	k.physical_keycode = KEY_F12
	Keybinds.rebind(&"attack", k, false)
	await wait(0.05)
	var key_label := prompt.get_node("Key") as Label
	check(key_label.text == "[F12]", "sign prompt shows the rebound key (got %s)" % key_label.text)
	InputMap.action_erase_events(&"attack")
	for e in orig:
		InputMap.action_add_event(&"attack", e)
	Keybinds.refresh_prompts()
	check(key_label.text != "[F12]", "sign prompt follows the binding back")
	# dummy takes a hit and never dies
	var d: TrainingDummy = dummies[0]
	var hb: Hitbox = load("res://scenes/combat/hitbox.tscn").instantiate()
	tut.add_child(hb)
	hb.damage = 9999
	hb.heavy = true
	d._on_hurt(hb.make_info())
	hb.queue_free()
	check(d.hits == 1 and d.heavy_hits == 1 and is_instance_valid(d), "dummy counts hits and doesn't die")
	# refill zone (room 4): lowers HP, flask + MP full
	GameState.set_mp(0.0)
	tut.player.teleport(tut.refill_zone.global_position + Vector2(0, 90), tut.bounds())
	await wait(0.3)
	check(GameState.hp < GameState.get_max_hp() and GameState.mp >= GameState.get_max_mp() - 0.01
			and GameState.flask_charges == GameState.flask_charges_max(), "room 4 refills MP/flask and lowers HP")
	# coins in room 5 are collected
	var coin: Node2D = tut.get_node("Pickups/Coin1")
	tut.player.teleport(coin.global_position, tut.bounds())
	await wait(0.8)
	check(GameState.coins > 0, "tutorial coins can be picked up")
	GameState.add_item(ItemDB.relics[0])
	# --- exit portal finishes it: flag set, back to the hub
	await _press_interact(tut.exit_portal)
	check(MetaState.get_flag(FLAG) == true, "finishing the tutorial sets the flag")
	check(main.current is Hub, "tutorial exit goes back to the hub")
	check(GameState.items.is_empty() and GameState.off_hand == null and GameState.skills[0] == null and GameState.coins == 0,
			"tutorial loadout is cleared after the tutorial")
	# --- the real run starts clean
	main.start_run()
	await wait(0.4)
	check(GameState.items.is_empty() and GameState.off_hand == null and GameState.skills == [null, null]
			and GameState.coins == 0 and GameState.hp == GameState.get_max_hp()
			and GameState.flask_charges == GameState.flask_charges_max(), "run after the tutorial starts clean")
	# --- with the flag set, Play goes straight to the hub
	main.show_play()
	await wait(0.3)
	check(main.current is Hub, "Play goes to the hub once the tutorial is done")
	# hub portal -> tutorial
	var hub := main.current as Hub
	check(hub.has_node("TutorialPortal"), "hub has a Tutorial portal")
	await _press_interact(hub.tutorial_portal)
	check(main.current is Tutorial, "hub Tutorial portal opens the tutorial")
	# --- skip works (flag unset again -> skip still sets it)
	MetaState.set_flag(FLAG, false)
	main.show_play()
	await wait(0.4)
	tut = main.current as Tutorial
	check(tut != null, "Play opens the tutorial again while the flag is unset")
	if tut:
		await _press_interact(tut.skip_portal)
		check(main.current is Hub and MetaState.get_flag(FLAG) == true, "skip portal goes to the hub and sets the flag")
	# --- main menu: D moves Start -> Tutorial, E opens the tutorial (keyboard only)
	main.show_menu()
	await wait(0.3)
	var menu: Control = main.current
	check(menu.get_viewport().gui_get_focus_owner() == menu.start_button, "main menu focuses Start")
	await _tap(KEY_D)
	check(menu.get_viewport().gui_get_focus_owner() == menu.tutorial_button, "D moves to the Tutorial button")
	await _tap(KEY_S)
	check(menu.get_viewport().gui_get_focus_owner() == menu.settings_button, "S from Tutorial goes to Settings")
	await _tap(KEY_W)
	await _tap(KEY_D)
	await _tap(KEY_E)
	await wait(0.3)
	check(main.current is Tutorial, "main menu Tutorial button opens the tutorial (flag already set)")
	_cleanup(main, had, had_perm)
	await wait(0.1)


func _cleanup(main: Node, had: bool, had_perm: Dictionary) -> void:
	main.queue_free()
	MetaState.perm_upgrades = had_perm
	MetaState.set_flag(FLAG, had)
