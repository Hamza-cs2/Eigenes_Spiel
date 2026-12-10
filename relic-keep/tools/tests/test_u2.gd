extends TestCase
## U2: keybind menu – rebind jump to K via real key events (conflict swap with heavy_attack), Esc/Q cancel,
## gamepad rebind, saved + re-applied, InputPrompt refresh, ui_accept/ui_cancel untouched, reset.

const SAVE := "user://test_u2_meta.json"


func _key(k: Key, pressed: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = pressed
	Input.parse_input_event(e)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _tap(k: Key) -> void:
	_key(k, true)
	await _frames(2)
	_key(k, false)
	await _frames(2)


func _pad(b: JoyButton) -> void:
	for p in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = p
		Input.parse_input_event(e)
		await _frames(2)


func _has_key(action: StringName, k: Key) -> bool:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey and Keybinds.key_code(ev) == k:
			return true
	return false


func _row(m: KeybindMenu, a: StringName) -> KeybindRow:
	for r in m.rows:
		if r.action == a:
			return r
	return null


func run() -> void:
	var old_path: String = MetaState.save_path
	var old_settings: Dictionary = MetaState.settings.duplicate(true)
	MetaState.save_path = SAVE
	MetaState.reset_defaults()
	Keybinds.apply_saved()
	var s: SettingsMenu = load("res://scenes/ui/settings_menu.tscn").instantiate()
	add_child(s)
	var prompt: InputPrompt = load("res://scenes/ui/input_prompt.tscn").instantiate()
	prompt.action = &"jump"
	add_child(prompt)
	await wait(0.1)
	check(prompt.get_node("Key").text == "[Space]", "prompt shows default jump key")
	# Settings → Controls via keyboard only (focus Controls, E).
	s.controls_button.grab_focus()
	await _tap(KEY_E)
	var m := s.keybinds
	check(m.visible, "Controls opens keybind menu")
	check(m.rows.size() == Keybinds.ACTIONS.size(), "one row per gameplay action")
	var jump := _row(m, &"jump")
	check(jump.key_button.text == "Space" and jump.pad_button.text == "A", "jump row shows Space / A")
	# Rebind jump to K (K = heavy attack → swap).
	jump.key_button.grab_focus()
	await _tap(KEY_E)
	check(m.capture_action == &"jump" and not m.capture_pad, "E starts keyboard capture")
	await _tap(KEY_K)
	check(m.capture_action == &"", "capture ends after key")
	check(Keybinds.primary_event(&"jump", false) is InputEventKey and _has_key(&"jump", KEY_K), "jump bound to K")
	check(not _has_key(&"jump", KEY_SPACE), "Space removed from jump")
	check(_has_key(&"heavy_attack", KEY_SPACE) and not _has_key(&"heavy_attack", KEY_K), "conflict swapped: heavy attack = Space")
	check(m.status_label.text != "", "swap warning shown")
	check(jump.key_button.text == "K" and _row(m, &"heavy_attack").key_button.text == "Space", "rows updated")
	check(prompt.get_node("Key").text == "[K]", "InputPrompt updated after rebind")
	check(m.visible, "menu still open after capture")
	# Real K press now triggers jump.
	_key(KEY_K, true)
	await _frames(1)
	check(Input.is_action_pressed(&"jump"), "K presses jump")
	_key(KEY_K, false)
	await _frames(1)
	# Esc / Q cancel the capture without rebinding or closing.
	var dash := _row(m, &"dash")
	dash.key_button.grab_focus()
	await _tap(KEY_E)
	await _tap(KEY_ESCAPE)
	check(m.capture_action == &"" and m.visible and _has_key(&"dash", KEY_SHIFT), "Esc cancels capture")
	dash.key_button.grab_focus()
	await _tap(KEY_E)
	await _tap(KEY_Q)
	check(m.capture_action == &"" and m.visible and _has_key(&"dash", KEY_SHIFT), "Q cancels capture")
	# Rebinding E (interact) keeps menus usable.
	var sk := _row(m, &"skill_2")
	sk.key_button.grab_focus()
	await _tap(KEY_E)
	await _tap(KEY_E)
	check(_has_key(&"skill_2", KEY_E) and _has_key(&"interact", KEY_R), "skill 2 = E, interact swapped to R")
	check(_has_key(&"ui_accept", KEY_E) and _has_key(&"ui_cancel", KEY_Q), "ui_accept / ui_cancel untouched")
	# Gamepad row: flask → X (attack's button) swaps.
	var fl := _row(m, &"flask")
	var flask_old := InputPrompt.label_for(&"flask", true)
	fl.pad_button.grab_focus()
	await _tap(KEY_E)
	check(m.capture_action == &"flask" and m.capture_pad, "pad capture started")
	await _pad(JOY_BUTTON_X)
	check(fl.pad_button.text == "X", "flask pad = X")
	check(InputPrompt.label_for(&"attack", true) == flask_old, "attack got flask's old pad button")
	# Saved + re-applied.
	var kb: Dictionary = MetaState.settings.get("keybinds", {})
	check(kb.has("jump") and kb.has("heavy_attack") and kb.has("flask"), "keybinds saved in MetaState")
	for a in Keybinds.ACTIONS: # fresh start: InputMap at defaults, settings from the save file
		Keybinds._set_events(a, Keybinds.default_events(a))
	MetaState.load_data()
	InputDevice.gamepad = false # last pad press switched prompts to gamepad labels
	check(_has_key(&"jump", KEY_SPACE), "InputMap back to defaults")
	SettingsMenu.apply_saved()
	check(_has_key(&"jump", KEY_K) and not _has_key(&"jump", KEY_SPACE), "apply_saved re-applies jump = K")
	check(InputPrompt.label_for(&"flask", true) == "X", "apply_saved re-applies pad bind")
	check(prompt.get_node("Key").text == "[K]", "prompt follows apply_saved")
	# Reset to defaults (keyboard: focus Reset, E).
	m.refresh()
	m.reset_button.grab_focus()
	await _tap(KEY_E)
	check(_has_key(&"jump", KEY_SPACE) and not _has_key(&"jump", KEY_K), "reset restores jump = Space")
	check(_has_key(&"heavy_attack", KEY_K) and _has_key(&"interact", KEY_E), "reset restores swapped actions")
	check((MetaState.settings.get("keybinds", {}) as Dictionary).is_empty(), "reset clears saved keybinds")
	check(jump.key_button.text == "Space", "rows show defaults after reset")
	# Q backs out of the keybind menu to the settings menu.
	m.back_button.grab_focus()
	await _tap(KEY_Q)
	check(not m.visible and s.visible, "Q closes keybind menu only")
	s.queue_free()
	prompt.queue_free()
	DirAccess.remove_absolute(SAVE)
	MetaState.save_path = old_path
	MetaState.settings = old_settings
	Keybinds.apply_saved()
