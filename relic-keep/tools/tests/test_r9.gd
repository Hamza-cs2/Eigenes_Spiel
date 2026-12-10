extends TestCase
## R9: darkness twist, lantern, lurker visibility.


func run() -> void:
	var world := Node2D.new()
	add_child(world)
	var p: Player = load("res://scenes/player/player.tscn").instantiate()
	p.position = Vector2(9000, 0)
	world.add_child(p)
	var twist := DarknessTwist.new()
	world.add_child(twist)
	twist.setup(world)
	check(twist.modulate_node != null and twist.modulate_node.get_parent() == world, "CanvasModulate added")
	check(twist.player_light != null and twist.player_light.get_parent() == p, "player light")
	check(is_equal_approx(DarknessTwist.light_radius(twist.player_light), 90.0), "player light radius 90")
	var rd := RegionData.by_id("sunken_catacombs")
	check(rd.twist_script != null and rd.enemy_weights.has("lurker"), "region data")
	# lantern
	var lan: Lantern = load("res://scenes/level/lantern.tscn").instantiate()
	lan.position = Vector2(9300, 0)
	world.add_child(lan)
	await wait(0.1)
	check(not lan.is_lit and lan.get_node_or_null("PointLight2D") == null, "lantern unlit, no light")
	lan._set_inside(true)
	var ev := InputEventAction.new()
	ev.action = &"interact"
	ev.pressed = true
	Input.parse_input_event(ev)
	await wait(0.1)
	check(lan.is_lit and lan.light != null and lan.light.is_in_group("light_sources"), "lantern lit on interact")
	# lurker
	var l: LurkerEnemy = load("res://scenes/enemies/lurker.tscn").instantiate()
	l.position = Vector2(9600, 0)
	l.fade_speed = 0.0
	world.add_child(l)
	await wait(0.1)
	check(l.max_hp == 34, "lurker 34 hp")
	check(l.sprite.modulate.a < 0.01, "lurker hidden outside light")
	l.global_position = p.global_position + Vector2(50, 0)
	await wait(0.1)
	check(l.sprite.modulate.a > 0.99, "lurker visible in player light")
	l.global_position = lan.global_position + Vector2(100, -16)
	p.global_position = lan.global_position - Vector2(400, 0)
	await wait(0.1)
	check(l.sprite.modulate.a > 0.99, "lurker visible in lantern light")
	world.queue_free()
