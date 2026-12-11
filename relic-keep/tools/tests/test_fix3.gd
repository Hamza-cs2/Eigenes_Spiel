extends TestCase
## FIX3: W6 off-hand aim (8 dirs), B9 boss idle + invulnerable during the intro pan,
## K3 skill names via tr(), Windows export preset includes *.txt, Q0 deterministic coins/keys.

const AIM_ACTIONS: Array[String] = ["move_left", "move_right", "move_down", "jump"]


func run() -> void:
	await _test_offhand_aim()
	await _test_boss_intro()
	_test_skill_names()
	_test_export_preset()
	await _test_q0()


func _release_aim() -> void:
	for a in AIM_ACTIONS:
		Input.action_release(a)


# ---------------------------------------------------------------- W6 aim
func _test_offhand_aim() -> void:
	var old_m: WeaponData = GameState.main_hand
	var old_o: WeaponData = GameState.off_hand
	var root := Node2D.new()
	root.position = Vector2(52000, 9000)
	add_child(root)
	var floor_body := StaticBody2D.new()
	var fcs := CollisionShape2D.new()
	var fshape := RectangleShape2D.new()
	fshape.size = Vector2(600, 20)
	fcs.shape = fshape
	floor_body.add_child(fcs)
	floor_body.position = Vector2(0, 10)
	root.add_child(floor_body)
	GameState.main_hand = load("res://data/weapons/rusty_sword.tres")
	GameState.off_hand = null
	var p: Player = load("res://scenes/player/player.tscn").instantiate()
	root.add_child(p)
	await wait(0.2)
	for path in ["res://data/weapons/throwing_knives.tres", "res://data/weapons/hand_crossbow.tres"]:
		GameState.equip_weapon(load(path))
		await wait(0.1)
		var l := (p.get_node("OffHandUser") as OffHandUser).current as OffHandLauncher
		check(l != null, "%s equipped" % path.get_file())
		if l == null:
			continue
		p.facing = -1
		_release_aim()
		check(l.aim_dir(p) == Vector2(-1, 0), "%s: no input -> facing" % path.get_file())
		var cases := {
			["move_right"]: Vector2(1, 0),
			["jump"]: Vector2(0, -1),
			["move_down"]: Vector2(0, 1),
			["move_right", "jump"]: Vector2(1, -1).normalized(),
			["move_left", "move_down"]: Vector2(-1, 1).normalized(),
		}
		for keys: Array in cases:
			_release_aim()
			for a: String in keys:
				Input.action_press(a)
			var d := l.aim_dir(p)
			check(d.is_equal_approx(cases[keys]), "%s aims %s -> %s" % [path.get_file(), keys, d])
		# A launched projectile flies the aimed way.
		_release_aim()
		Input.action_press("jump")
		var proj := l.launch(p)
		_release_aim()
		check(proj != null and proj.direction.is_equal_approx(Vector2(0, -1)), "%s fires upward while up is held" % path.get_file())
		if proj:
			proj.queue_free()
	_release_aim()
	GameState.main_hand = old_m
	GameState.off_hand = old_o
	root.queue_free()
	await wait(0.05)


# ---------------------------------------------------------------- B9 boss intro
func _test_boss_intro() -> void:
	var hidden: Array[Node] = []
	for other in get_tree().get_nodes_in_group("player"):
		other.remove_from_group("player")
		hidden.append(other)
	var lv: Level = null
	var arena: BossArena = null
	for s in 20:
		lv = Level.new()
		lv.position = Vector2(-60000, 40000)
		add_child(lv)
		var rng := RandomNumberGenerator.new()
		rng.seed = 4400 + s
		lv.build(rng, 1, 0, false)
		for r in lv.rooms:
			if r is BossArena and r.boss != null:
				arena = r
		if arena:
			break
		await get_tree().process_frame # deferred pickups land in the tree, then everything is freed
		lv.queue_free()
	check(arena != null, "B9: test level has a boss arena")
	if arena == null:
		lv.queue_free()
		_restore_players(hidden)
		return
	var player: Player = load("res://scenes/player/player.tscn").instantiate()
	player.position = lv.to_local(arena.to_global(Vector2(arena.size_tiles.x * 8, (arena.size_tiles.y - 2) * 16 - 1)))
	player.set_physics_process(false)
	lv.add_child(player)
	await wait(0.2)
	var boss := arena.boss
	var hp0 := boss.hp
	arena.start_fight()
	var pres: BossPresentation = arena.get_children().filter(func(n: Node) -> bool: return n is BossPresentation).front()
	check(pres != null and pres.intro_running, "B9: intro pan running")
	await wait(0.1)
	check(not boss.active and boss.target == null and boss.hurtbox.invincible, "B9: boss idle + invulnerable during the pan")
	check(boss.hp == hp0, "B9: boss untouched during the pan")
	var waited := 0.0
	while pres and is_instance_valid(pres) and pres.intro_running and waited < 3.0:
		await wait(0.05)
		waited += 0.05
	await wait(0.05)
	check(boss.active and not boss.hurtbox.invincible, "B9: boss activates when the pan ends (%.2fs)" % waited)
	await wait(0.2)
	check(boss.target == player, "B9: boss targets the player after the intro")
	player.queue_free()
	lv.queue_free()
	Engine.time_scale = 1.0
	await wait(0.05)
	_restore_players(hidden)


func _restore_players(hidden: Array[Node]) -> void:
	for n in hidden:
		if is_instance_valid(n):
			n.add_to_group("player")


# ---------------------------------------------------------------- K3 text keys
func _test_skill_names() -> void:
	var locale := TranslationServer.get_locale()
	var expect := {
		"crossbow_turret": ["Crossbow Turret", "Armbrust-Geschütz"],
		"relic_barrier": ["Relic Barrier", "Reliktbarriere"],
		"shadow_step": ["Shadow Step", "Schattenschritt"],
	}
	for id: String in expect:
		var sd: SkillData = load("res://data/skills/%s.tres" % id)
		check(sd.skill_name.begins_with("SKILL_") and sd.description.ends_with("_DESC"), "K3 %s uses text keys" % id)
		TranslationServer.set_locale("en")
		check(EquipmentPickup.equip_name(sd) == expect[id][0] and ItemDB.item_name_of(sd) == expect[id][0], "K3 %s name (en)" % id)
		check(tr(sd.description) != sd.description, "K3 %s description translates" % id)
		TranslationServer.set_locale("de")
		check(EquipmentPickup.equip_name(sd) == expect[id][1], "K3 %s name (de)" % id)
	TranslationServer.set_locale(locale)


# ---------------------------------------------------------------- export preset
func _test_export_preset() -> void:
	var cfg := ConfigFile.new()
	check(cfg.load("res://export_presets.cfg") == OK, "export_presets.cfg exists")
	var found := false
	for sec in cfg.get_sections():
		if sec.begins_with("preset.") and sec.count(".") == 1 and cfg.get_value(sec, "name", "") == "Windows Desktop":
			found = true
			check(str(cfg.get_value(sec, "include_filter", "")).contains("*.txt"), "Windows preset includes *.txt (credits)")
			check(cfg.get_value(sec, "export_path", "") == "build/windows/RelicKeep.exe", "Windows export path")
	check(found, "Windows Desktop export preset exists")


# ---------------------------------------------------------------- Q0
## The core play test pins the run seed (GameState.fixed_seed) + global RNG and uses its own meta save.
func _test_q0() -> void:
	var old_items: Array = GameState.items.duplicate()
	var layouts: Array[String] = []
	var seeds: Array[int] = []
	for i in 2:
		GameState.fixed_seed = 4242
		GameState.start_new_run()
		seeds.append(GameState.rng.seed)
		var lv := Level.new()
		lv.position = Vector2(70000, -50000)
		add_child(lv)
		lv.build(GameState.rng, 1, 0, false)
		layouts.append(",".join(lv.rooms.map(func(r: RoomTemplate) -> String:
			return "%s@%s%s" % [r.scene_file_path.get_file(), r.position, "K" if r.guarded_key else ""])))
		await get_tree().process_frame
		lv.queue_free()
	GameState.fixed_seed = 0
	check(seeds[0] == 4242 and seeds[1] == 4242, "Q0: fixed_seed pins the run seed")
	check(layouts[0] == layouts[1] and layouts[0] != "", "Q0: same seed -> same level")
	GameState.start_new_run()
	check(GameState.rng.seed != 4242, "Q0: fixed_seed 0 -> random run again")
	var runner_script: GDScript = load("res://tools/test_runner.gd")
	var consts := runner_script.get_script_constant_map()
	check(consts.get("CORE_SEED", 0) != 0 and str(consts.get("CORE_META", "")).begins_with("user://test_"), "Q0: core play test uses fixed seed + own meta save")
	check(str(consts.get("CORE_META", "")).contains("%d"), "Q0: core meta save is per process (user:// is shared by worktrees)")
	check(not MetaState.save_path.begins_with("user://test_core_meta"), "Q0: real meta save path restored after the core test")
	GameState.items = old_items
	await wait(0.05)
