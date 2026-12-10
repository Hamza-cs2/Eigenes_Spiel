extends TestCase
## U6: main menu v2 (Credits button, version label, background), credits screen, pause abandon confirm.


func _key(k: Key, pressed: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = pressed
	Input.parse_input_event(e)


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
	InputDevice.gamepad = false
	_test_parse()
	await _test_main_menu_credits()
	await _test_pause_confirm()
	get_tree().paused = false


func _test_parse() -> void:
	var e := CreditsScreen.parse("## comment\n# Team\nAlice\n\nBob")
	check(e.size() == 4 and e[0].kind == "heading" and e[0].text == "Team" and e[1].text == "Alice"
			and e[2].kind == "space" and e[3].kind == "line", "credits parser: headings, lines, spacers, comments")
	check(FileAccess.file_exists("res://data/text/credits.txt"), "credits.txt exists")
	check(tr("MENU_CREDITS") != "MENU_CREDITS", "U6 translations loaded")


func _test_main_menu_credits() -> void:
	var m: Control = load("res://scenes/ui/main_menu.tscn").instantiate()
	add_child(m)
	await _frames(2)
	check(_focus() == m.start_button, "Start focused")
	check(m.version_label.text.begins_with("v") and m.version_label.text.length() > 1, "version label shown")
	check(m.get_node_or_null("Background/Embers/Particles") is CPUParticles2D, "menu background with embers")
	# Credits sits right of Quit: W (wrap) to Quit, D to Credits.
	await _tap(KEY_W)
	check(_focus() == m.quit_button, "W wraps to Quit")
	await _tap(KEY_D)
	check(_focus() == m.credits_button, "D moves to Credits")
	await _tap(KEY_S)
	check(_focus() == m.start_button, "S from Credits wraps to Start")
	m.credits_button.grab_focus()
	await _tap(KEY_E)
	var c: CreditsScreen = m.credits
	check(c.visible and _focus() == c.back_button, "E opens credits, Back focused")
	check(m.get_node("MenuPrompts").visible == false, "main menu prompts hidden under credits")
	var headings := c.lines_box.get_children().filter(func(n: Node) -> bool: return n.name.begins_with("Heading"))
	check(headings.size() >= 3, "credits built from file (%d headings)" % headings.size())
	await _frames(3)
	check(c.max_scroll() > 0.0, "credits are taller than the view (scrollable)")
	c.auto_scroll_speed = 0.0
	var before := c.scroll.scroll_vertical
	_key(KEY_S, true)
	await wait(0.3)
	_key(KEY_S, false)
	await _frames(2)
	check(c.scroll.scroll_vertical > before and _focus() == c.back_button, "S scrolls, focus stays on Back")
	var mid := c.scroll.scroll_vertical
	_key(KEY_W, true)
	await wait(0.15)
	_key(KEY_W, false)
	await _frames(2)
	check(c.scroll.scroll_vertical < mid, "W scrolls up")
	c.auto_scroll_speed = 200.0
	c.auto_resume_delay = 0.0
	c._idle = 0.0
	var a := c.scroll.scroll_vertical
	await wait(0.2)
	check(c.scroll.scroll_vertical > a, "auto-scroll runs")
	_key(KEY_Q, true)
	await _frames(2)
	check(c.visible, "Q closes on release")
	_key(KEY_Q, false)
	await _frames(2)
	check(not c.visible and m.visible and _focus() == m.credits_button, "Q closes credits, focus back on Credits")
	await _tap(KEY_E)
	check(c.visible, "credits open again")
	await _tap(KEY_E)
	check(not c.visible and _focus() == m.credits_button, "E on Back closes credits")
	m.queue_free()
	await _frames(1)


func _test_pause_confirm() -> void:
	var p: CanvasLayer = load("res://scenes/ui/pause_menu.tscn").instantiate()
	var abandoned := [0]
	p.abandon_requested.connect(func() -> void: abandoned[0] += 1)
	add_child(p)
	await _frames(2)
	await _tap(KEY_ESCAPE)
	check(p.visible and _focus() == p.resume_button, "pause open")
	await _tap(KEY_W)
	check(_focus() == p.abandon_button, "W wraps to Abandon")
	await _tap(KEY_E)
	var cb: ConfirmBox = p.confirm_abandon
	check(cb.visible and _focus() == cb.no_button and abandoned[0] == 0, "Abandon asks first, No focused")
	await _tap(KEY_Q)
	check(not cb.visible and p.visible and get_tree().paused and _focus() == p.abandon_button,
			"Q cancels the confirm only")
	await _tap(KEY_E)
	await _tap(KEY_ESCAPE)
	check(not cb.visible and p.visible and abandoned[0] == 0, "Esc cancels the confirm, pause stays open")
	await _tap(KEY_E)
	await _tap(KEY_E)
	check(abandoned[0] == 0 and not cb.visible and p.visible, "E on No keeps the run")
	await _tap(KEY_E)
	await _tap(KEY_D)
	check(_focus() == cb.yes_button, "D moves to Yes")
	await _tap(KEY_E)
	check(abandoned[0] == 1 and not p.visible and not get_tree().paused, "Yes abandons and unpauses")
	p.queue_free()
	get_tree().paused = false
	await _frames(1)
