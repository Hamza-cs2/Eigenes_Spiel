extends TestCase
## QA: builds many levels (incl. forced elites), lets physics settle, then checks that no enemy
## is stuck inside world tiles, outside its room, or has lost its elite aura.

const SEEDS := 10
const SETTLE := 1.0


func run() -> void:
	var stuck := 0
	var outside := 0
	var bad_auras := 0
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
				var aura := e.get_node_or_null("EliteAura") as Node2D
				if e.has_node("EliteModifier") and (aura == null or aura.global_position.distance_to(e.global_position) > 40.0):
					bad_auras += 1
				if not room_rect.grow(8).has_point(e.global_position):
					outside += 1
		if i == 0:
			await _split_next_to_wall(lvl, space)
		lvl.queue_free()
		await wait(0.05)
	GameState.force_elite = false
	check(total > 100, "QA: placement test saw %d enemies" % total)
	check(stuck == 0, "QA: no enemy stuck in walls/floor after settling (%d stuck) %s" % [stuck, examples])
	check(bad_auras == 0, "QA: every elite aura sits on its enemy (%d misplaced)" % bad_auras)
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
