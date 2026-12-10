extends TestCase
## QA: builds many levels (incl. forced elites), lets physics settle, then checks that no enemy
## is stuck inside world tiles, outside its room, or has lost its elite aura.

const SEEDS := 10
const SETTLE := 1.0
## "Floating" must hold for this many physics frames in a row: the apex of a knockback hop
## (enemy hit by a spike trap / pendulum) has vel.y ~ 0 for one frame, a stuck enemy stays.
const FLOAT_FRAMES := 4


func run() -> void:
	var stuck := 0
	var outside := 0
	var bad_auras := 0
	var buried := 0
	var floating := 0
	var float_examples: Array[String] = []
	var hazards := 0
	var hazard_examples: Array[String] = []
	var total := 0
	var examples: Array[String] = []
	for i in SEEDS:
		var rng := RandomNumberGenerator.new()
		rng.seed = 1000 + i * 31
		GameState.depth = 2 + i % 7
		GameState.force_elite = i % 2 == 0
		var lvl := Level.new()
		lvl.position = Vector2(0, 100000) # away from levels other tests left in the tree
		add_child(lvl)
		lvl.build(rng, GameState.depth, i % 6, i % 2 == 0)
		await wait(SETTLE)
		var float_count := {}
		for k in FLOAT_FRAMES:
			await get_tree().physics_frame
			for room in lvl.rooms:
				for e in room.enemies_root.get_children():
					if e is Enemy and not e.dead and e.uses_gravity and not e.is_on_floor() and absf(e.velocity.y) < 5.0:
						float_count[e] = float_count.get(e, 0) + 1
		var space := lvl.get_world_2d().direct_space_state
		for room in lvl.rooms:
			var room_rect := Rect2(room.global_position, Vector2(room.size_tiles * 16))
			for e in room.enemies_root.get_children():
				if not e is Enemy or e.dead:
					continue
				total += 1
				if _overlaps_world(space, e, lvl):
					stuck += 1
					if examples.size() < 5:
						examples.append("%s in %s at %s%s vel=%s floor=%s proc=%s" % [e.name, room.name, e.global_position.round(), " (elite)" if e.has_node("EliteModifier") else "", e.velocity.round(), e.is_on_floor(), e.can_process()])
				if float_count.get(e, 0) >= FLOAT_FRAMES:
					floating += 1
					if float_examples.size() < 4:
						float_examples.append("%s in %s at %s vel=%s" % [e.name, room.name, e.global_position.round(), e.velocity.round()])
				var aura := e.get_node_or_null("EliteAura") as Node2D
				if e.has_node("EliteModifier") and (aura == null or aura.global_position.distance_to(e.global_position) > 40.0):
					bad_auras += 1
				if not lvl.rooms.any(func(r: RoomTemplate) -> bool: return Rect2(r.global_position, Vector2(r.size_tiles * 16)).grow(8).has_point(e.global_position)):
					outside += 1
		# Floor hazards (spike traps, poison pools): origin = floor surface -> solid just below, air just above.
		for h in get_tree().get_nodes_in_group("hazards"):
			if not lvl.is_ancestor_of(h) or not (h is Node2D) or not _is_floor_hazard(h):
				continue
			hazards += 1
			var p: Vector2 = (h as Node2D).global_position
			var home := h.get_parent().get_parent() as RoomTemplate # Room/Hazards/<hazard>
			var inside := home != null and home.get_rect_px().grow(-32).has_point(lvl.to_local(p + Vector2(0, -8)))
			if not inside or _solid(space, p + Vector2(0, -3), lvl) or not _solid(space, p + Vector2(0, 3), lvl):
				buried += 1
				if hazard_examples.size() < 4:
					hazard_examples.append("%s at %s inside=%s above=%s below=%s" % [h.name, p.round(), inside, _what(space, p + Vector2(0, -3), lvl), _what(space, p + Vector2(0, 3), lvl)])
		if i == 0:
			await _split_next_to_wall(lvl, space)
		lvl.queue_free()
		await wait(0.05)
	GameState.force_elite = false
	check(total > 100, "QA: placement test saw %d enemies" % total)
	check(stuck == 0, "QA: no enemy stuck in walls/floor after settling (%d stuck) %s" % [stuck, examples])
	check(bad_auras == 0, "QA: every elite aura sits on its enemy (%d misplaced)" % bad_auras)
	check(floating == 0, "QA: no ground enemy hangs in the air (%d floating) %s" % [floating, float_examples])
	check(buried == 0, "QA: %d floor hazards sit on the floor surface (%d buried/floating) %s" % [hazards, buried, hazard_examples])
	check(outside == 0, "QA: no enemy left its room (%d outside)" % outside)


## Kills splitting elites pressed against walls: their children must not spawn inside the wall.
func _split_next_to_wall(lvl: Level, space: PhysicsDirectSpaceState2D) -> void:
	var tested := 0
	var stuck := 0
	for room in lvl.rooms:
		for e in room.enemies_root.get_children():
			if tested >= 6 or not e is Enemy or e.dead or not e.uses_gravity:
				continue
			e.global_position.x = room.global_position.x + 32 + 5 # 2-tile wall + 5 px
			e.force_update_transform()
			EliteModifier.make_elite(e, &"splitting")
			var before := room.enemies_root.get_child_count()
			e.apply_status_damage(e.hp, Color.WHITE)
			await wait(0.6)
			for c in room.enemies_root.get_children().slice(before):
				if c is Enemy and _overlaps_world(space, c, lvl):
					stuck += 1
			tested += 1
	check(tested > 0 and stuck == 0, "QA: splitting elites next to a wall spawn walkers outside the wall (%d stuck of %d splits)" % [stuck, tested])


func _overlaps_world(space: PhysicsDirectSpaceState2D, e: Enemy, lvl: Node) -> bool:
	# Probe points 3 px inside the body's collision rect: resting on a floor doesn't count,
	# being sunk into a floor/wall does.
	for c in e.get_children():
		if c is CollisionShape2D and not c.disabled and c.shape:
			var r: Rect2 = c.shape.get_rect().grow(-3.0)
			for p in [r.get_center(), r.position, r.end, Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y)]:
				var q := PhysicsPointQueryParameters2D.new()
				q.position = c.global_transform * p
				q.collision_mask = 1 # World
				q.exclude = [e.get_rid()]
				# Only this level's tiles count (other levels may still exist in the test tree).
				for hit in space.intersect_point(q, 8):
					if lvl.is_ancestor_of(hit.get("collider")):
						return true
	return false


func _is_floor_hazard(h: Node) -> bool:
	var path: String = h.get_script().resource_path if h.get_script() else ""
	return path.ends_with("spike_trap.gd") or path.ends_with("poison_pool.gd")


func _solid(space: PhysicsDirectSpaceState2D, p: Vector2, lvl: Node) -> bool:
	var q := PhysicsPointQueryParameters2D.new()
	q.position = p
	q.collision_mask = 1
	for hit in space.intersect_point(q, 8):
		if lvl.is_ancestor_of(hit.get("collider")):
			return true
	return false


func _what(space: PhysicsDirectSpaceState2D, p: Vector2, lvl: Node) -> String:
	var q := PhysicsPointQueryParameters2D.new()
	q.position = p
	q.collision_mask = 1
	for hit in space.intersect_point(q, 8):
		var c: Node = hit.get("collider")
		if lvl.is_ancestor_of(c):
			return str(lvl.get_path_to(c))
	return "-"
