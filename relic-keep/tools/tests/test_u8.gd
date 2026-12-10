extends TestCase
## U8: route log in GameState + map route tab (acts, visited regions, chosen doors, hard marked).

const MAP := preload("res://scenes/ui/map_screen.tscn")


func _step(id: String) -> void:
	GameState.advance_level()
	GameState.enter_region(id)
	var opts := RouteData.get_default().exit_options(GameState.act, GameState.act_level, GameState.visited_regions, GameState.rng)
	GameState.set_route_doors(opts)


func _find(root: Node, node_name: String) -> Node:
	return root.find_child(node_name, true, false)


func run() -> void:
	GameState.start_new_run()
	check(GameState.route_log.is_empty(), "new run: empty route log")
	_step("prison_depths")
	var first_doors: Array[String] = GameState.route_log[0]["doors"]
	check(GameState.route_log.size() == 1 and first_doors.size() == 2, "entry + 2 doors logged")
	_step(first_doors[0])
	_step(GameState.route_log[1]["doors"][0]) # act 1 boss
	var boss_doors: Array[String] = GameState.route_log[2]["doors"]
	check(boss_doors.has("collapsing_mine"), "boss doors include hard region")
	_step("collapsing_mine")
	var last: Dictionary = GameState.route_log[-1]
	check(last["act"] == 2 and last["hard"] == true and last["region"] == "collapsing_mine", "hard entry logged in act 2")

	var map: CanvasLayer = MAP.instantiate()
	runner.add_child(map)
	await get_tree().process_frame
	check(map.tab == 0 and map.view.visible and not map.route.visible, "map opens on rooms tab")
	map.visible = true
	var ev := InputEventAction.new()
	ev.action = "ui_right"
	ev.pressed = true
	Input.parse_input_event(ev)
	await get_tree().process_frame
	await get_tree().process_frame
	ev = ev.duplicate()
	ev.pressed = false
	Input.parse_input_event(ev)
	await get_tree().process_frame
	check(map.tab == 1 and map.route.visible and not map.view.visible, "right switches to route tab")
	check(map.hint.text == "MAP_ROUTE_HINT", "route hint shown")
	await get_tree().process_frame
	var cols: Node = map.route.columns
	check(cols.get_child_count() == 3, "3 act columns")
	var act1: Node = cols.get_child(0)
	check(_find(act1, "Entry_prison_depths") != null and _find(act1, "Entry_" + first_doors[0]) != null, "act 1 lists visited regions")
	var chosen: Node = _find(act1, "Door_" + first_doors[0])
	var other: Node = _find(act1, "Door_" + first_doors[1])
	check(chosen != null and chosen.get_meta("chosen") and other != null and not other.get_meta("chosen"), "chosen door highlighted")
	var hard_door: Node = _find(act1, "Door_collapsing_mine")
	check(hard_door != null and hard_door.get_meta("hard") and hard_door.get_meta("chosen"), "hard door marked + chosen")
	var act2: Node = cols.get_child(1)
	var hard_entry: Node = _find(act2, "Entry_collapsing_mine")
	check(hard_entry != null and (hard_entry.get_node("Name") as Label).text.contains("☠"), "hard region marked with skull")
	check(hard_entry != null and (hard_entry.get_node("Icon") as ColorRect).color == RouteMap.COLOR_HARD, "hard icon red frame")
	check(_find(cols.get_child(2), "Unknown") != null, "unreached act 3 shows ???")
	var icon: Control = map.route.region_icon("ossuary", false)
	check(icon.custom_minimum_size == RouteMap.ICON_SIZE, "region_icon placeholder")
	icon.free()
	map.show_tab(0)
	check(map.view.visible and not map.route.visible, "back to rooms tab")
	map.queue_free()
	GameState.run_active = false
