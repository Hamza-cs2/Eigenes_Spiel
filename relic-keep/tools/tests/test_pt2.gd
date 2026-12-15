extends TestCase
## Playtest 2: weapon motions, combo cooldown, timed dash strike, pixel-perfect setting, death FX, item offsets.


func run() -> void:
	_test_motions()
	_test_static()
	await _test_player()


func _test_motions() -> void:
	check(ItemDB.weapon_by_id("spear").get_motion() == WeaponData.Motion.THRUST, "spear thrusts")
	check(ItemDB.weapon_by_id("rapier").get_motion() == WeaponData.Motion.THRUST, "rapier thrusts")
	check(ItemDB.weapon_by_id("mace").get_motion() == WeaponData.Motion.SMASH, "mace smashes")
	check(ItemDB.weapon_by_id("hand_axe").get_motion() == WeaponData.Motion.SMASH, "axe smashes")
	check(ItemDB.weapon_by_id("rusty_sword").get_motion() == WeaponData.Motion.SWING, "sword swings")
	for m in [WeaponData.Motion.SWING, WeaponData.Motion.THRUST, WeaponData.Motion.SMASH]:
		check(Player.DASH_ATTACKS.has(m), "dash strike for motion %d" % m)
	var sf: SpriteFrames = load("res://assets/sprites/player/player.tres")
	check(sf.has_animation(&"thrust") and sf.get_frame_count(&"thrust") == 4, "player thrust animation")
	var anchors: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/sprites/player/hand_anchors.json"))
	check(anchors is Dictionary and (anchors["idle"] as Array).size() == 4 and anchors.has("run"), "playtest 3: per-frame hand anchors for the held weapon")
	var sm: Node = load("res://scenes/ui/settings_menu.tscn").instantiate()
	check(sm.get_node_or_null("Box/Scroll/Grid") != null, "playtest 3: settings list scrolls")
	sm.free()


func _test_static() -> void:
	SettingsMenu.apply_scaling()
	check(runner.get_tree().root.content_scale_stretch == Window.CONTENT_SCALE_STRETCH_INTEGER, "pixel-perfect scaling on by default")
	check(not Balance.get_default().player_squash, "player squash off by default")
	for id in ["enemy_death_gore", "enemy_death_ring"]:
		check(load("res://scenes/effects/%s.tscn" % id).instantiate() is BurstEffect, "%s is a burst effect" % id)
	var key: Node = load("res://scenes/items/key_pickup.tscn").instantiate()
	check((key.get_node("Sprite") as Node2D).position.y < 0.0, "key art lifted out of the floor")
	key.free()
	# music styles: every style has every track, classic stays the bank file, setting switches files
	var old_style: Variant = MetaState.settings.get("music_style", "classic")
	for st in ["orchestral", "ambient"]:
		MetaState.settings["music_style"] = st
		var missing: Array = []
		for id in Audio._music:
			if not Audio.music_file(id).contains("/%s/" % st):
				missing.append(id)
		check(missing.is_empty(), "%s style has every track %s" % [st, missing])
		var s := Audio._load_stream("music:" + Audio.music_file("menu"), Audio.music_file("menu"))
		check(s is AudioStreamOggVorbis and (s as AudioStreamOggVorbis).loop, "%s menu track loads and loops" % st)
	MetaState.settings["music_style"] = "custom"
	check(Audio.music_file("boss") == str(Audio._music["boss"]["file"]), "custom style falls back to classic")
	MetaState.settings["music_style"] = old_style


func _test_player() -> void:
	GameState.start_new_run()
	var p: Player = load("res://scenes/player/player.tscn").instantiate()
	p.position = Vector2(-90000, -90000)
	runner.add_child(p)
	await wait(0.1)
	# combo cooldown: a single swing ends with a cooldown, a press during it is buffered
	p._request_attack()
	check(p.attacking, "swing starts")
	await wait(0.4)
	check(not p.attacking and p.attack_cooldown > 0.0, "cooldown after the combo ends")
	p._request_attack()
	check(not p.attacking, "press during cooldown does not swing at once")
	await wait(0.6)
	check(p.attacking or p.attack_cooldown > 0.0, "buffered press swings after the cooldown")
	await wait(1.0)
	# dash strike timing
	p._start_dash(1.0)
	p._try_dash_strike()
	check(not p.dash_striking, "attack right at dash start = too early, no strike")
	await wait(0.4)
	p.attack_cooldown = 0.0
	p._start_dash(1.0)
	await wait(0.1)
	p._try_dash_strike()
	check(p.dash_striking, "attack late in the dash = dash strike")
	await wait(0.8)
	check(not p.dash_striking and not p.attacking, "dash strike finishes")
	p.queue_free()
