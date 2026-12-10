extends TestCase
## U9: keyboard-only menus. Simulates real key events (S/D/W/A move, E confirm, Q back, Esc).


func _key(k: Key, pressed: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = pressed
	Input.parse_input_event(e)


## Press + release one key, letting the GUI process both.
func _tap(k: Key) -> void:
	_key(k, true)
	await _frames(2)
	_key(k, false)
	await _frames(2)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _focus() -> Control:
	return get_viewport().gui_get_focus_owner()


func run() -> void:
	var old_path: String = MetaState.save_path
	var old_settings: Dictionary = MetaState.settings.duplicate(true)
	var old_shards: int = MetaState.shards
	var old_perms: Dictionary = MetaState.perm_upgrades.duplicate(true)
	var old_loc := TranslationServer.get_locale()
	MetaState.save_path = "user://test_u9_meta.json"
	InputDevice.gamepad = false

	await _test_actions()
	await _test_main_menu_and_settings()
	await _test_pause_menu()
	await _test_upgrade_choice()
	await _test_blacksmith()
	await _test_dialog()
	await _test_inventory_screen()
	_test_hud_not_focusable()

	get_tree().paused = false
	TranslationServer.set_locale(old_loc)
	MetaState.settings = old_settings
	MetaState.shards = old_shards
	MetaState.perm_upgrades = old_perms
	DirAccess.remove_absolute("user://test_u9_meta.json")
	MetaState.save_path = old_path


func _test_actions() -> void:
	var accept := InputEventKey.new()
	accept.physical_keycode = KEY_E
	var cancel := InputEventKey.new()
	cancel.physical_keycode = KEY_Q
	var down := InputEventKey.new()
	down.physical_keycode = KEY_S
	check(InputMap.event_is_action(accept, &"ui_accept") and InputMap.event_is_action(cancel, &"ui_cancel")
			and InputMap.event_is_action(down, &"ui_down"), "E/Q/S mapped to ui_accept/ui_cancel/ui_down")
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	check(InputMap.event_is_action(enter, &"ui_accept") and InputMap.event_is_action(esc, &"ui_cancel"),
			"Enter/Esc still work")
	var pad_a := InputEventJoypadButton.new()
	pad_a.button_index = JOY_BUTTON_A
	var pad_b := InputEventJoypadButton.new()
	pad_b.button_index = JOY_BUTTON_B
	var dpad := InputEventJoypadButton.new()
	dpad.button_index = JOY_BUTTON_DPAD_DOWN
	check(InputMap.event_is_action(pad_a, &"ui_accept") and InputMap.event_is_action(pad_b, &"ui_cancel")
			and InputMap.event_is_action(dpad, &"ui_down"), "gamepad A/B/D-pad mapped")
	check(InputPrompt.label_for(&"ui_accept", false) == "E" and InputPrompt.label_for(&"ui_cancel", false) == "Q",
			"prompts show [E] / [Q]")


func _test_main_menu_and_settings() -> void:
	var m: Control = load("res://scenes/ui/main_menu.tscn").instantiate()
	var started := [false]
	m.start_pressed.connect(func() -> void: started[0] = true)
	add_child(m)
	await _frames(2)
	check(_focus() == m.start_button, "main menu focuses Start")
	check(m.get_node_or_null("MenuPrompts") != null, "main menu has prompt bar")
	await _tap(KEY_S)
	check(_focus() == m.settings_button, "S moves to Settings")
	await _tap(KEY_S)
	await _tap(KEY_S)
	check(_focus() == m.start_button, "list wraps around")
	await _tap(KEY_W)
	check(_focus() == m.quit_button, "W wraps to Quit")
	await _tap(KEY_S)
	await _tap(KEY_S)
	await _tap(KEY_E)
	var s: SettingsMenu = m.settings
	check(s.visible and _focus() == s.sliders[&"Master"], "E opens settings, Master focused")
	var vol: float = s.sliders[&"Master"].value
	await _tap(KEY_A)
	check(s.sliders[&"Master"].value < vol, "A lowers the slider")
	await _tap(KEY_D)
	check(is_equal_approx(s.sliders[&"Master"].value, vol), "D raises the slider")
	s.dmg_check.grab_focus()
	var dmg := s.dmg_check.button_pressed
	await _tap(KEY_D)
	check(s.dmg_check.button_pressed != dmg and SettingsMenu.damage_numbers_enabled() != dmg, "D toggles a CheckButton")
	await _tap(KEY_A)
	check(s.dmg_check.button_pressed == dmg, "A toggles it back")
	await _tap(KEY_S)
	check(_focus() == s.language_option, "S reaches language")
	var lang := s.language_option.selected
	await _tap(KEY_D)
	check(s.language_option.selected != lang, "D cycles the language")
	await _tap(KEY_A)
	check(s.language_option.selected == lang, "A cycles back")
	_key(KEY_Q, true)
	await _frames(2)
	check(s.visible, "Q closes on release, not press")
	_key(KEY_Q, false)
	await _frames(2)
	check(not s.visible and _focus() == m.settings_button, "Q closes settings, focus back on Settings")
	check(m.visible, "Q does not leave the main menu")
	m.start_button.grab_focus()
	_key(KEY_E, true)
	await _frames(2)
	check(not started[0], "button fires on release (no gameplay leak)")
	_key(KEY_E, false)
	await _frames(2)
	check(started[0], "E presses Start")
	m.queue_free()
	await _frames(1)


func _test_pause_menu() -> void:
	var p: CanvasLayer = load("res://scenes/ui/pause_menu.tscn").instantiate()
	add_child(p)
	await _frames(2)
	await _tap(KEY_ESCAPE)
	check(p.visible and get_tree().paused and _focus() == p.resume_button, "Esc opens pause, Resume focused")
	await _tap(KEY_S)
	check(_focus() == p.settings_button, "S moves to Settings")
	await _tap(KEY_E)
	check(p.settings.visible, "E opens settings from pause")
	await _tap(KEY_Q)
	check(not p.settings.visible and p.visible and _focus() == p.settings_button, "Q backs out of settings only")
	await _tap(KEY_Q)
	check(not p.visible and not get_tree().paused, "Q closes pause and unpauses")
	check(_focus() == null, "no focus left during gameplay")
	await _tap(KEY_ESCAPE)
	await _tap(KEY_ESCAPE)
	check(not p.visible and not get_tree().paused, "Esc toggles pause closed")
	p.queue_free()
	await _frames(1)


func _test_upgrade_choice() -> void:
	var u: CanvasLayer = load("res://scenes/ui/upgrade_choice.tscn").instantiate()
	add_child(u)
	await _frames(1)
	var old_upgrades: Dictionary = GameState.upgrades.duplicate()
	var old_count: int = GameState.upgrade_count
	var picked: Array = []
	u.chosen.connect(func(up: UpgradeData) -> void: picked.append(up))
	u.open()
	await _frames(2)
	var cards: Array = u.options_box.get_children()
	check(cards.size() == 3 and _focus() == cards[0], "upgrade choice focuses first card")
	await _tap(KEY_D)
	check(_focus() == cards[1], "D moves to the next card")
	await _tap(KEY_A)
	await _tap(KEY_A)
	check(_focus() == cards[2], "A wraps to the last card")
	await _tap(KEY_Q)
	check(u.visible and picked.is_empty(), "Q can't skip the upgrade choice")
	await _tap(KEY_E)
	check(picked.size() == 1 and not u.visible and not get_tree().paused, "E picks the focused card")
	GameState.upgrades = old_upgrades
	GameState.upgrade_count = old_count
	u.queue_free()
	await _frames(1)


func _test_blacksmith() -> void:
	MetaState.shards = 0
	var menu: BlacksmithMenu = load("res://scenes/ui/blacksmith_menu.tscn").instantiate()
	add_child(menu)
	await _frames(2)
	check(_focus() == menu.close_button, "nothing affordable -> Close focused")
	await _tap(KEY_S)
	check(_focus() == menu.buttons.values()[0], "S wraps from Close to the first row")
	menu.queue_free()
	get_tree().paused = false
	await _frames(1)
	MetaState.shards = 50
	MetaState.perm_upgrades = {}
	menu = load("res://scenes/ui/blacksmith_menu.tscn").instantiate()
	add_child(menu)
	await _frames(2)
	var f := _focus()
	check(f is Button and not (f as Button).disabled and f != menu.close_button, "first affordable row focused")
	var shards := MetaState.shards
	await _tap(KEY_E)
	check(MetaState.shards < shards, "E buys the focused upgrade")
	check(_focus() is Button and menu.is_ancestor_of(_focus()), "focus kept after the list rebuild")
	var closed := [false]
	menu.closed.connect(func() -> void: closed[0] = true)
	await _tap(KEY_Q)
	check(closed[0] and not get_tree().paused, "Q closes the blacksmith")
	await _frames(1)


func _test_dialog() -> void:
	var d: DialogBox = load("res://scenes/ui/dialog_box.tscn").instantiate()
	add_child(d)
	await _frames(1)
	var result: Array = []
	d.finished.connect(func(id: String) -> void: result.append(id))
	d.open_data({"lines": [{"speaker": "A", "text": "Hi"}],
			"choices": [{"id": "a", "text": "One"}, {"id": "b", "text": "Two"}]})
	await _frames(2)
	await wait(0.3) # let the typewriter finish
	await _tap(KEY_E) # next -> choices
	check(d.choice_box.visible and _focus() == d.choice_box.get_child(0), "choices shown, first focused")
	await _tap(KEY_S)
	check(_focus() == d.choice_box.get_child(1), "S moves to second choice")
	await _tap(KEY_E)
	check(result == ["b"] and not d.is_open and not get_tree().paused, "E picks the focused choice")
	d.queue_free()
	await _frames(1)


func _test_inventory_screen() -> void:
	var inv: CanvasLayer = load("res://scenes/ui/inventory_screen.tscn").instantiate()
	add_child(inv)
	await _frames(1)
	inv.open()
	await _frames(2)
	check(inv.visible and get_tree().paused, "inventory opens")
	if inv.panel.first_button():
		check(_focus() == inv.panel.first_button(), "inventory focuses first button")
	await _tap(KEY_Q)
	check(not inv.visible and not get_tree().paused, "Q closes the inventory")
	inv.queue_free()
	await _frames(1)


func _test_hud_not_focusable() -> void:
	var scenes: Array[String] = ["res://scenes/ui/hud.tscn"]
	for f in DirAccess.get_files_at("res://scenes/ui/hud_widgets/"):
		if f.ends_with(".tscn"):
			scenes.append("res://scenes/ui/hud_widgets/" + f)
	var bad: Array[String] = []
	for path in scenes:
		var n: Node = load(path).instantiate()
		for c in n.find_children("*", "Control", true, false):
			if (c as Control).focus_mode != Control.FOCUS_NONE:
				bad.append("%s:%s" % [path.get_file(), c.name])
		n.free()
	check(bad.is_empty(), "HUD has no focusable controls %s" % [bad])
