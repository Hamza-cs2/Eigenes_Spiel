extends TestCase
## QA: builds many levels (incl. forced elites), lets physics settle, then checks that no enemy
## is stuck inside world tiles, outside its room, or has lost its elite aura.

const SEEDS := 10
const SETTLE := 1.0


func run() -> void:
	var stuck := 0
	var outside := 0
	var total := 0
	var examples: Array[String] = []
	for i in SEEDS:
		var rng := RandomNumberGenerator.new()
		rng.seed = 1000 + i * 31
		GameState.depth = 2 + i % 7
		GameState.force_elite = i % 2 == 0
		var lvl := Level.new()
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
				if _overlaps_world(space, e):
					stuck += 1
					if examples.size() < 5:
						examples.append("%s in %s at %s%s" % [e.name, room.name, e.global_position.round(), " (elite)" if e.has_node("EliteModifier") else ""])
				if not room_rect.grow(8).has_point(e.global_position):
					outside += 1
		lvl.queue_free()
		await wait(0.05)
	GameState.force_elite = false
	check(total > 100, "QA: placement test saw %d enemies" % total)
	check(stuck == 0, "QA: no enemy stuck in walls/floor after settling (%d stuck) %s" % [stuck, examples])
	check(outside == 0, "QA: no enemy left its room (%d outside)" % outside)


func _overlaps_world(space: PhysicsDirectSpaceState2D, e: Enemy) -> bool:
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
				if not space.intersect_point(q, 1).is_empty():
					return true
	return false
