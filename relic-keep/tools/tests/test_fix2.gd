extends TestCase
## FIX2: closing an NPC dialog / NPC menu with E must not re-trigger interact with the same press
## (no re-open, no poller like a shop pedestal / exit door seeing a fresh "interact" press).

var _poll_hits := 0


func _key(pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_E
	ev.keycode = KEY_E
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _tap_e(hold_frames := 4) -> void:
	_key(true)
	for i in hold_frames:
		await get_tree().process_frame
	_key(false)
	await wait(0.15)


## Stand-in for interactables that poll Input.is_action_just_pressed("interact") (pedestal, door).
func _physics_process(_delta: float) -> void:
	if Input.is_action_just_pressed(&"interact"):
		_poll_hits += 1


func run() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	# --- dialog NPC
	var npc: Npc = load("res://scenes/npc/old_keeper.tscn").instantiate()
	npc.position = Vector2(7000, 7000)
	add_child(npc)
	await get_tree().process_frame
	npc.player_inside = true
	await _tap_e()
	check(npc._is_talking(), "E next to the NPC opens the dialog")
	var taps := 0
	while npc._is_talking() and taps < 40:
		_poll_hits = 0
		await _tap_e(12)
		taps += 1
	check(not npc._is_talking() and not get_tree().paused, "E advances and closes the dialog (%d taps), no re-open" % taps)
	check(_poll_hits == 0, "the E press that closed the dialog doesn't reach interact pollers (%d)" % _poll_hits)
	# Same press delivered again in the closing frame (other listener order) is ignored.
	var ev := InputEventAction.new()
	ev.action = &"interact"
	ev.pressed = true
	npc._mark_closed()
	npc._unhandled_input(ev)
	check(not npc._is_talking(), "interact in the frame the dialog closed is swallowed (one-frame cooldown)")
	await wait(0.1)
	await _tap_e()
	check(npc._is_talking(), "a new E press talks again")
	if npc._is_talking():
		npc._box._close("")
	await get_tree().process_frame
	npc.queue_free()

	# --- menu NPC (collector): E opens, E on the focused Close button closes
	var col: Collector = load("res://scenes/hub/collector.tscn").instantiate()
	col.position = Vector2(7000, 7000)
	add_child(col)
	await get_tree().process_frame
	col.player_inside = true
	await _tap_e()
	check(col._is_talking(), "E next to the collector opens its menu")
	if col.menu:
		col.menu.close_button.grab_focus()
	await _tap_e()
	await wait(0.2)
	check(not col._is_talking() and not get_tree().paused, "closing the collector menu with E doesn't re-open it")
	if col._is_talking():
		col.menu.close()
	await get_tree().process_frame
	col.queue_free()
	get_tree().paused = false
