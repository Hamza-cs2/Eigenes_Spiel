extends TestCase
## R5: Clock Tower – Clockwork Sentry (stationary burst turret), gear platforms (+ decorator), pendulum.

const SENTRY := preload("res://scenes/enemies/clockwork_sentry.tscn")
const GEAR := preload("res://scenes/hazards/gear_platform.tscn")
const PENDULUM := preload("res://scenes/hazards/pendulum.tscn")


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


func _bolts(world: Node, owner_e: Node) -> Array:
	return world.get_children().filter(func(n: Node) -> bool: return n is Projectile and n.source == owner_e and not n.is_queued_for_deletion())


func _hit(e: Enemy, amount: int, heavy: bool) -> void:
	var info := DamageInfo.new()
	info.amount = amount
	info.is_heavy = heavy
	info.origin = e.global_position + Vector2(-10, 0)
	e.hurtbox.hurt.emit(info)


func run() -> void:
	var world := Node2D.new()
	add_child(world)
	var base := Vector2(15000, 4000)
	_block(base + Vector2(0, 10), Vector2(1400, 20), world) # floor top = base.y
	GameState.hp = GameState.get_max_hp()
	# --- Clockwork Sentry
	var s: ClockworkSentryEnemy = SENTRY.instantiate()
	s.position = base
	s.coin_drop = Vector2i.ZERO
	s.key_drop_chance = 0.0
	s.health_orb_chance = 0.0
	world.add_child(s)
	check(s is Enemy and s.max_hp == 30 and is_equal_approx(s.attack_cooldown, 2.5), "sentry: Enemy, 30 hp, 2.5 s burst")
	var p: Player = load("res://scenes/player/player.tscn").instantiate()
	p.position = base + Vector2(-110, 0)
	world.add_child(p)
	s.attack_timer = 1.6
	await wait(1.3)
	check(s.aggroed, "sentry notices the player in sight")
	check(cos(s.head.rotation) < -0.8, "head turns toward the player on the left (%.2f rad)" % s.head.rotation)
	check(absf(s.global_position.x - base.x) < 1.0, "sentry does not move")
	var burst_times: Array[float] = []
	s.burst_started.connect(func() -> void: burst_times.append(Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)))
	var counts: Array[int] = []
	var seen := {}
	var telegraphed := false
	for i in 80: # 4 s
		await wait(0.05)
		if s.state == ClockworkSentryEnemy.State.TELEGRAPH and s.sprite.self_modulate != Color.WHITE:
			telegraphed = true
		for b in _bolts(world, s):
			seen[b.get_instance_id()] = b.global_position.x < s.global_position.x or b.direction.x < 0.0
	check(telegraphed, "burst is telegraphed (glow)")
	check(burst_times.size() >= 2 and absf(burst_times[1] - burst_times[0] - 2.5) < 0.15,
			"bursts every 2.5 s (%s)" % [burst_times])
	check(seen.size() >= 3 and seen.size() % 3 == 0 and not seen.values().has(false),
			"3-bolt bursts toward the player (%d bolts)" % seen.size())
	check(GameState.hp < GameState.get_max_hp(), "bolts hurt the player")
	# light hit: no interrupt; heavy hit: stun 1.5 s
	s.attack_timer = 0.0
	await wait(0.1)
	check(s.state == ClockworkSentryEnemy.State.TELEGRAPH, "sentry starts a new burst")
	_hit(s, 1, false)
	check(s.state == ClockworkSentryEnemy.State.TELEGRAPH and s.stun_time == 0.0, "light hit does not interrupt")
	_hit(s, 1, true)
	check(s.state == ClockworkSentryEnemy.State.IDLE and is_equal_approx(s.stun_time, 1.5), "heavy hit cancels + stuns 1.5 s")
	var n0 := _bolts(world, s).size()
	await wait(1.2)
	check(_bolts(world, s).size() <= n0 and s.stun_time > 0.0, "stunned sentry does not fire")
	_hit(s, 999, false)
	check(s.dead, "sentry dies")
	p.queue_free()
	await wait(0.3)
	# --- Gear platform
	var g: GearPlatform = GEAR.instantiate()
	g.position = base + Vector2(300, -48)
	g.width_tiles = 3
	g.travel = Vector2(64, 0)
	g.end_pause = 0.0
	world.add_child(g)
	check(g.collision_layer == 64 and g.is_in_group("hazards") and is_equal_approx((g.shape.shape as RectangleShape2D).size.x, 48.0), "gear platform: layer 7, 3 tiles wide")
	var p2: Player = load("res://scenes/player/player.tscn").instantiate()
	p2.position = g.position + Vector2(0, -12)
	world.add_child(p2)
	await wait(0.3)
	check(p2.is_on_floor() and absf(p2.global_position.y - g.global_position.y) < 2.0, "player stands on the gear platform")
	var x0 := p2.global_position.x
	await wait(1.0)
	check(g.position.x > base.x + 320 and p2.global_position.x - x0 > 20.0 and p2.is_on_floor(), "platform moves and carries the player (%.1f px)" % (p2.global_position.x - x0))
	await wait(2.4)
	check(g.progress < 1.0 and g._dir < 0.0, "platform travels back")
	p2.queue_free()
	g.queue_free()
	# --- Pendulum
	var ceil_y := base.y - 48.0
	_block(Vector2(base.x + 600, ceil_y - 8), Vector2(160, 16), world)
	var pe: Pendulum = PENDULUM.instantiate()
	pe.position = Vector2(base.x + 600, ceil_y)
	world.add_child(pe)
	var ticks := [0]
	pe.ticked.connect(func() -> void: ticks[0] += 1)
	check(pe.placement == "ceiling" and pe.is_in_group("hazards"), "pendulum is a ceiling hazard")
	check(load("res://data/audio/sound_bank.json") != null and FileAccess.get_file_as_string("res://data/audio/sound_bank.json").contains("\"clock_tick\""), "clock_tick registered in the sound bank")
	GameState.hp = GameState.get_max_hp()
	var hp0 := GameState.hp
	var p3: Player = load("res://scenes/player/player.tscn").instantiate()
	p3.position = Vector2(pe.position.x - 8, base.y)
	world.add_child(p3)
	var swung := 0.0
	for i in 60:
		await wait(0.05)
		swung = maxf(swung, absf(pe.angle))
		p3.global_position = Vector2(pe.position.x - 8, base.y)
		p3.velocity = Vector2.ZERO
	check(swung > deg_to_rad(30.0), "pendulum swings (%.0f deg)" % rad_to_deg(swung))
	check(ticks[0] >= 2, "tick telegraph at each end of the swing (%d)" % ticks[0])
	check(GameState.hp < hp0, "blade hurts the player")
	p3.queue_free()
	await wait(0.1)
	var w: Enemy = load("res://scenes/enemies/walker.tscn").instantiate()
	w.position = Vector2(pe.position.x + 8, base.y)
	w.coin_drop = Vector2i.ZERO
	w.health_orb_chance = 0.0
	w.key_drop_chance = 0.0
	w.max_hp = 999
	world.add_child(w)
	for i in 60:
		await wait(0.05)
		w.global_position = Vector2(pe.position.x + 8, base.y)
	check(w.hp < w.max_hp and not w.aggroed, "blade hurts enemies without aggroing them (hp %d, aggro %s)" % [w.hp, w.aggroed])
	w.queue_free()
	pe.queue_free()
	world.queue_free()
	await wait(0.1)
	# --- decorator on templates: ~25% of runs, free path, away from exits
	var rooms_checked := 0
	var bad := 0
	var placed := 0
	var ratio_ok := true
	for f in ResourceLoader.list_directory("res://scenes/rooms/templates/"):
		if not f.ends_with(".tscn") or f.begins_with("_"):
			continue
		var room := (load("res://scenes/rooms/templates/" + f) as PackedScene).instantiate() as RoomTemplate
		room.position = Vector2(-60000, -60000)
		add_child(room)
		var t := room.get_tiles()
		var runs := GearDecorator.platform_runs(t).size()
		var before := t.get_used_cells().filter(func(c: Vector2i) -> bool: return t.get_cell_atlas_coords(c).x == 2).size()
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var gears := GearDecorator.replace_in_room(room, 0.25, rng)
		rooms_checked += 1
		placed += gears.size()
		if gears.size() > roundi(runs * 0.25):
			ratio_ok = false
		var removed := 0
		for gp in gears:
			removed += gp.width_tiles
			var d := absf(gp.travel.x) + absf(gp.travel.y)
			if d < 48.0 or d > 80.0 or (gp.travel.x != 0.0 and gp.travel.y != 0.0):
				bad += 1
			# swept area (each step) has no tiles
			for k in range(0, int(d / 16.0) + 1):
				var at := gp.position + gp.travel.normalized() * 16.0 * k
				for dx in gp.width_tiles:
					var cpos := at + Vector2((dx - (gp.width_tiles - 1) * 0.5) * 16.0, 8)
					if t.get_cell_source_id(t.local_to_map(cpos - t.position)) != -1:
						bad += 1
			for e in room.get_exits():
				if absf(gp.position.x - e.position.x) < 16 and absf(gp.position.y - e.position.y) < 16:
					bad += 1
		var after := t.get_used_cells().filter(func(c: Vector2i) -> bool: return t.get_cell_atlas_coords(c).x == 2).size()
		if after != before - removed:
			bad += 1
		room.queue_free()
	check(rooms_checked > 3 and placed > 0, "gear decorator placed %d platforms in %d templates" % [placed, rooms_checked])
	check(ratio_ok, "decorator replaces at most ~25%% of runs")
	check(bad == 0, "gear tracks are free of tiles, 3-5 tiles, axis-aligned, platform tiles removed (%d bad)" % bad)
	await wait(0.05)
	# --- generated Clock Tower levels: gears + pendulums placed correctly, exits reachable rule
	var lv_gears := 0
	var lv_pend := 0
	var lv_bad := 0
	var examples: Array[String] = []
	for sd in 3:
		var rng := RandomNumberGenerator.new()
		rng.seed = 500 + sd * 13
		var lvl := Level.new()
		lvl.region_id = "clock_tower"
		lvl.position = Vector2(0, 220000 + sd * 20000)
		add_child(lvl)
		lvl.build(rng, 4, 0, false)
		await wait(0.2)
		var space := lvl.get_world_2d().direct_space_state
		for h in get_tree().get_nodes_in_group("hazards"):
			if not lvl.is_ancestor_of(h):
				continue
			if h is GearPlatform:
				lv_gears += 1
				var home: Vector2 = h.get_parent().to_global(h.home)
				var ok := true
				for k in 9:
					var at: Vector2 = home + h.travel * (k / 8.0)
					for xo in [-(h.width_tiles * 8.0 - 2.0), 0.0, h.width_tiles * 8.0 - 2.0]:
						ok = ok and not _solid(space, at + Vector2(xo, 3), lvl) and not _solid(space, at + Vector2(xo, -20), lvl)
				if not ok:
					lv_bad += 1
					if examples.size() < 3:
						examples.append("gear at %s travel %s" % [home.round(), h.travel])
			elif h is Pendulum:
				lv_pend += 1
				var pp: Vector2 = h.global_position
				if not _solid(space, pp + Vector2(0, -3), lvl) or _solid(space, pp + Vector2(0, 24), lvl):
					lv_bad += 1
					if examples.size() < 3:
						examples.append("pendulum at %s" % pp.round())
		lvl.queue_free()
		await wait(0.05)
	check(lv_gears > 0 and lv_pend > 0 and lv_bad == 0, "generated Clock Tower: %d gears, %d pendulums, %d bad %s" % [lv_gears, lv_pend, lv_bad, examples])
	# --- data
	var r := RegionData.by_id("clock_tower")
	check(r.enemy_weights.has("clockwork_sentry") and r.hazards.has(PENDULUM) and r.decorator_script == GearDecorator,
			"clock_tower lists sentry, pendulum, gear decorator")
	check(RoomTemplate.ENEMY_SCENES.has("clockwork_sentry"), "ENEMY_SCENES has clockwork_sentry")


func _solid(space: PhysicsDirectSpaceState2D, p: Vector2, lvl: Node) -> bool:
	var q := PhysicsPointQueryParameters2D.new()
	q.position = p
	q.collision_mask = 1
	for hit in space.intersect_point(q, 8):
		if lvl.is_ancestor_of(hit.get("collider")):
			return true
	return false
