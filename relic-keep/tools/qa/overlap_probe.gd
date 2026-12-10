extends Node
## Prints overlapping room pairs (inner area, borders excluded) for a few generated levels.
func _ready() -> void:
	var total := 0
	for i in 8:
		var rng := RandomNumberGenerator.new()
		rng.seed = 1000 + i * 31
		var lvl := Level.new()
		add_child(lvl)
		lvl.build(rng, 2 + i % 7, i % 6, i % 2 == 0)
		var rects := []
		for r in lvl.rooms:
			rects.append([r.name, Rect2(r.global_position, Vector2(r.size_tiles * 16))])
		for a in rects.size():
			for b in range(a + 1, rects.size()):
				var ra: Rect2 = rects[a][1]
				var rb: Rect2 = rects[b][1]
				var inter := ra.grow(-24).intersection(rb.grow(-24))
				if inter.has_area():
					total += 1
					if total <= 6:
						print("OVERLAP seed%d %s %s  <->  %s %s  area=%s" % [i, rects[a][0], ra, rects[b][0], rb, inter.size])
		for r in lvl.rooms:
			var en: Array = r.enemies_root.get_children()
			for x in en.size():
				for y in range(x + 1, en.size()):
					if en[x].position.distance_to(en[y].position) < RoomTemplate.MIN_ENEMY_SPACING - 1:
						total += 1
						if total <= 8:
							print("CLOSE %s: %s %s / %s %s" % [r.name, en[x].name, en[x].position, en[y].name, en[y].position])
		lvl.free()
	print("OVERLAPS TOTAL ", total)
	get_tree().quit()
