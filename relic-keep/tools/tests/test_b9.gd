extends TestCase
## B9: boss presentation - name card text keys, music switch, camera pan + return, input never locked,
## death slow-mo always restored + music back, cleanup when freed mid-way.

const PRESENTATION := preload("res://scenes/ui/boss_presentation.tscn")


func run() -> void:
	var locale := TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	var root := Node2D.new()
	root.position = Vector2(41000, 30000)
	runner.add_child(root)
	var floor_body := StaticBody2D.new()
	floor_body.collision_layer = 1
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(2000, 32)
	shape.shape = rect
	floor_body.position = Vector2(0, 16)
	floor_body.add_child(shape)
	root.add_child(floor_body)
	var hidden: Array[Node] = []
	for other in get_tree().get_nodes_in_group("player"):
		other.remove_from_group("player")
		hidden.append(other)
	var player: Player = load("res://scenes/player/player.tscn").instantiate()
	player.position = Vector2(-120, -1)
	root.add_child(player)
	var phb := player.get_node_or_null("Hurtbox") as Area2D
	if phb:
		phb.set_deferred("monitoring", false)
		phb.set_deferred("monitorable", false)
	var boss: BossEnemy = load("res://scenes/enemies/warden.tscn").instantiate()
	boss.position = Vector2(120, -1)
	root.add_child(boss)
	await wait(0.3)

	# --- data
	var txt := BossPresentation.card_text(boss)
	check(txt[0] == "The Warden" and txt[1] == "Jailer of the Depths", "card text from keys (%s / %s)" % [txt[0], txt[1]])
	for id in ["boss", "final_boss", "miniboss"]:
		check(Audio._music.has(id), "music id '%s' registered" % id)
	var ak: BossEnemy = load("res://scenes/enemies/ash_king.tscn").instantiate()
	check(not ak.presentation_slowmo and ak.name_key != "", "Ash King: own death slow-mo, card keys set")
	ak.free()
	for p in ["res://scenes/enemies/keeper.tscn", "res://scenes/enemies/frost_colossus.tscn"]:
		var b: BossEnemy = load(p).instantiate()
		check(b.name_key != "" and b.epithet_key != "" and b.presentation_slowmo, "%s has card keys" % p.get_file())
		b.free()

	# --- intro
	Audio.music("hub", 0.01)
	var pres: BossPresentation = PRESENTATION.instantiate()
	root.add_child(pres)
	var intro_done := [false]
	pres.intro_finished.connect(func() -> void: intro_done[0] = true)
	pres.play(boss, "boss")
	await get_tree().process_frame
	check(Audio.current_music == "boss", "music switched to boss track")
	check(pres.card.visible and pres.name_label.text == "The Warden" and pres.title_label.text == "Jailer of the Depths", "name card shown")
	check(get_viewport().get_camera_2d() != player.camera, "intro camera takes over")
	check(not player.input_locked, "player input not locked during intro")
	await wait(pres.cam_in)
	var cam := get_viewport().get_camera_2d()
	check(cam != null and cam.zoom.x > player.camera.zoom.x * 1.1, "camera zoomed in on the boss")
	# Input during the intro works and does not stick.
	var x0 := player.global_position.x
	_key("move_right", true)
	await wait(0.25)
	_key("move_right", false)
	check(player.global_position.x > x0 + 5.0, "player can move during intro (%.1f)" % (player.global_position.x - x0))
	await wait(0.3)
	check(absf(player.velocity.x) < 1.0, "movement stops after release (no stuck input)")
	await wait(pres.cam_hold + pres.cam_out + 0.3)
	check(intro_done[0] and not pres.intro_running, "intro finishes")
	check(get_viewport().get_camera_2d() == player.camera, "camera back on the player")
	await wait(pres.card_hold + pres.card_fade * 2.0)
	check(not pres.card.visible, "name card hides")

	# --- death: slow-mo, always restored, music back
	boss._die()
	await get_tree().process_frame
	check(is_equal_approx(Engine.time_scale, pres.slowmo_scale), "death slow-mo (%.2f)" % Engine.time_scale)
	Engine.time_scale = 1.0 # e.g. a hit-stop ending mid slow-mo
	await get_tree().process_frame
	check(is_equal_approx(Engine.time_scale, pres.slowmo_scale), "slow-mo held against hit-stop")
	await wait(pres.slowmo_time + 0.3)
	check(Engine.time_scale == 1.0, "time scale restored")
	check(Audio.current_music == "hub", "music back to the previous track")
	check(not is_instance_valid(pres) or pres.is_queued_for_deletion(), "presentation frees itself")

	# --- freed mid-intro / mid slow-mo -> camera + time restored
	var boss2: BossEnemy = load("res://scenes/enemies/keeper.tscn").instantiate()
	boss2.position = Vector2(140, -1)
	root.add_child(boss2)
	await wait(0.1)
	var p2: BossPresentation = PRESENTATION.instantiate()
	root.add_child(p2)
	p2.play(boss2, "")
	await wait(0.1)
	check(Audio.current_music == "hub", "empty music id keeps the current track")
	p2.slowmo_active = true
	Engine.time_scale = p2.slowmo_scale
	p2.free()
	check(Engine.time_scale == 1.0, "time scale restored when freed")
	await get_tree().process_frame
	check(get_viewport().get_camera_2d() == player.camera, "camera returned when freed mid-intro")

	root.queue_free()
	for h in hidden:
		if is_instance_valid(h):
			h.add_to_group("player")
	Engine.time_scale = 1.0
	TranslationServer.set_locale(locale)
	await wait(0.1)


func _key(action: String, pressed: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = pressed
	Input.parse_input_event(ev)
