extends TestCase
## M6: codex "seen" tracking, entries per tab, keyboard navigation, opened from main menu / pause / hub.


func _act(action: StringName, pressed := true) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = pressed
	Input.parse_input_event(ev)
	await get_tree().process_frame
	await get_tree().process_frame


func run() -> void:
	var saved_flags := MetaState.flags.duplicate(true)
	var saved_path := MetaState.save_path
	MetaState.save_path = "user://test_m6.json"
	MetaState.flags = {}

	# Seen tracking.
	check(not CodexBook.is_seen(&"rusty_sword"), "nothing seen on a fresh save")
	GameState.start_new_run()
	check(CodexBook.is_seen(ItemDB.item_id(GameState.main_hand)), "start weapon is seen")
	var spear := ItemDB.weapon_by_id("spear")
	GameState.equip_weapon(spear)
	check(CodexBook.is_seen(&"spear"), "equipped weapon is seen")
	var relic := ItemDB.relics[0]
	GameState.add_item(relic)
	check(CodexBook.is_seen(ItemDB.item_id(relic)), "picked up relic is seen")
	var skill := ItemDB.skill_by_id("fire_bomb")
	GameState.equip_skill(0, skill)
	check(CodexBook.is_seen(&"fire_bomb"), "equipped skill is seen")
	GameState.enter_region("ossuary")
	check(CodexBook.region_visited("ossuary"), "entered region is visited")
	MetaState.load_data()
	check(CodexBook.is_seen(&"spear") and CodexBook.region_visited("ossuary"), "seen/visited persist")

	# Entries.
	var weapons := CodexScreen.entries_for(CodexScreen.Tab.WEAPONS)
	var known := weapons.filter(func(e: Dictionary) -> bool: return e.known)
	check(weapons.size() >= 10 and known.size() >= 2 and known.size() < weapons.size(), "weapons tab: some seen, some silhouettes")
	check(known.any(func(e: Dictionary) -> bool: return e.title == "Spear"), "seen weapon shows its name")
	check(weapons.filter(func(e: Dictionary) -> bool: return not e.known).all(
			func(e: Dictionary) -> bool: return e.title == "" and e.desc == ""), "unseen entries reveal nothing")
	check(CodexScreen.entries_for(CodexScreen.Tab.LORE).size() == LoreNoteData.load_all().size(), "lore tab lists every note")
	CodexBook.collect_note(&"binding")
	check(CodexScreen.entries_for(CodexScreen.Tab.LORE).any(func(e: Dictionary) -> bool: return e.known and e.desc != ""), "collected note is readable")
	check(CodexScreen.entries_for(CodexScreen.Tab.STATS).size() >= 9, "stats tab rows")
	check(CodexScreen.entries_for(CodexScreen.Tab.REGIONS).size() == RegionData.load_all().size(), "regions tab lists every region")

	# Screen + keyboard navigation.
	get_tree().paused = false
	var cx := CodexScreen.open(self)
	await wait(0.05)
	check(get_tree().paused, "codex pauses")
	check(cx.rows.size() == weapons.size() and cx.rows[0].has_focus(), "weapon rows, first focused")
	await _act(&"ui_down")
	await _act(&"ui_down", false)
	check(cx.rows[1].has_focus(), "S moves down")
	await _act(&"ui_right")
	await _act(&"ui_right", false)
	check(cx.tab == CodexScreen.Tab.RELICS, "D switches to relics tab")
	await _act(&"ui_left")
	await _act(&"ui_left", false)
	await _act(&"ui_left")
	await _act(&"ui_left", false)
	check(cx.tab == CodexScreen.Tab.REGIONS, "A wraps to regions tab")
	var ossuary_row := -1
	for i in cx.rows.size():
		if cx.rows[i].text == tr(RegionData.by_id("ossuary").name_key):
			ossuary_row = i
	check(ossuary_row >= 0, "visited region named in list")
	cx.set_tab(CodexScreen.Tab.WEAPONS)
	check(cx.silhouette_color.v < 0.2, "unseen icon modulate is dark")
	await _act(&"ui_cancel")
	await _act(&"ui_cancel", false)
	check(not is_instance_valid(cx) or cx.is_queued_for_deletion(), "Q closes the codex")
	await wait(0.05)
	check(not get_tree().paused, "closing restores pause state")

	# Entry points.
	var menu: Control = (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate()
	runner.add_child(menu)
	await wait(0.05)
	var q: Button = menu.get_node("%QuitButton")
	var cb: Button = menu.get_node("%CodexButton")
	check(cb.get_parent() == q.get_parent() and cb.get_index() > q.get_index(), "main menu: codex appended after quit")
	var cr: Button = menu.get_node("%CreditsButton")
	check(q.focus_neighbor_right == q.get_path_to(cr) and cr.focus_neighbor_right == cr.get_path_to(cb), "Quit -> D -> Credits -> D -> Codex")
	(menu.get_node("%CodexButton") as Button).pressed.emit()
	await wait(0.05)
	var opened := _find_codex()
	check(opened != null, "main menu opens codex")
	if opened:
		opened.close()
	await wait(0.05)
	check((menu.get_node("%CodexButton") as Button).has_focus(), "focus returns to codex button")
	menu.queue_free()

	var pause: CanvasLayer = (load("res://scenes/ui/pause_menu.tscn") as PackedScene).instantiate()
	runner.add_child(pause)
	await wait(0.05)
	(pause.get_node("%CodexButton") as Button).pressed.emit()
	await wait(0.05)
	opened = _find_codex()
	check(opened != null, "pause menu opens codex")
	if opened:
		opened.close()
	pause.queue_free()
	get_tree().paused = false

	var hub: Node2D = (load("res://scenes/hub/hub.tscn") as PackedScene).instantiate()
	hub.position = Vector2(70000, 70000)
	runner.add_child(hub)
	await wait(0.05)
	var lectern := hub.get_node_or_null("CodexLectern") as CodexLectern
	check(lectern != null, "hub has codex lectern")
	if lectern:
		var talked := lectern.talk()
		await wait(0.05)
		check(talked and _find_codex() != null, "lectern opens codex")
		if _find_codex():
			_find_codex().close()
	hub.queue_free()
	get_tree().paused = false
	await wait(0.05)

	MetaState.flags = saved_flags
	MetaState.save_path = saved_path
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_m6.json"))
	GameState.start_new_run()


func _find_codex() -> CodexScreen:
	for c in get_tree().root.get_children():
		if c is CodexScreen and not c.is_queued_for_deletion():
			return c
	return null
