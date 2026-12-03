extends TestCase
## M2: hub loads, player spawns, portals work.

func run() -> void:
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	runner.add_child(main)
	await wait(0.2)
	main.show_hub()
	await wait(0.4)
	var hub: Hub = main.current as Hub
	check(hub != null, "hub shown")
	if hub == null:
		main.queue_free()
		return
	check(hub.player.global_position.distance_to(hub.spawn.global_position) < 40, "player spawns at PlayerSpawn")
	check(hub.has_node("BlacksmithSpot") and hub.has_node("CollectorSpot") and hub.has_node("OldKeeper"), "npc + spots exist")
	var had: bool = MetaState.get_flag(&"hard_act1_unlocked")
	check(hub.hard_portal.locked == (not had), "hard portal locked state follows flag")
	MetaState.set_flag(&"hard_act1_unlocked", false)
	main.show_hub()
	await wait(0.3)
	hub = main.current as Hub
	check(hub.hard_portal.locked, "hard portal locked without flag")
	MetaState.set_flag(&"hard_act1_unlocked", true)
	main.show_hub()
	await wait(0.3)
	hub = main.current as Hub
	check(not hub.hard_portal.locked, "hard portal open with flag")
	MetaState.set_flag(&"hard_act1_unlocked", had)
	# portal -> run via E
	hub.run_portal.player_inside = true
	var ev := InputEventAction.new()
	ev.action = &"interact"
	ev.pressed = true
	Input.parse_input_event(ev)
	await wait(0.6)
	check(main.current != null and main.current.name == "Run" and GameState.run_active, "run portal starts a run")
	main.queue_free()
	await wait(0.1)
