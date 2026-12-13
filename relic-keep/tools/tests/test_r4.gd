extends TestCase
## R4: Frozen Ramparts – Frost Archer (freeze arrows, 3-arrow fan every 3rd shot), Ice floor, Ceiling icicle + placer ceiling mode.

const ICE_FLOOR := preload("res://scenes/hazards/ice_floor.tscn")
const CEIL_ICICLE := preload("res://scenes/hazards/ceiling_icicle.tscn")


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


func _projectiles(world: Node) -> Array:
	return world.get_children().filter(func(n: Node) -> bool: return n is Projectile and not n is Icicle and not n.is_queued_for_deletion())


func run() -> void:
	var world := Node2D.new()
	add_child(world)
	var base := Vector2(12000, 3000)
	_block(base + Vector2(0, 10), Vector2(1200, 20), world) # floor top = base.y
	# --- Frost Archer
	var a: FrostArcherEnemy = load("res://scenes/enemies/frost_archer.tscn").instantiate()
	a.position = base
	world.add_child(a)
	check(a is ArcherEnemy and a.max_hp == 24, "frost archer extends archer, 24 hp")
	await wait(0.1)
	a.set_physics_process(false)
	var counts: Array[int] = []
	var frozen_ok := true
	for i in 3:
		var before := _projectiles(world)
		a._release(Vector2.RIGHT)
		var new := _projectiles(world).filter(func(n: Node) -> bool: return not before.has(n))
		counts.append(new.size())
		for pr in new:
			frozen_ok = frozen_ok and pr.statuses.size() == 1 and (pr.statuses[0].status as StatusData).id == &"freeze"
		if i == 2 and new.size() == 3:
			var dirs := new.map(func(n: Projectile) -> float: return n.direction.y)
			check(dirs.min() < -0.05 and dirs.max() > 0.05, "fan arrows spread (within the archer cone) (%s)" % [dirs])
		for pr in new:
			pr.queue_free()
	check(counts == [1, 1, 3], "every 3rd shot is a 3-arrow fan (%s)" % [counts])
	check(frozen_ok, "arrows carry freeze status")
	# real hit -> freeze on player
	GameState.hp = GameState.get_max_hp()
	var p: Player = load("res://scenes/player/player.tscn").instantiate()
	p.position = base + Vector2(60, 0)
	world.add_child(p)
	await wait(0.2)
	a.muzzle.position.x = absf(a.muzzle.position.x)
	a._spawn_arrow((p.global_position + Vector2(0, -10) - a.muzzle.global_position).normalized())
	await wait(0.5)
	check(p.status.stacks_of(&"freeze") >= 1, "frost arrow freezes player (%d)" % p.status.stacks_of(&"freeze"))
	a.queue_free()
	p.queue_free()
	await wait(0.1)
	# --- Ice floor (permanent)
	var ice: IceFloor = ICE_FLOOR.instantiate()
	ice.position = base + Vector2(300, 0)
	world.add_child(ice)
	check(ice is IcePatch and ice.is_in_group("hazards") and ice.lifetime == 0.0 and ice.width_tiles == 3, "ice floor = permanent IcePatch, 3 tiles")
	check(is_equal_approx((ice.get_node("CollisionShape2D").shape as RectangleShape2D).size.x, 48.0), "ice strip 48 px wide")
	var p2: Player = load("res://scenes/player/player.tscn").instantiate()
	p2.position = ice.position + Vector2(16, 0)
	world.add_child(p2)
	await wait(0.3)
	check(p2.ice_contacts > 0, "player on ice floor -> ice_contacts")
	p2.global_position = base + Vector2(500, -1)
	await wait(0.3)
	check(p2.ice_contacts == 0, "leaving ice resets contacts")
	await wait(0.6)
	check(is_instance_valid(ice) and not ice.is_queued_for_deletion() and ice.modulate.a == 1.0, "ice floor does not melt")
	ice.queue_free()
	# --- Ceiling icicle
	var ceil_y := base.y - 64.0
	_block(Vector2(base.x + 420, ceil_y - 8), Vector2(64, 16), world)
	var ic: CeilingIcicle = CEIL_ICICLE.instantiate()
	ic.position = Vector2(base.x + 420, ceil_y)
	ic.regrow_time = 0.5
	world.add_child(ic)
	await wait(0.2)
	check(ic.is_in_group("hazards") and ic.placement == "ceiling", "icicle is a ceiling hazard")
	check(ic.state == CeilingIcicle.State.IDLE, "icicle idle while nobody is below")
	GameState.hp = GameState.get_max_hp()
	var hp0 := GameState.hp
	p2.global_position = Vector2(ic.global_position.x, base.y - 1)
	p2.velocity = Vector2.ZERO
	await wait(0.15)
	check(ic.state == CeilingIcicle.State.SHAKING, "icicle shakes when the player passes below")
	var falling := false
	for i in 30:
		await wait(0.05)
		if world.get_children().any(func(n: Node) -> bool: return n is Icicle):
			falling = true
		if GameState.hp < hp0:
			break
	check(falling, "icicle falls after the shake")
	check(GameState.hp < hp0 and p2.status.stacks_of(&"freeze") >= 1, "falling icicle hurts + freezes (hp %d->%d)" % [hp0, GameState.hp])
	await wait(1.4)
	check(ic.state == CeilingIcicle.State.IDLE and ic.sprite.visible, "icicle regrows")
	p2.queue_free()
	ic.queue_free()
	world.queue_free()
	# --- placer: ceiling mode + wide floor strips on all templates
	var bad := 0
	var ceil_placed := 0
	var ice_placed := 0
	var hz: Array[PackedScene] = [ICE_FLOOR, CEIL_ICICLE]
	for f in ResourceLoader.list_directory("res://scenes/rooms/templates/"):
		if not f.ends_with(".tscn") or f.begins_with("_"):
			continue
		var room := (load("res://scenes/rooms/templates/" + f) as PackedScene).instantiate() as RoomTemplate
		room.position = Vector2(-50000, -50000)
		add_child(room)
		var tiles := room.get_tiles()
		for seed_i in 8:
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_i
			for h in HazardPlacer.place(room, hz, rng):
				var cell := tiles.local_to_map(h.position - tiles.position + Vector2(0, -4 if h is CeilingIcicle else 4))
				if h is CeilingIcicle:
					ceil_placed += 1
					var ok := tiles.get_cell_source_id(cell) != -1
					for k in range(1, 4):
						ok = ok and tiles.get_cell_source_id(cell + Vector2i(0, k)) == -1
					for e in room.get_exits():
						if absf(h.position.x - e.position.x) < e.width_tiles * 8.0:
							ok = false
					if not ok:
						bad += 1
				elif h is IceFloor:
					ice_placed += 1
					for dx in [-1, 0, 1]:
						var c: Vector2i = cell + Vector2i(dx, 0)
						if tiles.get_cell_source_id(c) == -1 or tiles.get_cell_source_id(c + Vector2i(0, -1)) != -1:
							bad += 1
			var holder := room.get_node_or_null("Hazards")
			if holder:
				room.remove_child(holder)
				holder.free()
		room.queue_free()
	check(ceil_placed > 0 and ice_placed > 0, "placer placed icicles (%d) + ice strips (%d)" % [ceil_placed, ice_placed])
	check(bad == 0, "icicles hang under solid tiles with 3 free cells, not above exits; ice strips on 3 flat floor tiles (%d bad)" % bad)
	# --- generated Frozen Ramparts levels
	var lv_bad := 0
	var lv_count := 0
	var examples: Array[String] = []
	for s in 3:
		var rng := RandomNumberGenerator.new()
		rng.seed = 400 + s * 17
		var lvl := Level.new()
		lvl.region_id = "frozen_ramparts"
		lvl.position = Vector2(0, 140000 + s * 20000)
		add_child(lvl)
		lvl.build(rng, 3, 0, false)
		await wait(0.2)
		var space := lvl.get_world_2d().direct_space_state
		for h in get_tree().get_nodes_in_group("hazards"):
			if not lvl.is_ancestor_of(h) or not (h is IceFloor or h is CeilingIcicle):
				continue
			lv_count += 1
			var p3: Vector2 = h.global_position
			var ok := true
			if h is IceFloor:
				for dx in [-16.0, 0.0, 16.0]:
					ok = ok and _solid(space, p3 + Vector2(dx, 3), lvl) and not _solid(space, p3 + Vector2(dx, -3), lvl)
			else:
				ok = _solid(space, p3 + Vector2(0, -3), lvl)
				for k in range(1, 4):
					ok = ok and not _solid(space, p3 + Vector2(0, k * 16 - 8), lvl)
			if not ok:
				lv_bad += 1
				if examples.size() < 3:
					examples.append("%s at %s" % [h.name, p3.round()])
		lvl.queue_free()
		await wait(0.05)
	check(lv_count > 0 and lv_bad == 0, "generated Frozen Ramparts hazards placed correctly (%d, %d bad) %s" % [lv_count, lv_bad, examples])
	# --- data
	var r := load("res://data/regions/frozen_ramparts.tres") as RegionData
	check(r.enemy_weights.has("frost_archer") and r.hazards.has(ICE_FLOOR) and r.hazards.has(CEIL_ICICLE), "region lists frost archer + ice floor + icicle")
	check(RoomTemplate.ENEMY_SCENES.has("frost_archer"), "ENEMY_SCENES has frost_archer")


func _solid(space: PhysicsDirectSpaceState2D, p: Vector2, lvl: Node) -> bool:
	var q := PhysicsPointQueryParameters2D.new()
	q.position = p
	q.collision_mask = 1
	for hit in space.intersect_point(q, 8):
		if lvl.is_ancestor_of(hit.get("collider")):
			return true
	return false
