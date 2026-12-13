extends TestCase
## FIX6: Old Keeper "Any advice?" reachable from every dialog variant, flask sip VFX while drinking,
## Toxic Sewers mid background without floating bright slime lines, loot pickups never rest in walls.

var _root: Node2D


func run() -> void:
	_check_keeper_choices()
	_check_sewer_background()
	var old_root: Node = GameState.effects_root
	_root = Node2D.new()
	_root.position = Vector2(9000, 6000)
	add_child(_root)
	GameState.effects_root = _root
	await _check_flask_sip()
	await _check_key_guard()
	GameState.effects_root = old_root
	_root.queue_free()
	await wait(0.05)
	GameState.start_new_run()


func _check_keeper_choices() -> void:
	var d := DialogBox.load_dialog("old_keeper_intro")
	var all_ok := true
	for v: Dictionary in d.get("variants", []):
		var only := d.duplicate(true)
		var plain := v.duplicate(true)
		plain.erase("if")
		only["variants"] = [plain]
		var picked := DialogPicker.pick(only, false)
		var ids: Array = picked["choices"].map(func(c: Dictionary) -> String: return String(c["id"]))
		if not ids.has("advice"):
			all_ok = false
	check(all_ok, "every Old Keeper variant offers 'Any advice?'")
	var own := {"lines": ["A"], "choices": [{"id": "x", "text": "X"}],
		"variants": [{"lines": ["B"], "choices": [{"id": "y", "text": "Y"}]}]}
	check(String(DialogPicker.pick(own, false)["choices"][0]["id"]) == "y", "a variant's own choices still win")


func _check_sewer_background() -> void:
	var img := (load("res://assets/sprites/backgrounds/toxic_sewers_mid.png") as Texture2D).get_image()
	img.decompress()
	var bright := 0
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.4 and c.g > c.r + 0.16 and c.g > c.b + 0.08:
				bright += 1
	check(bright == 0, "sewer mid layer has no bright slime lines (%d px)" % bright)


func _count_group(id: String) -> int:
	var n := 0
	for c in _root.get_children():
		if c.scene_file_path.ends_with("/%s.tscn" % id):
			n += 1
	return n


func _check_flask_sip() -> void:
	GameState.start_new_run()
	var p: Player = load("res://scenes/player/player.tscn").instantiate()
	p.position = Vector2(300, 0)
	_root.add_child(p)
	await wait(0.2)
	GameState.hp = 1
	GameState.flask_charges = maxi(GameState.flask_charges, 1)
	var flask: Flask = p.flask
	check(flask.start_drink(), "flask drink starts")
	check(_count_group("flask_sip") >= 1, "sip droplets at drink start")
	await wait(Balance.get_default().flask_drink_time + 0.1)
	check(flask.sips >= 2, "several sips while drinking (%d)" % flask.sips)
	p.queue_free()
	await wait(0.1)


func _check_key_guard() -> void:
	var wall := StaticBody2D.new()
	wall.collision_layer = 1
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(48, 48)
	shape.shape = rect
	wall.add_child(shape)
	wall.position = Vector2(600, 0)
	_root.add_child(wall)
	await wait(0.05)
	var key := LootPickup.spawn_key(_root, Vector2(600, 0)) # spawned inside the wall
	await wait(0.3)
	check(is_instance_valid(key) and not key.is_inside_solid(), "key pushed out of the wall (%s)" % key.global_position)
	key.freeze = true
	key.global_position = wall.global_position + Vector2(-40, 0)
	check(not key._has_line_of_sight(wall.global_position + Vector2(40, 0)), "no magnet line of sight through a wall")
	check(key._has_line_of_sight(wall.global_position + Vector2(-40, -60)), "line of sight in the open")
	key.queue_free()
	wall.queue_free()
	await wait(0.05)
