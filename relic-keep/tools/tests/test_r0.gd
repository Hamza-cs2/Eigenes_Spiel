extends TestCase
## R0: RegionData loading, tints applied to generated levels, enemy weights.


func run() -> void:
	var all := RegionData.load_all()
	check(all.size() == 9, "9 regions load (%d)" % all.size())
	check(all.filter(func(r: RegionData) -> bool: return r.is_hard).size() == 3, "3 hard regions")
	check(RegionData.normal_regions().size() == 6, "6 normal regions")
	var keys := FileAccess.get_file_as_string("res://data/text/regions.csv")
	for r in all:
		check(keys.contains(r.name_key + ","), "csv has " + r.name_key)
	for i in 6:
		var rd := RegionData.normal_regions()[i]
		var rng := RandomNumberGenerator.new()
		rng.seed = 100 + i
		var lvl := Level.new()
		add_child(lvl)
		lvl.position = Vector2(5000, 5000)
		lvl.build(rng, 1, i, false)
		var ok: bool = lvl.region.tint == rd.tint
		var tiles: Array = []
		for c in lvl.get_children():
			if c is RoomTemplate:
				tiles.append(c.get_tiles())
		check(not tiles.is_empty() and ok and tiles.all(func(t: Node) -> bool: return t.modulate == rd.tint), "tint applied: " + rd.id)
		lvl.queue_free()
	# weights roughly respected
	var room := RoomTemplate.new()
	room.rng = RandomNumberGenerator.new()
	room.rng.seed = 7
	room.level_index = 1
	room.enemy_weights = {"walker": 9, "archer": 1}
	var n := {"walker": 0, "archer": 0}
	for i in 1000:
		n[room.pick_ground_kind()] += 1
	check(n.walker > 800 and n.archer > 50, "weights respected (%s)" % str(n))
	room.free()
