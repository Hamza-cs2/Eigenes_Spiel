extends TestCase
## K5: synergy relics/upgrades + the stat hooks they use.


func _relic(name: String) -> ItemData:
	for r in ItemDB.relics:
		if r.item_name == name:
			return r
	return null


func _press(down: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = "offhand"
	ev.pressed = down
	Input.parse_input_event(ev)


func run() -> void:
	for n in ["Plague Censer", "Tower Buckle", "Sage Beads", "Cinder Idol", "Duelist's Mark", "Alchemist's Vial", "Archmage Sigil"]:
		check(_relic(n) != null, "relic %s loads" % n)
	var ids := {}
	for u in ItemDB.upgrades:
		ids[u.id] = u
	for id in ["status_damage_0_0_15", "status_damage_1_0_35", "block_power_0_0_15", "skill_cooldown_0_m0_08",
			"skill_cooldown_1_m0_18", "dmg_vs_burning_1_0_2", "parry_heal_0_5_0", "flask_heal_0_0_1", "flask_heal_1_0_2"]:
		check(ids.has(id) and ids[id].stat in GameState.BASE_STATS, "upgrade %s loads" % id)

	GameState.start_new_run()
	# Stats from relics
	GameState.add_item(_relic("Sage Beads"))
	check(is_equal_approx(GameState.get_stat("skill_cooldown"), 0.85), "sage beads: skill cd x0.85")
	var base_flask := GameState.flask_heal_pct()
	GameState.add_item(_relic("Alchemist's Vial"))
	check(is_equal_approx(GameState.flask_heal_pct(), base_flask + 0.15), "vial: flask heal +15%")
	GameState.upgrades["block_power"] = 5.0
	check(is_equal_approx(GameState.get_stat("block_power"), 0.9), "block_power clamped 0.9")
	GameState.start_new_run()

	var room := Node2D.new()
	room.position = Vector2(8000, 5000)
	add_child(room)
	var floor_body := StaticBody2D.new()
	var fs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(800, 16)
	fs.shape = rect
	floor_body.add_child(fs)
	floor_body.position = Vector2(0, 8)
	room.add_child(floor_body)
	var player: Player = load("res://scenes/player/player.tscn").instantiate()
	room.add_child(player)
	player.global_position = room.global_position + Vector2(-100, -1)
	var e: Enemy = load("res://scenes/enemies/walker.tscn").instantiate()
	room.add_child(e)
	e.global_position = room.global_position + Vector2(100, -1)
	e.set_physics_process(false)
	await wait(0.1)
	var burn: StatusData = load("res://data/statuses/burn.tres")

	# status damage
	GameState.upgrades["status_damage"] = 0.5
	var hp := e.hp
	e.status._tick(burn, 2)
	check(hp - e.hp == roundi(burn.damage_per_tick * 2 * 1.5), "status dmg +50%% (%d)" % (hp - e.hp))
	GameState.upgrades.erase("status_damage")

	# +dmg vs burning (only from the player)
	GameState.upgrades["dmg_vs_burning"] = 0.2
	var info := DamageInfo.new()
	info.amount = 10
	info.source = player
	info.origin = e.global_position
	hp = e.hp
	e._on_hurt(info)
	check(hp - e.hp == 10, "no bonus without burn (%d)" % (hp - e.hp))
	e.status.apply(burn, 1)
	info = DamageInfo.new()
	info.amount = 10
	info.source = player
	info.origin = e.global_position
	hp = e.hp
	e._on_hurt(info)
	check(hp - e.hp == 12, "+20%% vs burning (%d)" % (hp - e.hp))
	GameState.upgrades.erase("dmg_vs_burning")
	e.queue_free()

	# block power + parry heal (wooden shield)
	var old_o: WeaponData = GameState.off_hand
	GameState.equip_weapon(load("res://data/weapons/wooden_shield.tres"))
	await wait(0.1)
	var u: OffHandUser = player.get_node("OffHandUser")
	var sh := u.current as Shield
	check(sh != null, "shield equipped")
	if sh:
		GameState.upgrades["parry_heal"] = 7.0
		GameState.hp = 50
		player.facing = 1
		_press(true)
		await wait(0.05)
		var hit := DamageInfo.new()
		hit.amount = 20
		hit.origin = player.global_position + Vector2(40, 0)
		player._on_hurt(hit)
		check(GameState.hp == 57, "parry heals 7 (%d)" % GameState.hp)
		await wait(0.25)
		check(not sh.is_parrying(), "parry window over")
		GameState.upgrades["block_power"] = 0.5
		hit = DamageInfo.new()
		hit.amount = 100
		hit.origin = player.global_position + Vector2(40, 0)
		var blocked := u.modify_incoming_damage(hit)
		check(blocked.amount == roundi(100 * sh.front_mult * 0.5), "block power halves blocked dmg (%d)" % blocked.amount)
		_press(false)
		await wait(0.05)
	GameState.upgrades.clear()
	GameState.off_hand = old_o
	room.queue_free()
	await wait(0.05)
