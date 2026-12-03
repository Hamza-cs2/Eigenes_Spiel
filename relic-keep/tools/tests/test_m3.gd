extends TestCase
## M3: dialog json, DialogBox flow, Npc.

var _got := "<none>"


func _press(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	Input.parse_input_event(e)
	await wait(0.1)
	var r := InputEventAction.new()
	r.action = action
	r.pressed = false
	Input.parse_input_event(r)
	await wait(0.05)


func run() -> void:
	var d := DialogBox.load_dialog("old_keeper_intro")
	check(d.get("lines", []).size() == 3 and d.get("choices", []).size() == 2, "dialog json loads (3 lines, 2 choices)")
	var keys := FileAccess.get_file_as_string("res://data/text/dialog.csv")
	for l: Dictionary in d["lines"]:
		check(keys.contains(l["text"] + ","), "csv has " + l["text"])

	var box: DialogBox = load("res://scenes/ui/dialog_box.tscn").instantiate()
	get_tree().root.add_child(box)
	box.finished.connect(func(id: String) -> void: _got = id)
	await wait(0.1)
	check(box.open("old_keeper_intro"), "open returns true")
	await wait(0.05)
	check(get_tree().paused, "game paused while open")
	check(box.text_label.text == tr("DLG_KEEPER_1"), "first line shown")
	await _press("interact")
	check(box.text_label.visible_characters == -1, "press skips typewriter")
	await _press("interact")
	check(box.text_label.text == tr("DLG_KEEPER_2"), "advanced to line 2")
	await _press("interact")
	await _press("interact")
	await _press("interact")
	await _press("interact")
	check(box.choice_box.visible and box.choice_box.get_child_count() == 2, "choices shown")
	box.choice_box.get_child(1).pressed.emit()
	await wait(0.05)
	check(_got == "leave", "finished emitted with choice id (%s)" % _got)
	check(not get_tree().paused and not box.is_open, "game unpaused")
	box.queue_free()

	var npc: Npc = load("res://scenes/npc/old_keeper.tscn").instantiate()
	npc.position = Vector2(5000, 5000)
	get_tree().root.add_child(npc)
	await wait(0.1)
	check(npc.collision_layer == 32 and npc.collision_mask == 2, "npc layers")
	check(npc.talk(), "npc.talk opens dialog")
	await wait(0.05)
	check(get_tree().paused, "paused by npc dialog")
	get_tree().paused = false
	npc.queue_free()
	for n in get_tree().root.get_children():
		if n is DialogBox:
			n.queue_free()
