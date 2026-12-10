extends TestCase
## R6: Throne of Ash – Ember Knight (front shield, slow turn, burning overhead slam + floor fire),
## Fire vent (idle -> smoke -> 2-tile flame column, burns player + enemies), region data, Ash King summons.

const KNIGHT := preload("res://scenes/enemies/ember_knight.tscn")
const VENT := preload("res://scenes/hazards/fire_vent.tscn")


func _block(at: Vector2, size: Vector2, world: Node) -> void:
	var f := StaticBody2D.new()
	f.collision_layer = 1
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = size
	cs.shape = r
	f.add_child(cs)
	f.position = at
	world.add_child(f)


func _info(origin: Vector2, heavy := false, amount := 10) -> DamageInfo:
	var i := DamageInfo.new()
	i.amount = amount
	i.origin = origin
	i.is_heavy = heavy
	return i


func run() -> void:
	var world := Node2D.new()
	add_child(world)
	var base := Vector2(14000, 3200)
	_block(base + Vector2(0, 10), Vector2(1400, 20), world) # floor top = base.y
	# --- Ember Knight: stats + shield
	var k: EmberKnightEnemy = KNIGHT.instantiate()
	k.position = base
	world.add_child(k)
	await wait(0.1)
	check(k is MeleeEnemy and k.max_hp == 70 and not k.interruptible, "ember knight: armored melee, 70 hp")
	k.set_physics_process(false)
	k.facing = 1
	var blocked := [0]
	k.blocked.connect(func(_i: DamageInfo) -> void: blocked[0] += 1)
	k._on_hurt(_info(k.global_position + Vector2(20, 0)))
	check(k.hp == 70 and blocked[0] == 1, "light hit from the front is blocked (hp %d)" % k.hp)
	k._on_hurt(_info(k.global_position + Vector2(20, 0), true))
	check(k.hp == 60, "heavy hit from the front goes through (hp %d)" % k.hp)
	k._on_hurt(_info(k.global_position + Vector2(-20, 0)))
	check(k.hp == 50 and blocked[0] == 1, "light hit from behind goes through (hp %d)" % k.hp)
	k.queue_free()
	await wait(0.1)
	# --- slow turn + slam (burn + floor fire)
	GameState.hp = GameState.get_max_hp()
	var p: Player = load("res://scenes/player/player.tscn").instantiate()
	p.position = base + Vector2(-20, 0)
	world.add_child(p)
	var k2: EmberKnightEnemy = KNIGHT.instantiate()
	k2.position = base
	world.add_child(k2)
	await wait(0.1)
	k2.facing = 1
	k2.aggroed = true
	k2.attack_timer = 0.0
	await wait(0.25)
	check(k2.facing == 1 and not k2.attacking, "knight does not turn around instantly")
	var hp0 := GameState.hp
	var fire_seen := false
	for i in 40:
		await wait(0.05)
		if world.get_children().any(func(n: Node) -> bool: return n is FloorFire):
			fire_seen = true
		if GameState.hp < hp0 and fire_seen:
			break
	check(k2.facing == -1, "knight turned to the player behind it")
	check(GameState.hp < hp0 and p.status.stacks_of(&"burn") >= 1, "overhead slam hurts + burns (hp %d->%d)" % [hp0, GameState.hp])
	check(fire_seen, "slam leaves a floor fire")
	k2.queue_free()
	p.queue_free()
	for n in world.get_children():
		if n is FloorFire:
			n.queue_free()
	await wait(0.1)
	# --- Fire vent cycle
	var v: FireVent = VENT.instantiate()
	v.random_start = false
	v.position = base + Vector2(400, 0)
	world.add_child(v)
	await wait(0.1)
	var hs := (v.player_hitbox.get_node("CollisionShape2D") as CollisionShape2D)
	check(v.is_in_group("hazards") and is_equal_approx((hs.shape as RectangleShape2D).size.y, 32.0), "vent is a hazard, flame 2 tiles tall")
	check(v.state == FireVent.State.IDLE and not v.player_hitbox.active, "vent starts idle")
	GameState.hp = GameState.get_max_hp()
	var p2: Player = load("res://scenes/player/player.tscn").instantiate()
	p2.position = v.position
	world.add_child(p2)
	var w: Enemy = KNIGHT.instantiate() # shield must not stop hazards
	w.position = v.position + Vector2(4, 0)
	world.add_child(w)
	await wait(0.2)
	w.set_physics_process(false)
	w.aggroed = false
	hp0 = GameState.hp
	check(hp0 == GameState.get_max_hp(), "idle vent does no damage")
	await wait(2.35)
	check(v.state == FireVent.State.WARNING and v.smoke.emitting and not v.player_hitbox.active, "vent warns with smoke after 2.5 s")
	await wait(0.6)
	check(v.state == FireVent.State.FLAME and v.column.visible, "flame column after 0.6 s warning")
	await wait(0.3)
	check(GameState.hp < hp0 and p2.status.stacks_of(&"burn") >= 1, "flame hurts + burns player (hp %d->%d)" % [hp0, GameState.hp])
	check(w.hp < w.max_hp and not w.aggroed, "flame hurts enemies (even through the shield) without aggro (hp %d)" % w.hp)
	await wait(0.8)
	check(v.state == FireVent.State.IDLE and not v.player_hitbox.active, "vent back to idle after 1 s")
	if is_instance_valid(w):
		w.queue_free()
	w.queue_free()
	v.queue_free()
	world.queue_free()
	# --- generated Throne of Ash levels: vents on solid floor with 2 free tiles above
	var lv_bad := 0
	var lv_count := 0
	var knights := 0
	for s in 3:
		var rng := RandomNumberGenerator.new()
		rng.seed = 600 + s * 13
		var lvl := Level.new()
		lvl.region_id = "throne_of_ash"
		lvl.position = Vector2(0, 160000 + s * 20000)
		add_child(lvl)
		lvl.build(rng, 3, 0, false)
		await wait(0.2)
		var space := lvl.get_world_2d().direct_space_state
		for h in get_tree().get_nodes_in_group("hazards"):
			if not lvl.is_ancestor_of(h) or not h is FireVent:
				continue
			lv_count += 1
			var hp3: Vector2 = h.global_position
			if not (_solid(space, hp3 + Vector2(0, 3), lvl) and not _solid(space, hp3 + Vector2(0, -8), lvl) \
					and not _solid(space, hp3 + Vector2(0, -24), lvl)):
				lv_bad += 1
		for e in get_tree().get_nodes_in_group("enemies"):
			if lvl.is_ancestor_of(e) and e is EmberKnightEnemy:
				knights += 1
		lvl.queue_free()
		await wait(0.05)
	check(lv_count > 0 and lv_bad == 0, "generated Throne of Ash vents placed correctly (%d, %d bad)" % [lv_count, lv_bad])
	check(knights > 0, "ember knights spawn in Throne of Ash (%d)" % knights)
	# --- data
	var r := load("res://data/regions/throne_of_ash.tres") as RegionData
	check(r.enemy_weights.has("ember_knight") and r.hazards.has(VENT), "region lists ember knight + fire vent")
	check(RoomTemplate.ENEMY_SCENES.has("ember_knight"), "ENEMY_SCENES has ember_knight")
	var king: AshKing = load("res://scenes/enemies/ash_king.tscn").instantiate()
	check(king.ember_scene == KNIGHT, "Ash King phase-2 summons are Ember Knights")
	king.free()


func _solid(space: PhysicsDirectSpaceState2D, p: Vector2, lvl: Node) -> bool:
	var q := PhysicsPointQueryParameters2D.new()
	q.position = p
	q.collision_mask = 1
	for hit in space.intersect_point(q, 8):
		if lvl.is_ancestor_of(hit.get("collider")):
			return true
	return false
