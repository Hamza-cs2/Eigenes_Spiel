extends Node
## Q2 generator stress test. Builds levels for many seeds × every region (normal + hard) × loop 0/1
## (+ one boss stage per act) and checks each one:
##  - no errors are logged while building (Logger hook)
##  - START + END/BOSS rooms exist, every route option has a door, all rooms are joined
##    (every connected exit meets another room's connected exit)
##  - every exit door is reachable from the player spawn (tile walk/jump model, locked gates = walls)
##  - every key-locked room has a key; each guarded key lies in free space and is reachable
##  - collapse twist: path START -> END, rooms joined in order, no locked room on it
## Full run (slow, own scene):
##   godot --headless --path . --fixed-fps 60 res://tools/qa/gen_stress.tscn -- --seeds=200 [--from=0]
## Re-check single seeds: -- --list=15,90
## A short version runs in the normal suite (tools/tests/test_q2.gd).

## Tiles the player can rise per jump (ground jump ~60 px + air jump ~50 px + apex float).
@export var jump_tiles := 7
const TILE := 16
const AIR := 0
const SOLID := 1
const PLATFORM := 2 ## one-way platform / ledge: stand on it, pass through from below / drop through

## Problems found: Array of "case: message" strings.
var problems: Array[String] = []
var levels_built := 0
var warnings := 0
## How much was checked (so a silent pass can't hide an empty check).
var checked := {"doors": 0, "keys": 0, "key_gates": 0, "collapse_paths": 0}

var _logger: ErrorCounter


class ErrorCounter extends Logger:
	var errors: Array[String] = []
	var warnings := 0

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			warnings += 1
			return
		errors.append("%s (%s:%d %s)" % [rationale if rationale != "" else code, file.get_file(), line, function])


func _ready() -> void:
	if get_parent() != get_tree().root:
		return # used as a helper by test_q2
	var seeds := 200
	var seed_list: Array[int] = []
	var from := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seeds="): seeds = int(a.trim_prefix("--seeds="))
		if a.begins_with("--from="): from = int(a.trim_prefix("--from="))
		if a.begins_with("--list="): seed_list.assign(Array(a.trim_prefix("--list=").split(",")).map(func(x: String) -> int: return int(x)))
	var t0 := Time.get_ticks_msec()
	if seed_list.is_empty():
		await run_seeds(from, seeds, true)
	else:
		for s in seed_list:
			await run_seeds(s, 1)
	for p in problems:
		print("PROBLEM ", p)
	print("GEN STRESS DONE levels=%d problems=%d warnings=%d checked=%s time=%ds" % [levels_built, problems.size(), warnings, checked, (Time.get_ticks_msec() - t0) / 1000])
	get_tree().quit(1 if problems.size() > 0 else 0)


## All cases for seeds [from, from+count): every region at loop 0 and loop 1, plus every act's boss stage.
func run_seeds(from: int, count: int, verbose := false) -> void:
	_logger = ErrorCounter.new()
	OS.add_logger(_logger)
	var route := RouteData.get_default()
	for s in range(from, from + count):
		for loop in 2:
			for rd in RegionData.load_all():
				var act := _act_of(rd.id, s)
				var act_level := 1 if rd.is_hard or rd.id == route.first_region(act) else 1 + s % 2
				await check_case(s, loop, act, act_level, rd.id)
			for act in route.acts.size():
				var pool := route.act_route(act + 1).normal_pool
				await check_case(s, loop, act + 1, GameState.ACT_LENGTH, pool[s % pool.size()])
		if verbose and s % 10 == 9:
			print("  seed %d done, levels %d, problems %d" % [s, levels_built, problems.size()])
	OS.remove_logger(_logger)
	warnings += _logger.warnings


## Act a region is played in (regions in several acts: picked by seed).
func _act_of(id: String, s: int) -> int:
	var route := RouteData.get_default()
	var acts: Array[int] = []
	for i in route.acts.size():
		var ar := route.act_route(i + 1)
		if ar.first_region == id or ar.hard_region == id or ar.normal_pool.has(id):
			acts.append(i + 1)
	return 1 if acts.is_empty() else acts[s % acts.size()]


## Builds one level like Run._build_next_level does and checks it. Frees it afterwards.
func check_case(s: int, loop: int, act: int, act_level: int, region_id: String) -> void:
	var case := "seed %d loop %d act %d.%d %s" % [s, loop, act, act_level, region_id]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([s, loop, act, act_level, region_id])
	GameState.rng.seed = rng.seed + 1
	GameState.loop = loop
	GameState.act = act
	GameState.act_level = act_level
	GameState.depth = GameState.ACTS * GameState.ACT_LENGTH * loop + (act - 1) * GameState.ACT_LENGTH + act_level
	GameState.enter_region(region_id)
	var boss := act_level == GameState.ACT_LENGTH
	var lvl := Level.new()
	lvl.name = "StressLevel"
	lvl.region_id = region_id
	lvl.exit_options = RouteData.get_default().exit_options(act, act_level, [region_id], rng)
	var errors_before := _logger.errors.size()
	add_child(lvl)
	lvl.build(rng, GameState.depth, 0, not boss and s % 2 == 0, boss)
	await get_tree().process_frame # twists set up deferred
	await get_tree().physics_frame
	levels_built += 1
	for i in range(errors_before, _logger.errors.size()):
		_fail(case, "error: " + _logger.errors[i])
	_check_level(case, lvl, boss)
	lvl.free()
	GameState.force_elite = false
	GameState.no_health_orbs = false
	GameState.flask_disabled = false


func _fail(case: String, msg: String) -> void:
	problems.append("%s: %s" % [case, msg])


func _check_level(case: String, lvl: Level, boss: bool) -> void:
	var start: RoomTemplate = null
	var goals: Array[RoomTemplate] = []
	for r in lvl.rooms:
		if r.room_type == RoomTemplate.RoomType.START:
			start = r
		if r.room_type == (RoomTemplate.RoomType.BOSS if boss else RoomTemplate.RoomType.END):
			goals.append(r)
	if start == null or goals.is_empty():
		_fail(case, "missing START or %s room (%d rooms)" % ["BOSS" if boss else "END", lvl.rooms.size()])
		return
	var doors: Array[ExitDoor] = []
	for g in goals:
		for c in g.get_children():
			if c is ExitDoor:
				doors.append(c)
	# Every route option needs a door (fewer options than END rooms: options repeat, that's fine).
	var door_regions := doors.map(func(d: ExitDoor) -> String: return d.get_meta("region_name", ""))
	for id in lvl.exit_options:
		var rd := RegionData.by_id(id)
		if not door_regions.has(tr(rd.name_key) if rd else id):
			_fail(case, "no exit door for route option %s" % id)
	if doors.is_empty():
		_fail(case, "no exit door")

	# Room graph: every connected exit meets another room, every room joined to START.
	var openings := {} # Vector2i world tile -> Array[RoomTemplate]
	for r in lvl.rooms:
		for e in r.get_exits():
			if e.connected:
				var p: Vector2i = r.origin_tiles + e.tile_pos()
				if not openings.has(p):
					openings[p] = []
				openings[p].append(r)
	for p in openings:
		if openings[p].size() != 2:
			_fail(case, "connected exit at %s joins %d rooms" % [p, openings[p].size()])
	var seen := {start: true}
	var queue: Array[RoomTemplate] = [start]
	while not queue.is_empty():
		var cur: RoomTemplate = queue.pop_back()
		for p in openings:
			if cur in openings[p]:
				for o in openings[p]:
					if not seen.has(o):
						seen[o] = true
						queue.append(o)
	if seen.size() != lvl.rooms.size():
		_fail(case, "%d of %d rooms are not joined to the start" % [lvl.rooms.size() - seen.size(), lvl.rooms.size()])

	# Tile reachability from the spawn (locked gates count as walls).
	var grid := _Grid.new(lvl, true)
	var reach := grid.reachable(grid.cell_of(lvl.player_spawn + Vector2(0, -2)), jump_tiles)
	if reach.is_empty():
		_fail(case, "player spawn at %s is inside a wall" % lvl.player_spawn)
		return
	checked.doors += doors.size()
	for d in doors:
		var c := grid.cell_of(d.global_position + Vector2(0, -4))
		if grid.at(c) == SOLID or grid.at(c + Vector2i.DOWN) == AIR:
			_fail(case, "exit door %s in %s at %s is in a wall or floating" % [d.get_meta("region_name", "?"), d.get_parent().scene_file_path.get_file(), c])
		elif not reach.has(c):
			_fail(case, "exit door %s in %s at %s not reachable" % [d.get_meta("region_name", "?"), d.get_parent().scene_file_path.get_file(), c])
	for r in lvl.rooms:
		if r.room_type in [RoomTemplate.RoomType.SHOP, RoomTemplate.RoomType.MINIBOSS, RoomTemplate.RoomType.DEFENSE] \
				and not grid.room_reached(r, reach):
			_fail(case, "%s room %s not reachable" % [RoomTemplate.RoomType.keys()[r.room_type], r.scene_file_path.get_file()])

	# Keys: one per key gate, each in free space and reachable.
	var key_gates := 0
	for r in lvl.rooms:
		if r.gate and r.gate.lock_type == LockedGate.LockType.KEY:
			key_gates += 1
	var keys := 0
	for r in lvl.rooms:
		if not r.guarded_key:
			continue
		for k in r.get_children():
			if not (k is LootPickup and k.kind == LootPickup.Kind.KEY):
				continue
			keys += 1
			# Spawn spot (where the generator put it), not the physics position: a key magnet may pull it.
			var c := grid.cell_of(r.to_global(r.guarded_key_spot + Vector2(0, -10)))
			if grid.at(c) == SOLID:
				_fail(case, "guarded key in %s at %s is inside a wall" % [r.scene_file_path.get_file(), c])
			elif not reach.has(grid.land(c)):
				_fail(case, "guarded key in %s at %s not reachable" % [r.scene_file_path.get_file(), c])
	checked.keys += keys
	checked.key_gates += key_gates
	if keys < key_gates:
		_fail(case, "%d key gates but only %d keys" % [key_gates, keys])

	# Collapse twist path.
	var twist := lvl.get_node_or_null("Twist")
	if twist is CollapseTwist:
		var path: Array[RoomTemplate] = twist.path
		if path.size() < 2 or twist.front == null:
			_fail(case, "collapse path missing (%d rooms)" % path.size())
		else:
			checked.collapse_paths += 1
			if path[0] != start or path[-1].room_type != RoomTemplate.RoomType.END:
				_fail(case, "collapse path does not run START -> END")
			for i in range(1, path.size()):
				if not _joined(openings, path[i - 1], path[i]):
					_fail(case, "collapse path rooms %d/%d not joined" % [i - 1, i])
			for r in path:
				if r.gate:
					_fail(case, "collapse path runs through locked room %s" % r.scene_file_path.get_file())


func _joined(openings: Dictionary, a: RoomTemplate, b: RoomTemplate) -> bool:
	for p in openings:
		if a in openings[p] and b in openings[p]:
			return true
	return false


## Whole level as one tile grid: SOLID, PLATFORM (one-way/ledge) or AIR. Outside rooms = SOLID.
class _Grid:
	var origin := Vector2i.ZERO
	var size := Vector2i.ZERO
	var cells := PackedByteArray()

	func _init(lvl: Level, gates_solid: bool) -> void:
		var rect := Rect2i()
		for r in lvl.rooms:
			var rr := Rect2i(r.origin_tiles, r.size_tiles)
			rect = rr if rect.size == Vector2i.ZERO else rect.merge(rr)
		origin = rect.position
		size = rect.size
		cells.resize(size.x * size.y)
		cells.fill(SOLID)
		for r in lvl.rooms:
			var tiles := r.get_tiles()
			for y in r.size_tiles.y:
				for x in r.size_tiles.x:
					var c := Vector2i(x, y)
					var v := AIR
					if tiles.get_cell_source_id(c) != -1:
						v = PLATFORM if tiles.get_cell_atlas_coords(c).x >= 2 else SOLID
					cells[_i(r.origin_tiles + c)] = v
			# Decorators swap platform tiles for bodies (origin = top centre): gears count at home.
			for b in r.find_children("*", "StaticBody2D", true, false):
				var w := 0
				var top := Vector2.ZERO
				if b is GearPlatform:
					w = b.width_tiles
					top = b.get_parent().to_global(b.home)
				elif b is CrumblingPlatform:
					w = 1
					top = b.global_position
				for k in w:
					var c := Vector2i(floori((top.x - w * TILE / 2.0 + (k + 0.5) * TILE) / TILE), floori((top.y + 8.0) / TILE))
					if _inside(c) and cells[_i(c)] == AIR:
						cells[_i(c)] = PLATFORM
			if gates_solid and r.gate:
				var g: Rect2 = Rect2(r.gate.global_position - r.gate.gate_size / 2.0, r.gate.gate_size)
				for y in range(floori(g.position.y / TILE), ceili(g.end.y / TILE)):
					for x in range(floori(g.position.x / TILE), ceili(g.end.x / TILE)):
						if _inside(Vector2i(x, y)):
							cells[_i(Vector2i(x, y))] = SOLID

	func _i(c: Vector2i) -> int:
		return (c.y - origin.y) * size.x + (c.x - origin.x)

	func _inside(c: Vector2i) -> bool:
		return c.x >= origin.x and c.y >= origin.y and c.x < origin.x + size.x and c.y < origin.y + size.y

	func at(c: Vector2i) -> int:
		return cells[_i(c)] if _inside(c) else SOLID

	func cell_of(world: Vector2) -> Vector2i:
		return Vector2i(floori(world.x / TILE), floori(world.y / TILE))

	## Where something dropped at cell c comes to rest.
	func land(c: Vector2i) -> Vector2i:
		while at(c + Vector2i.DOWN) == AIR and _inside(c):
			c += Vector2i.DOWN
		return c

	## Cells (feet) the 1x2-tile player can reach from `from`: walk, fall, drop through platforms,
	## rise up to `jump` tiles after standing (through platforms). Returns {} if `from` is blocked.
	func reachable(from: Vector2i, jump: int) -> Dictionary:
		var out := {}
		if at(from) == SOLID:
			return out
		var best := {} # cell -> best jump budget seen
		var stack: Array = [[from, 0]]
		while not stack.is_empty():
			var st: Array = stack.pop_back()
			var c: Vector2i = st[0]
			var j: int = st[1]
			var below := at(c + Vector2i.DOWN)
			var standing := below != AIR
			if standing:
				j = jump
			if best.get(c, -1) >= j:
				continue
			best[c] = j
			out[c] = true
			for dx in [-1, 1]:
				var n := c + Vector2i(dx, 0)
				if at(n) != SOLID and at(n + Vector2i.UP) != SOLID:
					stack.append([n, j])
			if j > 0 and at(c + Vector2i(0, -2)) != SOLID:
				stack.append([c + Vector2i.UP, j - 1])
			if below != SOLID and _inside(c + Vector2i.DOWN):
				stack.append([c + Vector2i.DOWN, 0])
		return out

	func room_reached(r: RoomTemplate, reach: Dictionary) -> bool:
		for y in r.size_tiles.y:
			for x in r.size_tiles.x:
				if reach.has(r.origin_tiles + Vector2i(x, y)):
					return true
		return false
