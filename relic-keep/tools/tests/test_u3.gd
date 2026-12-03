extends TestCase
## U3: InputPrompt shows key/button and switches with the last used device.


func run() -> void:
	var p: InputPrompt = load("res://scenes/ui/input_prompt.tscn").instantiate()
	p.action = &"interact"
	p.text_before = "Press"
	add_child(p)
	await wait(0.1)
	var key: Label = p.get_node("Key")
	check(key.text == "[E]", "default shows E (got %s)" % key.text)
	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_Y
	b.pressed = true
	Input.parse_input_event(b)
	await wait(0.1)
	check(key.text == "[Y]", "gamepad label after joypad event (got %s)" % key.text)
	var k := InputEventKey.new()
	k.physical_keycode = KEY_SPACE
	k.keycode = KEY_SPACE
	k.pressed = true
	Input.parse_input_event(k)
	await wait(0.1)
	check(key.text == "[E]", "back to keyboard after key event (got %s)" % key.text)
	check(InputPrompt.label_for(&"attack", false) == "J", "attack key label J")
	p.queue_free()
