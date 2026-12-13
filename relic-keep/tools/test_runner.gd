extends Node
## Automated smoke test. Run with:
##   godot --headless --path . --fixed-fps 60 res://tools/test_runner.tscn
## Checks every scene loads, generates lots of levels, plays a run,
## then runs every feature test in res://tools/tests/test_*.gd (one file per task).
## Only feature tests (skip the slow core test):
##   godot --headless --path . --fixed-fps 60 res://tools/test_runner.tscn -- --only=test_f3
## (--only takes a comma-separated list of file names without .gd; "core" = the built-in run test)

const TESTS_DIR := "res://tools/tests/"
## FIX3/Q0: fixed seeds + own save for the play test (see _ready).
const CORE_SEED := 20261210
## Own meta save per process (user:// is shared by all worktrees of this project).
const CORE_META := "user://test_core_meta_%d.json"

var fails := 0


func _ready() -> void:
	GameState.start_kits_enabled = false # S1: older tests expect the Rusty Sword start; test_s1 turns kits on itself
	var only := _only_filter()
	if only.is_empty() or only.has("core"):
		await _check_all_resources()
		_check_templates()
		await _check_level_generation()
		# FIX3/Q0: the play test used a random run seed, random global RNG and the shared user://meta.json
		# (written by other tests / parallel worktrees) -> isolated save + fixed seeds make it deterministic.
		var meta_path: String = MetaState.save_path
		var core_meta := CORE_META % OS.get_process_id()
		MetaState.save_path = core_meta
		DirAccess.remove_absolute(core_meta)
		MetaState.load_data()
		await _play_test()
		MetaState.save_path = meta_path
		MetaState.load_data()
		DirAccess.remove_absolute(core_meta)
	await _run_feature_tests(only)
	print("=== TEST DONE, failures: %d ===" % fails)
	get_tree().quit(1 if fails > 0 else 0)


func _only_filter() -> PackedStringArray:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			return arg.trim_prefix("--only=").split(",", false)
	return PackedStringArray()


## Runs every tools/tests/test_*.gd (a TestCase) in name order.
func _run_feature_tests(only: PackedStringArray) -> void:
	var files: Array[String] = []
	for f in DirAccess.get_files_at(TESTS_DIR):
		if f.begins_with("test_") and f.ends_with(".gd"):
			files.append(f)
	files.sort()
	for f in files:
		var test_name := f.get_basename()
		if not only.is_empty() and not only.has(test_name):
			continue
		print("--- ", test_name)
		var script: GDScript = load(TESTS_DIR + f)
		if script == null:
			check(false, "%s failed to load" % f)
			continue
		var test: TestCase = script.new()
		test.runner = self
		add_child(test)
		await test.run()
		test.queue_free()
		# Leave a clean state for the next test file.
		await wait(0.1)


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok   ", msg)
	else:
		fails += 1
		print("  FAIL ", msg)


func wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, true).timeout


func _check_all_resources() -> void:
	print("--- loading all resources")
	var bad := 0
	for path in _walk("res://"):
		if not (path.ends_with(".gd") or path.ends_with(".tscn") or path.ends_with(".tres")):
			continue
		if path.begins_with("res://tools/"):
			continue
		var res = load(path)
		if res == null:
			bad += 1
			print("  FAIL load ", path)
		elif res is PackedScene:
			var inst: Node = res.instantiate()
			if inst == null:
				bad += 1
				print("  FAIL instantiate ", path)
			else:
				inst.free()
	check(bad == 0, "all scripts/scenes/resources load")
	fails += 0


func _walk(dir: String) -> Array:
	var out := []
	for f in DirAccess.get_files_at(dir):
		out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		if not d.begins_with("."):
			out.append_array(_walk(dir.path_join(d)))
	return out


func _check_templates() -> void:
	print("--- room templates")
	var t := RoomLibrary.get_templates()
	var by_type := {}
	for m in t:
		by_type[m.type] = by_type.get(m.type, 0) + 1
	check(t.size() >= 15, "%d valid templates found (base template ignored)" % t.size())
	for type in RoomTemplate.RoomType.values():
		check(by_type.get(type, 0) > 0, "has %s rooms: %d" % [RoomTemplate.RoomType.keys()[type], by_type.get(type, 0)])


func _check_level_generation() -> void:
	print("--- level generation (40 levels)")
	var rng := RandomNumberGenerator.new()
	var overlaps := 0
	var bad_exits := 0
	var missing := 0
	var blocked_passages := 0
	var close_enemies := 0
	var room_counts := []
	var vertical := 0
	var total_loops := 0
	var two_exits := 0
	var max_w := 0
	var max_h := 0
	var long_stacks := 0
	var normal_rooms := 0
	var normal_enemies := 0
	var shops := 0
	var minibosses := 0
	for i in 40:
		rng.seed = i * 7919
		GameState.depth = 1 + i % 6
		var lvl := Level.new()
		add_child(lvl)
		lvl.build(rng, GameState.depth, i % 6, i % 2 == 0)
		room_counts.append(lvl.rooms.size())
		total_loops += lvl.loops
		if lvl.exit_markers.size() >= 2:
			two_exits += 1
		max_w = maxi(max_w, int(lvl.bounds.size.x / 16))
		max_h = maxi(max_h, int(lvl.bounds.size.y / 16))
		long_stacks += _count_long_stacks(lvl)
		for r in lvl.rooms:
			if r.room_type == RoomTemplate.RoomType.NORMAL and r.name != "Connector":
				normal_rooms += 1
				normal_enemies += r.enemies_root.get_child_count()
			if r.room_type == RoomTemplate.RoomType.SHOP:
				shops += 1
			if r.room_type == RoomTemplate.RoomType.MINIBOSS:
				minibosses += 1
		var types := lvl.rooms.map(func(r: RoomTemplate) -> int: return r.room_type)
		if not (RoomTemplate.RoomType.START in types and RoomTemplate.RoomType.END in types):
			missing += 1
		if i % 2 == 0 and not RoomTemplate.RoomType.DEFENSE in types:
			missing += 1
		for a in lvl.rooms.size():
			var ra := lvl.rooms[a]
			for b in range(a + 1, lvl.rooms.size()):
				if Rect2i(ra.origin_tiles, ra.size_tiles).intersects(Rect2i(lvl.rooms[b].origin_tiles, lvl.rooms[b].size_tiles)):
					overlaps += 1
			for ex in ra.get_exits():
				if ex.dir >= RoomExit.Dir.UP and ex.connected:
					vertical += 1
				var cells := ex.opening_cells(ra.size_tiles)
				var tiles := ra.get_tiles()
				for cell in cells:
					var atlas := tiles.get_cell_atlas_coords(cell)
					if ex.connected and atlas == Vector2i(0, 0):
						blocked_passages += 1
					if not ex.connected and atlas != Vector2i(0, 0):
						bad_exits += 1
			var enemies := ra.enemies_root.get_children()
			for x in enemies.size():
				for y in range(x + 1, enemies.size()):
					if enemies[x].position.distance_to(enemies[y].position) < RoomTemplate.MIN_ENEMY_SPACING - 1:
						close_enemies += 1
						if close_enemies <= 3:
							print("    close: %s %s %s / %s %s" % [ra.name, enemies[x].name, enemies[x].position, enemies[y].name, enemies[y].position])
		lvl.free()
		await get_tree().process_frame
	check(missing == 0, "every level has START + END (+ DEFENSE when asked)")
	check(overlaps == 0, "no rooms overlap")
	check(bad_exits == 0, "all unused exits are walled up")
	check(blocked_passages == 0, "all connected exits are open")
	check(close_enemies == 0, "no enemies spawn inside each other")
	check(vertical > 10, "levels go up and down (%d vertical connections)" % vertical)
	check(total_loops >= 20, "levels have some loops (%d loops in 40 levels)" % total_loops)
	check(two_exits >= 30, "most levels have 2 exits to different regions (%d/40)" % two_exits)
	check(long_stacks == 0, "no room stacks taller than %d rooms straight down" % Level.MAX_VERTICAL_GROUP)
	check(float(normal_enemies) / normal_rooms >= 3.0, "normal rooms have more enemies (avg %.1f)" % (float(normal_enemies) / normal_rooms))
	check(shops >= 38 and minibosses >= 38, "levels have a merchant (%d/40) and a mini boss (%d/40)" % [shops, minibosses])
	check(room_counts.min() >= 16, "levels are big (%d-%d rooms, up to %dx%d tiles)" % [room_counts.min(), room_counts.max(), max_w, max_h])


## Follows connected DOWN exits room by room and returns how many chains are longer than allowed.
func _count_long_stacks(lvl: Level) -> int:
	var below := {}
	for r in lvl.rooms:
		for ex in r.get_exits():
			if ex.connected and ex.dir == RoomExit.Dir.DOWN:
				var target := r.origin_tiles + ex.tile_pos() + Vector2i(0, 1)
				for r2 in lvl.rooms:
					if Rect2i(r2.origin_tiles, r2.size_tiles).has_point(target):
						below[r] = r2
	var bad := 0
	for r in below:
		var n := 1
		var cur = r
		while below.has(cur) and n < 10:
			cur = below[cur]
			n += 1
		if n > Level.MAX_VERTICAL_GROUP:
			bad += 1
	return bad


func _find_ledge(lvl: Level) -> Dictionary:
	for room in lvl.rooms:
		var tiles := room.get_tiles()
		for cell in tiles.get_used_cells():
			if tiles.get_cell_atlas_coords(cell) == Vector2i(3, 0):
				return {"room": room, "cell": cell}
	return {}


func _find_platform_spot(lvl: Level) -> Dictionary:
	# A platform cell with open air above and solid ground somewhere below it.
	for room in lvl.rooms:
		var tiles := room.get_tiles()
		for cell in tiles.get_used_cells():
			if tiles.get_cell_atlas_coords(cell) != Vector2i(2, 0) or cell.y < 4:
				continue
			if tiles.get_cell_source_id(cell + Vector2i(0, -1)) != -1 or tiles.get_cell_source_id(cell + Vector2i(0, -2)) != -1:
				continue
			for dy in range(1, 12):
				var below := cell + Vector2i(0, dy)
				var src := tiles.get_cell_source_id(below)
				if src != -1:
					if tiles.get_cell_atlas_coords(below) != Vector2i(2, 0) and dy >= 5:
						return {"room": room, "cell": cell, "ground": below}
					break
	return {}


func _play_test() -> void:
	print("--- play test")
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	await wait(0.2)
	GameState.fixed_seed = CORE_SEED
	seed(CORE_SEED)
	main.start_run()
	GameState.fixed_seed = 0
	# Guarded keys, checked again under "locked rooms + keys". The test teleports the player all
	# over the level (platforms, ledges, ...), so the key magnet may legitimately pick one up.
	# FIX3/Q0: hook the keys one frame after the build (they are added deferred). Hooking them
	# only after wait(0.6) missed keys the magnet took next to the spawn (PICKUP_DELAY 0.35 s).
	await get_tree().process_frame
	var guarded_keys_picked: Array[Node] = []
	for r in (main.current.level as Level).rooms:
		if r.guarded_key:
			for k in r.get_children():
				if k is LootPickup and k.kind == LootPickup.Kind.KEY:
					k.tree_exiting.connect(func() -> void: if k._collected: guarded_keys_picked.append(r))
	await wait(0.6)
	var run: Node = main.current
	var player: Player = run.player
	var lvl: Level = run.level
	check(GameState.depth == 1, "run starts on level 1 (%s)" % lvl.region.name)
	check(player.is_on_floor(), "player stands on the floor in the start room")
	check(player.camera.limit_right == int(lvl.bounds.end.x), "camera limited to the whole level")
	# Movement
	var x0 := player.global_position.x
	var right := 1 if lvl.rooms[0].get_exits()[0].dir == RoomExit.Dir.RIGHT else -1
	Input.action_press("move_right" if right == 1 else "move_left")
	await wait(0.5)
	var dust_on := player.run_dust.emitting
	Input.action_press("dash")
	await wait(0.05)
	var trail_on := player.dash_trail.emitting
	Input.action_release("dash")
	Input.action_release("move_right" if right == 1 else "move_left")
	check(absf(player.global_position.x - x0) > 30, "player moves")
	check(dust_on, "running kicks up dust particles")
	check(trail_on, "dashing leaves a particle trail")
	await wait(0.4)
	check(not player.dash_trail.emitting, "dash trail stops after the dash")

	# Enemies patrol while the player is far away
	var all_enemies: Array = get_tree().get_nodes_in_group("enemies")
	# Q3: idle enemies far off-screen sleep; turn the culler off so the patrol AI itself is checked.
	var culler := get_tree().root.find_child("PerfCuller", true, false) as PerfCuller
	check(culler != null and all_enemies.any(func(e: Node) -> bool: return PerfCuller.is_asleep(e)), "far idle enemies sleep (Q3)")
	if culler:
		culler.enabled = false
		culler.refresh()
	var far := all_enemies.filter(func(e: Enemy) -> bool:
		return e.uses_gravity and e.global_position.distance_to(player.global_position) > 400)
	var start_pos := far.map(func(e: Enemy) -> Vector2: return e.global_position)
	await wait(4.0)
	var moved := 0
	for i in far.size():
		if is_instance_valid(far[i]) and far[i].global_position.distance_to(start_pos[i]) > 8:
			moved += 1
	check(far.size() > 0 and moved >= far.size() / 2, "idle enemies patrol (%d/%d moved)" % [moved, far.size()])
	if culler:
		culler.enabled = true
	var woke := far.filter(func(e) -> bool: return is_instance_valid(e) and e.aggroed).map(func(e) -> String: return "%s d=%d" % [e.name, int(e.global_position.distance_to(player.global_position))])
	check(woke.is_empty(), "far enemies are not aggroed %s" % [woke])

	# Aggro needs closeness: put a walker next to the player
	var w: Enemy = lvl.rooms[0].spawn_enemy("walker", lvl.rooms[0].to_local(player.global_position) + Vector2(60, 0))
	await wait(0.5)
	check(w.aggroed, "enemy close to the player notices him")
	w._die()
	GameState.heal_player(999)

	# Clear normal enemies so nothing knocks the test player around (bosses stay for later).
	for e in get_tree().get_nodes_in_group("enemies"):
		if not e is BossEnemy:
			e.queue_free()
	await wait(0.1)

	# Slam: tap down in the air, falls THROUGH a platform onto solid ground
	print("--- slam + platforms")
	var spot := _find_platform_spot(lvl)
	check(not spot.is_empty(), "found a platform to test on")
	if not spot.is_empty():
		var room: RoomTemplate = spot.room
		var visited_before := room.visited
		var plat_world: Vector2 = room.to_global(Vector2(spot.cell * 16) + Vector2(8, 0))
		var ground_y: float = room.to_global(Vector2(spot.ground * 16)).y
		player.global_position = plat_world + Vector2(0, -1)
		player.velocity = Vector2.ZERO
		await wait(0.3)
		check(player.is_on_floor() and absf(player.global_position.y - plat_world.y) < 2, "player can stand on a platform")
		var slams := [0]
		player.slam_landed.connect(func() -> void: slams[0] += 1)
		# A full jump on flat ground (start room floor) can NOT slam: not high enough.
		player.global_position = lvl.player_spawn
		player.velocity = Vector2.ZERO
		await wait(0.3)
		Input.action_press("jump")
		await wait(0.3)
		var apex_height := player.height_above_ground()
		Input.action_press("move_down")
		await wait(0.04)
		Input.action_release("move_down")
		Input.action_release("jump")
		await wait(0.8)
		check(slams[0] == 0, "no slam from a full jump on flat ground (apex %.0f px < %.0f)" % [apex_height, Player.SLAM_MIN_HEIGHT])
		# Jump off a high ledge (the platform, with ground far below) and slam right at the top.
		player.global_position = plat_world + Vector2(0, -1)
		player.velocity = Vector2.ZERO
		await wait(0.3)
		Input.action_press("jump")
		await wait(0.2)
		Input.action_release("jump")
		Input.action_press("move_down")
		await wait(0.04)
		Input.action_release("move_down")
		await wait(0.8)
		check(slams[0] == 1, "jumping off a ledge and tapping down slams (height-based)")
		check(absf(player.global_position.y - ground_y) < 2, "slam went through the platform to the ground (y %.0f, ground %.0f)" % [player.global_position.y, ground_y])
		check(player.get_collision_mask_value(7), "platform collision restored after slam")
		# Tap down on the ground does nothing
		Input.action_press("move_down")
		await wait(0.04)
		Input.action_release("move_down")
		await wait(0.3)
		check(slams[0] == 1, "tap down on the ground does not slam")
		# Drop through: stand on platform, down + jump
		player.global_position = plat_world + Vector2(0, -1)
		await wait(0.3)
		Input.action_press("move_down")
		Input.action_press("jump")
		await wait(0.05)
		Input.action_release("jump")
		await wait(0.05)
		Input.action_release("move_down")
		await wait(0.8)
		check(player.global_position.y > plat_world.y + 8 and slams[0] == 1, "down + jump drops through the platform (no slam)")

	# Slam lands on ledges between stacked rooms (no falling through the whole level)
	var ledge := _find_ledge(lvl)
	check(not ledge.is_empty(), "level has ledges between stacked rooms")
	if not ledge.is_empty():
		var lroom: RoomTemplate = ledge.room
		var ledge_world: Vector2 = lroom.to_global(Vector2(ledge.cell * 16) + Vector2(8, 0))
		player.global_position = ledge_world + Vector2(0, -100)
		player.velocity = Vector2.ZERO
		await wait(0.05)
		Input.action_press("move_down")
		await wait(0.04)
		Input.action_release("move_down")
		await wait(0.6)
		check(absf(player.global_position.y - ledge_world.y) < 2, "slam stops on the ledge (y %.0f, ledge %.0f)" % [player.global_position.y, ledge_world.y])
		Input.action_press("move_down")
		Input.action_press("jump")
		await wait(0.05)
		Input.action_release("jump")
		await wait(0.05)
		Input.action_release("move_down")
		await wait(0.4)
		check(player.global_position.y > ledge_world.y + 16, "down + jump drops through the ledge")
		await wait(1.0)

	# Map screen
	var map: CanvasLayer = run.map_screen
	var visited := lvl.rooms.filter(func(r: RoomTemplate) -> bool: return r.visited).size()
	check(visited >= 2, "rooms get marked as explored (%d)" % visited)
	var ev := InputEventAction.new()
	ev.action = "map"
	ev.pressed = true
	Input.parse_input_event(ev)
	await get_tree().process_frame
	await get_tree().process_frame
	check(map.visible and get_tree().paused, "M opens the map and pauses")
	Input.parse_input_event(ev)
	await get_tree().process_frame
	await get_tree().process_frame
	check(not map.visible and not get_tree().paused, "M closes the map")

	# Combo direction
	player.facing = 1
	Input.action_press("attack")
	await wait(0.03)
	Input.action_release("attack")
	await wait(0.05)
	Input.action_press("move_left")
	Input.action_press("attack")
	await wait(0.03)
	Input.action_release("attack")
	await wait(0.35)
	Input.action_release("move_left")
	check(player.attack_pivot.scale.x == -1, "combo follows the direction keys")
	await wait(0.6)

	# Aim assist + slam damage while falling (in the start room, which has open space)
	print("--- aim assist + slam fall damage")
	var spawn := lvl.player_spawn
	var start_room: RoomTemplate = lvl.rooms[0]
	player.global_position = spawn
	player.velocity = Vector2.ZERO
	player.facing = 1
	await wait(0.4)
	var bat: Enemy = start_room.spawn_enemy("flyer", start_room.to_local(spawn + Vector2(18, -40)))
	bat.stun_time = 10.0
	bat.max_hp = 200
	bat.hp = 200
	await wait(0.35)
	var bat_hp := bat.hp
	Input.action_press("attack")
	await wait(0.03)
	Input.action_release("attack")
	await wait(0.4)
	check(bat.hp < bat_hp or bat.dead, "aim assist: swing hits an enemy slightly above (%d -> %d)" % [bat_hp, bat.hp])
	check(player.attack_pivot.position.y == 0.0, "swing aim resets afterwards")
	if not bat.dead:
		bat._die()
	await wait(0.6)
	var high_bat: Enemy = start_room.spawn_enemy("flyer", start_room.to_local(spawn + Vector2(18, -75)))
	high_bat.stun_time = 10.0
	high_bat.max_hp = 200
	high_bat.hp = 200
	await wait(0.35)
	var high_hp := high_bat.hp
	Input.action_press("attack")
	await wait(0.03)
	Input.action_release("attack")
	await wait(0.4)
	check(high_bat.hp == high_hp, "aim assist ignores enemies far above")
	high_bat._die()
	await wait(0.6)
	# Slam: enemy hangs in the air between you and the floor
	player.global_position = spawn + Vector2(0, -150)
	player.velocity = Vector2.ZERO
	var mid_bat: Enemy = start_room.spawn_enemy("flyer", start_room.to_local(spawn + Vector2(0, -75)))
	mid_bat.stun_time = 10.0
	mid_bat.max_hp = 200
	mid_bat.hp = 200
	await wait(0.05)
	var mid_hp := mid_bat.hp
	var hp_at_landing := [-1]
	var on_land := func() -> void: hp_at_landing[0] = mid_bat.hp if is_instance_valid(mid_bat) else 0
	player.slam_landed.connect(on_land)
	Input.action_press("move_down")
	await wait(0.04)
	Input.action_release("move_down")
	await wait(0.8)
	player.slam_landed.disconnect(on_land)
	check(hp_at_landing[0] != -1 and hp_at_landing[0] < mid_hp, "slam damages enemies on the way down (%d -> %d before landing)" % [mid_hp, hp_at_landing[0]])
	check(not player.slam_fall_hitbox.active, "fall hitbox off after landing")
	if is_instance_valid(mid_bat) and not mid_bat.dead:
		mid_bat._die()
	await wait(0.5)

	# ---------------- archer: normal hits don't cancel its shot
	print("--- archer")
	player.global_position = spawn
	player.velocity = Vector2.ZERO
	await wait(0.3)
	var archer: ArcherEnemy = start_room.spawn_enemy("archer", start_room.to_local(spawn + Vector2(100, -1)))
	archer.max_hp = 500
	archer.hp = 500
	await wait(0.4)
	archer.aggroed = true
	archer.attack_timer = 0.0
	await wait(0.1)
	check(archer.shooting, "archer starts a shot when you're in range")
	var light := Hitbox.new()
	light.damage = 1
	light.source = player
	archer._on_hurt(light.make_info())
	check(archer.shooting, "a normal hit doesn't cancel the archer's shot")
	var arrows_seen := [false]
	for i in 40:
		await get_tree().physics_frame
		if start_room.find_children("*", "Projectile", true, false).size() > 0:
			arrows_seen[0] = true
	check(arrows_seen[0], "archer fires the arrow")
	archer.attack_timer = 0.0
	await wait(0.1)
	light.heavy = true
	archer._on_hurt(light.make_info())
	check(not archer.shooting, "a heavy hit cancels the archer's shot")
	light.free()
	archer._die()
	GameState.heal_player(999)
	await wait(0.5)
	# Arrows must also hit in rooms that aren't at the world origin (they used to spawn offset).
	var far_room: RoomTemplate = null
	var far_spot := Vector2.ZERO
	var space := player.get_world_2d().direct_space_state
	for r in lvl.rooms:
		if r.position == Vector2.ZERO or r.room_type != RoomTemplate.RoomType.NORMAL or r.name == "Connector":
			continue
		for m in r.get_markers("EnemySpawns"):
			if m is EnemySpawn and m.kind == EnemySpawn.Kind.GROUND:
				var g := r.to_global(m.position)
				var ok := true
				for dx in [0.0, 70.0]:
					var q := PhysicsRayQueryParameters2D.create(g + Vector2(dx, -8), g + Vector2(dx, 24), 1 | 64 | 128)
					if space.intersect_ray(q).is_empty():
						ok = false
				var los := PhysicsRayQueryParameters2D.create(g + Vector2(0, -12), g + Vector2(70, -12), 1)
				if ok and space.intersect_ray(los).is_empty():
					far_room = r
					far_spot = g
					break
		if far_room:
			break
	check(far_room != null, "found a spot for the archer away from the world origin")
	if far_room:
		for e in far_room.enemies_root.get_children():
			e.queue_free()
		player.global_position = far_spot + Vector2(70, -2)
		player.velocity = Vector2.ZERO
		await wait(0.3)
		var far_archer: ArcherEnemy = far_room.spawn_enemy("archer", far_room.to_local(far_spot + Vector2(0, -2)))
		await wait(0.3)
		far_archer.aggroed = true
		far_archer.attack_timer = 0.0
		player.invincible_timer.stop()
		var hp_before := GameState.hp
		await wait(2.0)
		check(GameState.hp < hp_before, "archer arrows hit you in any room (%d -> %d, room at %s)" % [hp_before, GameState.hp, far_room.position])
		check(far_archer.sprite.self_modulate == Color.WHITE or far_archer.shooting, "archer glow resets after a shot")
		far_archer._die()
		GameState.heal_player(999)
		player.global_position = spawn
		player.velocity = Vector2.ZERO
		await wait(0.5)

	# ---------------- heavy attack (RMB) + hit particles
	print("--- heavy attack + particles")
	player.global_position = spawn
	player.velocity = Vector2.ZERO
	player.facing = 1
	GameState.heal_player(999)
	await wait(0.4)
	var brute: Enemy = start_room.spawn_enemy("brute", start_room.to_local(spawn + Vector2(26, -1)))
	brute.max_hp = 500
	brute.hp = 500
	brute.attack_timer = 99.0
	await wait(0.4)
	check(not brute.interruptible, "brute normally can't be interrupted")
	var brute_hp := brute.hp
	Input.action_press("heavy_attack")
	await wait(0.05)
	Input.action_release("heavy_attack")
	check(player.heavy_attacking and player.heavy_charge.emitting, "right mouse starts a heavy attack (charge particles)")
	await wait(0.4)
	var heavy_dmg := brute_hp - brute.hp
	var min_heavy := roundi(GameState.get_stat("damage") * Player.HEAVY_DAMAGE_MULT * GameState.get_stat("heavy_damage"))
	check(heavy_dmg >= min_heavy, "heavy attack hits hard (%d dmg, light hit = %d)" % [heavy_dmg, roundi(GameState.get_stat("damage"))])
	check(brute.stun_time > 0.0, "heavy attack staggers an uninterruptible brute")
	var sparks := lvl.get_children().filter(func(n: Node) -> bool: return n is BurstEffect)
	check(sparks.size() >= 1, "hit spawns particle effects (%d)" % sparks.size())
	await wait(0.6)
	check(not player.heavy_attacking, "heavy attack finishes")
	brute._die()
	await wait(0.05)
	check(lvl.get_children().any(func(n: Node) -> bool: return n is BurstEffect and n.name.begins_with("EnemyDeathBurst")),
			"enemy death spawns a burst")
	await wait(1.0)
	check(lvl.get_children().filter(func(n: Node) -> bool: return n is BurstEffect).is_empty(), "one-shot effects free themselves")
	GameState.heal_player(999)

	# ---------------- scroll of power -> choose 1 of 3 upgrades
	print("--- upgrade scroll")
	var scroll_count := 0
	for r in lvl.rooms:
		scroll_count += r.get_children().filter(func(n: Node) -> bool: return n is UpgradeScroll).size()
	check(scroll_count >= 2, "level has scrolls of power (%d)" % scroll_count)
	check(get_tree().get_nodes_in_group("upgrade_scrolls").size() == scroll_count, "scrolls are in group upgrade_scrolls (map shows them)")
	var rarity_seen := [0, 0, 0]
	var distinct_ok := true
	for i in 300:
		var opts3 := GameState.roll_upgrade_options(3)
		if opts3.size() != 3 or opts3[0] == opts3[1] or opts3[1] == opts3[2] or opts3[0] == opts3[2]:
			distinct_ok = false
		for o in opts3:
			rarity_seen[o.rarity] += 1
	check(distinct_ok, "upgrade choice always offers 3 different upgrades")
	check(rarity_seen[0] > rarity_seen[1] and rarity_seen[1] > rarity_seen[2] and rarity_seen[2] > 0,
			"upgrade rarities are weighted (common %d, rare %d, legendary %d)" % rarity_seen)
	for r in lvl.rooms:
		for n in r.get_children():
			if n is UpgradeScroll:
				n.queue_free() # so the test player doesn't trigger the menu by accident later
	player.global_position = spawn
	player.velocity = Vector2.ZERO
	await wait(0.3)
	var scroll: UpgradeScroll = load("res://scenes/items/upgrade_scroll.tscn").instantiate()
	scroll.position = start_room.to_local(spawn)
	start_room.add_child(scroll)
	await wait(0.2)
	var menu: CanvasLayer = run.get_node("UpgradeChoice")
	check(menu.visible and get_tree().paused, "touching a scroll pauses and opens the upgrade choice")
	check(lvl.get_children().any(func(n: Node) -> bool: return n is BurstEffect and n.name.begins_with("ScrollBurst")), "scroll pickup bursts")
	var opts: Array = menu.options_box.get_children()
	check(opts.size() == 3, "3 upgrade options offered: %s" % ", ".join(opts.map(func(o: Button) -> String: return o.text)))
	var hp_max_before := GameState.get_max_hp()
	opts[0].pressed.emit()
	await wait(0.1)
	check(not menu.visible and not get_tree().paused and GameState.upgrade_count == 1, "picking one applies it and resumes (%s)" % str(GameState.upgrades))

	# ---------------- relics: 3 + backpack
	print("--- relic slots")
	GameState.items.clear()
	GameState.backpack = null
	for i in 3:
		check(GameState.add_item(ItemDB.relics[i]), "relic %d equipped" % (i + 1))
	check(GameState.add_item(ItemDB.relics[3]) and GameState.backpack == ItemDB.relics[3], "4th relic goes to the backpack")
	check(not GameState.add_item(ItemDB.relics[4]) and GameState.items.size() == 3, "5th relic refused (full)")
	GameState.swap_backpack(0)
	check(GameState.items[0] == ItemDB.relics[3] and GameState.backpack == ItemDB.relics[0], "backpack swap works")
	var dropped := GameState.remove_item(-1)
	check(dropped == ItemDB.relics[0] and GameState.backpack == null, "dropping the backpack relic works")
	GameState.items.clear()
	GameState.items_changed.emit()

	print("--- inventory (I), take / hold-to-sell / swap")
	var inv: CanvasLayer = run.get_node("InventoryScreen")
	var inv_ev := InputEventAction.new()
	inv_ev.action = "inventory"
	inv_ev.pressed = true
	Input.parse_input_event(inv_ev)
	await get_tree().process_frame
	await get_tree().process_frame
	check(inv.visible and get_tree().paused, "I opens the inventory and pauses")
	Input.parse_input_event(inv_ev)
	await get_tree().process_frame
	await get_tree().process_frame
	check(not inv.visible and not get_tree().paused, "I closes the inventory")
	Input.parse_input_event(inv_ev)
	await get_tree().process_frame
	var esc := InputEventAction.new()
	esc.action = "pause"
	esc.pressed = true
	Input.parse_input_event(esc)
	await get_tree().process_frame
	await get_tree().process_frame
	check(not inv.visible and not get_tree().paused and not run.pause_menu.visible, "Esc closes the inventory (without opening the pause menu)")

	player.global_position = spawn
	player.velocity = Vector2.ZERO
	await wait(0.3)
	var pickup_scene: PackedScene = load("res://scenes/items/item_pickup.tscn")
	# Tap E = take
	var tap_pick: ItemPickup = pickup_scene.instantiate()
	tap_pick.item = ItemDB.relics[0]
	tap_pick.position = start_room.to_local(spawn)
	start_room.add_child(tap_pick)
	await wait(0.2)
	Input.action_press("interact")
	await wait(0.05)
	Input.action_release("interact")
	await wait(0.1)
	check(GameState.items.size() == 1 and not is_instance_valid(tap_pick), "tapping E takes the relic")
	# Hold E = sell
	var sell_pick: ItemPickup = pickup_scene.instantiate()
	sell_pick.item = ItemDB.relics[1]
	sell_pick.position = start_room.to_local(spawn)
	start_room.add_child(sell_pick)
	await wait(0.2)
	var value := GameState.sell_value(sell_pick.item)
	var coins_before_sell := GameState.coins
	Input.action_press("interact")
	await wait(0.9)
	Input.action_release("interact")
	check(not is_instance_valid(sell_pick) and GameState.items.size() == 1, "holding E sells the relic instead of taking it")
	check(lvl.get_children().any(func(n: Node) -> bool: return n is BurstEffect and n.name.begins_with("GoldBurst")), "selling bursts into gold")
	await wait(2.0)
	check(GameState.coins - coins_before_sell == value, "sold for %d coins (they fly to you)" % value)
	# Full slots: tap E opens the swap chooser
	for i in range(1, 3):
		GameState.add_item(ItemDB.relics[i])
	GameState.add_item(ItemDB.relics[3])
	check(not GameState.can_take_item(), "relics + backpack full")
	var swap_pick: ItemPickup = pickup_scene.instantiate()
	var new_relic: ItemData = ItemDB.relics[4]
	swap_pick.item = new_relic
	swap_pick.position = start_room.to_local(spawn)
	start_room.add_child(swap_pick)
	await wait(0.2)
	Input.action_press("interact")
	await wait(0.05)
	Input.action_release("interact")
	await wait(0.1)
	check(inv.visible and get_tree().paused and inv.panel.is_swapping(), "tapping E with full slots opens the swap chooser")
	var replace_buttons: Array = inv.panel.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Replace")
	check(replace_buttons.size() == 4, "every relic + backpack can be replaced (%d)" % replace_buttons.size())
	var old_first: ItemData = GameState.items[0]
	replace_buttons[0].pressed.emit()
	await wait(0.1)
	check(GameState.items[0] == new_relic and not inv.visible and not get_tree().paused, "swap equips the new relic and closes")
	check(is_instance_valid(swap_pick) and swap_pick.item == old_first, "the replaced relic stays on the ground")
	swap_pick.queue_free()
	GameState.items.clear()
	GameState.backpack = null
	GameState.items_changed.emit()

	# ---------------- coins, shop, locked rooms, mini boss (level 1)
	print("--- coins")
	GameState.heal_player(999)
	player.global_position = spawn
	player.velocity = Vector2.ZERO
	await wait(0.3)
	var coins0 := GameState.coins
	var victim: Enemy = start_room.spawn_enemy("brute", start_room.to_local(spawn + Vector2(40, -1)))
	await wait(0.4)
	var death_pos := victim.global_position
	victim._die()
	# Coins bounce up to ~40 px sideways; stand where the brute died so every coin lands inside
	# the magnet range (from 40 px away a coin flying the other way could land out of reach).
	await wait(0.1)
	player.global_position = death_pos + Vector2(0, -1)
	player.velocity = Vector2.ZERO
	await wait(2.0)
	for _i in 20: # FIX3/Q0: grace period instead of failing on a slow last coin
		if GameState.coins > coins0:
			break
		await wait(0.05)
	check(GameState.coins > coins0, "killing an enemy drops coins that fly to you (%d -> %d)" % [coins0, GameState.coins])

	print("--- shop")
	var shop: ShopRoom = null
	for r in lvl.rooms:
		if r is ShopRoom:
			shop = r
	check(shop != null, "level has a merchant")
	if shop:
		var peds := shop.get_children().filter(func(n: Node) -> bool: return n is ShopPedestal)
		check(peds.size() == 3, "merchant sells 3 things")
		# FIX3: pedestals may sell only weapons/skills (W7) -> prefer a relic, else a skill, else a weapon.
		var ped: ShopPedestal = peds[0]
		for pref in [ItemData, SkillData]:
			var hit := peds.filter(func(pp: ShopPedestal) -> bool: return is_instance_of(pp.offer, pref))
			if not hit.is_empty():
				ped = hit[0]
				break
		GameState.coins = 0
		check(not ped.buy() and not ped.sold, "can't buy without coins")
		GameState.add_coins(ped.price + 5)
		var items_before := GameState.items.size()
		var bought_ok := ped.buy() and ped.sold and GameState.coins == 5
		var given: bool = GameState.items.size() == items_before + 1 if ped.offer is ItemData \
				else (GameState.main_hand == ped.offer or GameState.off_hand == ped.offer or GameState.skills.has(ped.offer))
		check(bought_ok and given, "buying works: %s given, %d coins paid" % [ped.offer.resource_path.get_file(), ped.price])

	print("--- locked rooms + keys")
	var gate_count := 0
	var guarded := 0
	for i in 30:
		var test_lvl := Level.new()
		add_child(test_lvl)
		var test_rng := RandomNumberGenerator.new()
		test_rng.seed = 900 + i
		test_lvl.build(test_rng, 2, 1, false)
		var key_gates := 0
		for r in test_lvl.rooms:
			if r.vault and r.gate:
				gate_count += 1
				if r.gate.lock_type == LockedGate.LockType.KEY:
					key_gates += 1
			if r.guarded_key:
				guarded += 1
		if guarded < key_gates:
			fails += 1
			print("  FAIL level %d: %d key gates but %d guarded keys" % [i, key_gates, guarded])
		test_lvl.free()
		guarded = 0
	check(gate_count >= 30, "levels have locked treasure rooms (%d in 30 levels)" % gate_count)
	var gate_room: RoomTemplate = null
	for r in lvl.rooms:
		if r.vault and is_instance_valid(r.gate):
			gate_room = r
	if gate_room:
		var g := gate_room.gate
		GameState.keys = 0
		GameState.coins = 0
		check(not g.try_open(), "locked gate stays shut without a key / coins")
		GameState.add_key()
		GameState.add_coins(999)
		check(g.try_open(), "gate opens with a key / coins (%s)" % LockedGate.LockType.keys()[g.lock_type])
		await wait(0.6)
		check(not is_instance_valid(g), "gate is gone")
	var key_room: RoomTemplate = null
	for r in lvl.rooms:
		if r.guarded_key:
			key_room = r
	if key_room:
		await wait(0.2)
		var keys_in_room := key_room.get_children().filter(func(n: Node) -> bool: return n is LootPickup and n.kind == LootPickup.Kind.KEY)
		var picked := guarded_keys_picked.has(key_room)
		check(keys_in_room.size() + int(picked) == 1, "guarded key lies in its room (%d there, picked up by the test player: %s)" % [keys_in_room.size(), picked])

	print("--- mini boss")
	var arena: BossArena = null
	for r in lvl.rooms:
		if r is BossArena and r.room_type == RoomTemplate.RoomType.MINIBOSS:
			arena = r
	check(arena != null, "level has a mini boss arena")
	if arena:
		GameState.heal_player(999)
		player.global_position = arena.to_global(Vector2(arena.size_tiles.x * 8, (arena.size_tiles.y - 2) * 16 - 1))
		player.velocity = Vector2.ZERO
		await wait(0.5)
		# FIX3: the boss wakes up only after the intro camera pan.
		for _i in 40:
			if arena.boss.active:
				break
			await wait(0.05)
		check(arena.started and arena.boss.active, "walking in starts the fight (%s)" % arena.boss.boss_title)
		check(run.hud.boss_panel.visible, "boss health bar shown")
		var sealed_mb := arena.get_exits().filter(func(e: RoomExit) -> bool: return e.connected).all(func(e: RoomExit) -> bool:
			return arena.get_tiles().get_cell_atlas_coords(e.opening_cells(arena.size_tiles)[0]) == Vector2i(0, 0))
		check(sealed_mb, "arena doors close")
		var hp0 := GameState.hp
		await wait(5.0)
		check(GameState.hp < hp0, "mini boss attacks the player (%d -> %d)" % [hp0, GameState.hp])
		GameState.heal_player(999)
		var keys0 := GameState.keys
		var boss_pos := arena.boss.global_position
		arena.boss._die()
		await wait(0.8)
		player.global_position = boss_pos + Vector2(0, -2)
		await wait(1.2)
		check(arena.finished and not run.hud.boss_panel.visible, "mini boss defeated, bar hidden")
		var reopened_mb := arena.get_exits().filter(func(e: RoomExit) -> bool: return e.connected).all(func(e: RoomExit) -> bool:
			return arena.get_tiles().get_cell_atlas_coords(e.opening_cells(arena.size_tiles)[0]) != Vector2i(0, 0))
		check(reopened_mb, "arena doors open after the fight")
		check(arena.get_children().any(func(n: Node) -> bool: return n is ItemPickup), "mini boss drops an item")
		check(GameState.keys > keys0, "mini boss drops a key (collected)")

	# Level exit -> next region (the only teleport)
	print("--- next level (with relic room)")
	GameState.levels_since_defense = 5
	run._go_to_next_level()
	await wait(1.2)
	check(GameState.depth == 2 and run.level != lvl, "level exit loads level 2 (%s)" % run.level.region.name)
	check(player.is_on_floor(), "player placed in the new start room")
	lvl = run.level
	var droom: DefenseRoom = null
	for r in lvl.rooms:
		if r is DefenseRoom:
			droom = r
	check(droom != null, "level 2 has a relic room (forced)")
	if droom:
		var relic := droom.relic
		check(relic.item.rarity == ItemData.Rarity.LEGENDARY, "relic holds legendary: %s" % relic.item.item_name)
		# Stand on the platform above the relic, out of the enemies' way.
		player.global_position = droom.to_global(droom.get_node("RelicSpawn").position + Vector2(0, -97))
		relic._started = true
		relic.hurtbox.invincible = false
		relic.activated.emit()
		await wait(0.2)
		var sealed := droom.get_exits().filter(func(e: RoomExit) -> bool: return e.connected).all(func(e: RoomExit) -> bool:
			return droom.get_tiles().get_cell_atlas_coords(e.opening_cells(droom.size_tiles)[0]) == Vector2i(0, 0))
		check(sealed, "doors seal during the defense")
		await wait(9.0)
		check(droom.wave >= 1 and relic.durability < relic.max_durability, "waves attack the relic (%d/%d)" % [relic.durability, relic.max_durability])
		var guard := 0
		while not droom.finished and guard < 60:
			guard += 1
			for e in droom.enemies_root.get_children():
				if e is Enemy and not e.dead:
					e._die()
			await wait(1.0)
		check(droom.finished, "all %d waves done" % droom.total_waves)
		var reopened := droom.get_exits().filter(func(e: RoomExit) -> bool: return e.connected).all(func(e: RoomExit) -> bool:
			return droom.get_tiles().get_cell_atlas_coords(e.opening_cells(droom.size_tiles)[0]) != Vector2i(0, 0))
		check(reopened, "doors open again after the defense")
		check(GameState.defenses_won + GameState.defenses_lost == 1, "defense result tracked")

	# ---------------- boss stage (level 3)
	print("--- boss stage")
	GameState.hp = 10
	run._go_to_next_level()
	await wait(1.2)
	lvl = run.level
	check(GameState.depth == 3 and lvl.boss_stage, "level 3 is a boss stage")
	check(GameState.hp == GameState.get_max_hp(), "healed before the boss")
	var types := lvl.rooms.map(func(r: RoomTemplate) -> int: return r.room_type)
	check(RoomTemplate.RoomType.SHOP in types and RoomTemplate.RoomType.BOSS in types and lvl.rooms.size() == 5,
			"boss stage = start, 2 rooms, merchant, boss arena")
	var boss_arena: BossArena = lvl.rooms.filter(func(r: RoomTemplate) -> bool: return r.room_type == RoomTemplate.RoomType.BOSS)[0]
	check(boss_arena.exit_door.locked, "exit is sealed until the boss dies")
	player.global_position = boss_arena.to_global(Vector2(10 * 16, (boss_arena.size_tiles.y - 2) * 16 - 1))
	player.velocity = Vector2.ZERO
	await wait(0.4)
	var keeper: BossEnemy = boss_arena.boss
	for _i in 40: # FIX3: active after the intro pan
		if keeper.active:
			break
		await wait(0.05)
	check(boss_arena.started and keeper.active, "boss fight starts: %s (%d HP)" % [keeper.boss_title, keeper.max_hp])
	# Run every attack once to make sure none of them breaks.
	for atk in ["slash", "charge", "slam", "volley"]:
		GameState.heal_player(999)
		player.invincible_timer.stop()
		keeper.busy = false
		keeper._pause = 99.0
		keeper.call("_attack_" + atk)
		var frames := 0
		while keeper.busy and frames < 240:
			await get_tree().physics_frame
			frames += 1
		keeper._pause = 99.0
		check(not keeper.busy and not keeper.dead, "boss attack '%s' runs and finishes (%.1fs)" % [atk, frames / 60.0])
		if atk == "volley":
			check(not keeper.heavy_staggers, "heavy attacks don't stagger bosses")
		await wait(0.3)
	keeper.hp = keeper.max_hp / 3
	keeper._pause = 0.0
	keeper.busy = false
	keeper._ai(0.016)
	check(keeper.phase == 2, "boss enters phase 2 below half HP")
	keeper.busy = false
	keeper._attack_summon()
	await wait(1.2)
	var helpers := boss_arena.enemies_root.get_children().filter(func(e: Node) -> bool: return e is Enemy and e != keeper and not e.dead)
	check(helpers.size() >= 2, "boss summons helpers (%d)" % helpers.size())
	keeper._die()
	await wait(1.5)
	check(boss_arena.finished and not boss_arena.exit_door.locked, "boss defeated, exit opens")
	check(boss_arena.enemies_root.get_children().filter(func(e: Node) -> bool: return e is Enemy and not e.dead).is_empty(), "helpers die with the boss")
	check(boss_arena.get_children().any(func(n: Node) -> bool: return n is ItemPickup and n.item.rarity == ItemData.Rarity.LEGENDARY), "boss drops a legendary item")

	# Permadeath
	print("--- death")
	var depth := GameState.depth
	var hb := Hitbox.new()
	hb.damage = 9999
	player.invincible_timer.stop()
	player.is_dashing = false
	player.is_slamming = false
	player._on_hurt(hb.make_info())
	hb.free()
	check(player.dead, "player died")
	await wait(2.5)
	check(main.current.name == "GameOver", "game over screen shown")
	check(not GameState.run_active and GameState.last_run.get("depth") == depth, "run ended at level %d" % depth)
	main.show_hub()
	await wait(0.2)
	check(main.current is Hub, "new run from game over goes to the hub")
	main.start_run()
	await wait(0.5)
	check(GameState.depth == 1 and GameState.items.is_empty() and GameState.hp == GameState.get_max_hp() and GameState.coins == 0 and GameState.keys == 0,
			"new run starts fresh: no items, coins or keys (permadeath)")
