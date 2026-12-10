extends TestCase

func run() -> void:
	var n := 0
	for i in 6:
		var rng := RandomNumberGenerator.new()
		rng.seed = 1000 + i * 31
		GameState.depth = 2 + i % 7
		var lvl := Level.new()
		lvl.position = Vector2(0, 100000)
		add_child(lvl)
		lvl.build(rng, GameState.depth, i % 6, i % 2 == 0)
		await wait(1.0)
		for f in 60:
			await get_tree().physics_frame
			for room in lvl.rooms:
				for e in room.enemies_root.get_children():
					if e is Enemy and not e.dead and e.uses_gravity and not e.is_on_floor() and absf(e.velocity.y) < 5.0:
						n += 1
						var col := ""
						for k in e.get_slide_collision_count():
							var c: KinematicCollision2D = e.get_slide_collision(k)
							col += "[n=%s col=%s] " % [c.get_normal(), c.get_collider()]
						print("FLOAT %s %s in %s local=%s vel=%s wall=%s ceil=%s target=%s %s" % [e.name, e.get_script().resource_path.get_file(), room.name, (e.global_position - room.global_position).round(), e.velocity.round(), e.is_on_wall(), e.is_on_ceiling(), e.target, col])
		lvl.queue_free()
		await wait(0.05)
	print("FLOATS ", n)
