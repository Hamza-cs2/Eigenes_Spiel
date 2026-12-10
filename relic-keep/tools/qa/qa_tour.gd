extends Node
## Visual QA tour (needs a display, e.g. xvfb-run):
##   xvfb-run -a godot --path . --rendering-driver opengl3 res://tools/qa/qa_tour.tscn -- --out=/tmp/qa --levels=2
## Starts real runs through main.tscn, teleports the player into rooms with enemies,
## saves screenshots and prints enemies stuck inside world tiles.

var out := "/tmp/qa"
var levels := 2


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
		if a.begins_with("--levels="): levels = int(a.trim_prefix("--levels="))
	DirAccess.make_dir_recursive_absolute(out)
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	await _wait(0.5)
	await _shot("00_menu")
	main.show_hub()
	await _wait(0.8)
	await _shot("01_hub")
	var stuck_total := 0
	for l in levels:
		GameState.depth = 1 + l * 2
		GameState.force_elite = OS.get_cmdline_user_args().has("--elites")
		main.start_run()
		await _wait(1.5)
		var lvl: Level = main.find_children("*", "Level", true, false)[0]
		var player: Node2D = get_tree().get_first_node_in_group("player")
		player.set("invincible", true)
		var n := 0
		for room in lvl.rooms:
			if room.enemies_root.get_child_count() == 0 or n >= 6:
				continue
			player.global_position = room.global_position + Vector2(room.size_tiles * 16) * Vector2(0.5, 0.3)
			await _wait(0.6)
			await _shot("L%d_%02d_%s" % [l, n, room.name])
			n += 1
		await _wait(0.5)
		var space := lvl.get_world_2d().direct_space_state
		for room in lvl.rooms:
			for e in room.enemies_root.get_children():
				if e is Enemy and not e.dead and _stuck(space, e, lvl):
					stuck_total += 1
					print("STUCK %s in %s at %s floor=%s vel=%s elite=%s" % [e.name, room.name, e.global_position.round(), e.is_on_floor(), e.velocity.round(), e.has_node("EliteModifier")])
		for pnode in lvl.find_children("*", "CPUParticles2D", true, false):
			if pnode.emitting and pnode.is_visible_in_tree():
				var q := PhysicsPointQueryParameters2D.new()
				q.position = pnode.global_position
				q.collision_mask = 1
				for hit in space.intersect_point(q, 8):
					if lvl.is_ancestor_of(hit.get("collider")):
						print("PARTICLES IN WALL %s at %s color=%s" % [lvl.get_path_to(pnode), pnode.global_position.round(), pnode.color])
						break
	GameState.force_elite = false
	var auras := 0
	for a in get_tree().root.find_children("EliteAura", "", true, false):
		auras += 1
		if a.get_parent() is Enemy and a.global_position.distance_to(a.get_parent().global_position) > 40:
			print("AURA OFF ENEMY ", a.get_path())
	print("elite auras checked: ", auras)
	print("QA TOUR DONE stuck=%d shots in %s" % [stuck_total, out])
	get_tree().quit()


func _stuck(space: PhysicsDirectSpaceState2D, e: Enemy, lvl: Node) -> bool:
	for c in e.get_children():
		if c is CollisionShape2D and not c.disabled and c.shape:
			var r: Rect2 = c.shape.get_rect().grow(-3.0)
			for p in [r.get_center(), r.end, Vector2(r.position.x, r.end.y)]:
				var q := PhysicsPointQueryParameters2D.new()
				q.position = c.global_transform * p
				q.collision_mask = 1
				for hit in space.intersect_point(q, 8):
					if lvl.is_ancestor_of(hit.get("collider")):
						return true
	return false


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
