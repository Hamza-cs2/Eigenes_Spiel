extends TestCase
## Playtest 2: weapon motions, combo cooldown, timed dash strike, pixel-perfect setting, death FX, item offsets.


func run() -> void:
	_test_motions()
	await _test_static()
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
	# playtest 4: HUD size setting
	var hud: Node = load("res://scenes/ui/hud.tscn").instantiate()
	runner.add_child(hud)
	await wait(0.05)
	MetaState.settings["hud_scale"] = 1.25
	hud.apply_hud_scale()
	check(is_equal_approx((hud.get_node("TopLeft") as Control).scale.x, 1.25), "HUD size setting scales the HUD")
	MetaState.settings["hud_scale"] = 1.0
	hud.queue_free()
	# playtest 4: low HP pulse
	var lh: LowHpPulse = load("res://scenes/effects/sprites/low_hp_pulse.tscn").instantiate()
	runner.add_child(lh)
	GameState.start_new_run()
	GameState.hp = GameState.get_max_hp()
	lh._process(0.1)
	check(not lh.rect.visible, "no low-HP pulse at full HP")
	GameState.hp = maxi(1, int(GameState.get_max_hp() * 0.1))
	lh._process(0.1)
	check(lh.rect.visible and lh.current_alpha() > 0.0, "low-HP pulse shows at 10% HP")
	GameState.hp = GameState.get_max_hp()
	lh.free()
	# playtest 4: a scroll = 1 effect + max HP (like Dead Cells)
	var before := GameState.get_max_hp()
	var bonus := GameState.scroll_hp_bonus()
	var up: UpgradeData = GameState.roll_upgrade_options(1)[0]
	var count := GameState.upgrade_count
	GameState.apply_scroll(up)
	check(bonus > 0 and GameState.upgrade_count == count + 1, "scroll gives exactly 1 effect")
	var extra := int(up.amount) if up.stat == "max_hp" else 0
	check(GameState.get_max_hp() == before + bonus + extra, "scroll also adds max HP (%d)" % bonus)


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


func _test_wall_hits() -> void:
	var root := Node2D.new()
	root.position = Vector2(-70000, -70000)
	runner.add_child(root)
	var src := Node2D.new()
	root.add_child(src)
	var hb: Hitbox = load("res://scenes/combat/hitbox.tscn").instantiate()
	hb.source = src
	hb.needs_line_of_sight = true
	src.add_child(hb)
	var hu: Hurtbox = load("res://scenes/combat/hurtbox.tscn").instantiate()
	hu.position = Vector2(40, -10)
	root.add_child(hu)
	await wait(0.05)
	hb.set_active(true)
	check(hb.can_see(hu), "hit lands with nothing in between")
	var wall := StaticBody2D.new()
	wall.collision_layer = 1
	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = Vector2(4, 64)
	cs.shape = rs
	wall.add_child(cs)
	wall.position = Vector2(20, -10)
	root.add_child(wall)
	await wait(0.05)
	check(not hb.try_hit(hu), "playtest 3: no hit through a thin wall")
	# playtest 5: a turret cast mid-air drops onto the floor below
	var floor_body := StaticBody2D.new()
	var fcs := CollisionShape2D.new()
	var frs := RectangleShape2D.new()
	frs.size = Vector2(200, 16)
	fcs.shape = frs
	floor_body.add_child(fcs)
	floor_body.position = Vector2(0, 108)
	root.add_child(floor_body)
	await wait(0.05)
	var turret: Skill = load("res://scenes/skills/crossbow_turret.tscn").instantiate()
	turret.position = Vector2(0, 0)
	root.add_child(turret)
	turret.activate(src)
	check(absf(turret.position.y - 100.0) < 1.0, "playtest 5: turret cast in the air lands on the floor (y %.0f)" % turret.position.y)
	root.queue_free()


func _test_player() -> void:
	await _test_wall_hits()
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
