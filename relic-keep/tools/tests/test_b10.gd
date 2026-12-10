extends TestCase
## B10: Warden rework - HP from Balance, 5 attacks reachable (distance weighted), never 3x the same,
## shield bash stuns, leap slam lands near the player, phase 2 roar summons exactly once.

const WARDEN := "res://scenes/enemies/warden.tscn"
const FIVE := ["slash", "charge", "shield_bash", "leap_slam", "chain_sweep"]


func run() -> void:
	GameState.start_new_run()
	var bal := Balance.get_default()
	# --- HP from Balance (+ scaling)
	var w: WardenBoss = load(WARDEN).instantiate()
	w.setup(1.0, 1.0)
	check(w.max_hp == bal.warden_hp and bal.warden_hp >= 500, "warden HP from Balance (%d)" % w.max_hp)
	w.free()
	w = load(WARDEN).instantiate()
	w.setup(1.5, 1.0)
	check(w.max_hp == roundi(bal.warden_hp * 1.5), "warden HP still scales per level")
	w.free()

	# --- arena
	var room := Node2D.new()
	room.position = Vector2(7000, 7000)
	add_child(room)
	var floor_body := StaticBody2D.new()
	var fs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(1200, 16)
	fs.shape = rect
	floor_body.add_child(fs)
	floor_body.position = Vector2(0, 8)
	room.add_child(floor_body)
	var boss: WardenBoss = load(WARDEN).instantiate()
	boss.setup(1.0, 1.0)
	boss.position = Vector2(-150, -1)
	room.add_child(boss)
	# Players leaked by earlier tests would be targeted instead: hide them from the group meanwhile.
	var others := get_tree().get_nodes_in_group("player")
	for o in others:
		o.remove_from_group("player")
	var player: Player = load("res://scenes/player/player.tscn").instantiate()
	player.position = Vector2(-150 + 40, -1)
	room.add_child(player)
	await wait(0.3)
	check(boss.hp == bal.warden_hp, "warden spawns with full Balance HP")

	# --- attack choice: all 5 reachable, weighted by distance, no 3x repeat
	var seen := {}
	var seq: Array[String] = []
	for i in 400:
		var dist := 30.0 if i % 2 == 0 else 160.0
		var c := boss._choose_attack(_options(boss, dist), dist)
		seen[c] = true
		seq.append(c)
	var all5 := true
	for a in FIVE:
		all5 = all5 and seen.has(a)
	check(all5, "all 5 warden attacks reachable (%s)" % [seen.keys()])
	boss.history.clear()
	var far_ok := true
	var repeat := false
	seq.clear()
	for i in 300:
		var c := boss._choose_attack(_options(boss, 30.0), 30.0)
		seq.append(c)
		if seq.size() >= 3 and seq[-1] == seq[-2] and seq[-2] == seq[-3]:
			repeat = true
	for i in 100:
		var c := boss._choose_attack(_options(boss, 160.0), 160.0)
		far_ok = far_ok and c in ["charge", "leap_slam", "chain_sweep"]
		seq.append(c)
		if seq[-1] == seq[-2] and seq[-2] == seq[-3]:
			repeat = true
	check(not repeat, "never the same attack 3x in a row")
	check(far_ok, "far away: only charge / leap slam / chain sweep")
	for a in FIVE + ["combo", "roar"]:
		check(boss.has_method("_attack_" + a), "warden has attack %s" % a)

	# --- shield bash stuns
	boss.active = true
	boss.aggroed = true
	boss._pause = 99.0
	boss.facing = 1
	boss.attack_pivot.scale.x = 1
	player.global_position = boss.global_position + Vector2(24, 0)
	boss.busy = false
	boss._attack_shield_bash()
	await wait(0.8)
	check(player.status.has_status(&"stun"), "shield bash stuns the player")
	await wait(0.8)

	# --- leap slam lands near the player
	player.get_node("Hurtbox").monitoring = false
	await wait(0.5)
	boss.busy = false
	boss._atk_id += 1
	boss.global_position = room.global_position + Vector2(-150, -1)
	player.global_position = room.global_position + Vector2(-20, -1)
	player.velocity = Vector2.ZERO
	await wait(0.2)
	var px := player.global_position.x
	boss._attack_leap_slam()
	await wait(1.8)
	check(absf(boss.global_position.x - px) < 20.0, "leap lands near the player (%.0f px off)" % absf(boss.global_position.x - px))
	check(boss.is_on_floor(), "warden back on the floor after leap")
	await wait(1.0)

	# --- phase 2: roar summons once
	var summons: Array[String] = []
	boss.summon_requested.connect(func(kind: String, _p: Vector2) -> void: summons.append(kind))
	boss._atk_id += 1
	boss.busy = false
	boss._pause = 0.0
	boss.hp = int(boss.max_hp * 0.45)
	await wait(1.5)
	check(boss.phase == 2, "phase 2 at 50%")
	check(summons.size() == 2 and summons.count("walker") == 2, "roar summons 2 walkers (%s)" % [summons])
	check(boss.attack_pause * 0.6 == boss._next_pause() and boss._speed() < 1.0, "phase 2 is faster")
	var seen2 := {}
	for i in 200:
		seen2[boss._choose_attack(_options(boss, 30.0), 30.0)] = true
	check(seen2.has("combo") and not seen2.has("roar"), "phase 2 adds combo, roar not repeated")
	await wait(3.0)
	check(summons.size() == 2, "roar only once")

	room.queue_free()
	await wait(0.1)
	for o in others:
		if is_instance_valid(o):
			o.add_to_group("player")


## Same option list as BossEnemy._ai builds.
func _options(boss: WardenBoss, dist: float) -> Array[String]:
	var o: Array[String] = []
	if dist < boss.slash_range * 1.5:
		o.append_array(["slash", "slash"])
	if dist > 56.0:
		o.append("charge")
	o.append_array(boss._extra_options(dist))
	return o
