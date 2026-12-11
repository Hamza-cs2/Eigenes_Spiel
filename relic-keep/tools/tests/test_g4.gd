extends TestCase
## G4: VFX scenes (scenes/effects/) load, spawn and free themselves; key events spawn effects;
## hit-stop / shake are configurable; spawn cap works.

const DIR := "res://scenes/effects/"

var _root: Node2D


func run() -> void:
	var old_root: Node = GameState.effects_root
	_root = Node2D.new()
	_root.position = Vector2(7000, 3000)
	add_child(_root)
	GameState.effects_root = _root
	var b := Balance.get_default()

	# --- every effect scene
	var bursts: Array[BurstEffect] = []
	for f in DirAccess.get_files_at(DIR):
		if not f.ends_with(".tscn"):
			continue
		var ps := load(DIR + f) as PackedScene
		check(ps != null, "%s loads" % f)
		if ps == null:
			continue
		var n := ps.instantiate()
		var cp := n as CPUParticles2D
		check(cp != null, "%s root is CPUParticles2D" % f)
		if cp:
			check(cp.amount <= b.fx_max_particles, "%s amount %d <= cap" % [f, cp.amount])
		if n is BurstEffect:
			n.free()
			var fx := Effects.spawn_id(StringName(f.get_basename()), _root.global_position + Vector2(40, -20))
			check(fx != null and fx.is_inside_tree() and fx.emitting, "%s spawns via Effects.spawn_id" % f)
			if fx:
				bursts.append(fx)
		else:
			# looping effects (status / aura / motes) hang on a Node2D owner
			_root.add_child(n)
			n.queue_free()
	await wait(1.6)
	var alive := 0
	for fx in bursts:
		if is_instance_valid(fx):
			alive += 1
	check(alive == 0, "one-shot effects free themselves (%d still alive)" % alive)
	check(Effects.spawn_id(&"does_not_exist", Vector2.ZERO) == null, "unknown id -> null")
	for id: StringName in [&"status_pop", &"status_tick", &"skill_cast", &"elite_spawn", &"collapse_dust",
			&"hit_spark", &"parry_flash", &"flask_heal", &"enemy_death_burst"]:
		check(Effects.scene_of(id) != null, "effect id '%s' exists" % id)

	# --- spawn cap
	for i in b.fx_max_active + 20:
		Effects.spawn_id(&"hit_spark", _root.global_position)
	check(get_tree().get_node_count_in_group(&"vfx") <= b.fx_max_active, "spawn cap holds")
	await wait(0.5)

	# --- hit spark
	Effects.hit(_root.global_position, _root.global_position - Vector2(10, 0))
	check(_count(&"hit_spark") >= 1, "Effects.hit spawns hit_spark")

	# --- status apply / tick on an enemy
	var e: Enemy = load("res://scenes/enemies/walker.tscn").instantiate()
	e.position = Vector2(0, 0)
	_root.add_child(e)
	await wait(0.1)
	var burn := load("res://data/statuses/burn.tres") as StatusData
	var sc := e.get_node_or_null("StatusComponent") as StatusComponent
	if sc == null:
		sc = e.find_children("*", "StatusComponent", true, false).front() as StatusComponent
	check(sc != null, "walker has StatusComponent")
	if sc:
		sc.apply(burn, 1)
		check(_count(&"status_pop") >= 1, "status apply spawns status_pop")
		await wait(burn.tick_interval + 0.1)
		check(_count(&"status_tick") >= 1, "status tick spawns status_tick")
		sc.clear()

	# --- enemy death
	e.hp = 1
	var info := DamageInfo.new()
	info.amount = 50
	info.origin = e.global_position - Vector2(10, 0)
	e._on_hurt(info)
	await wait(0.05)
	check(_count(&"enemy_death_burst") >= 1, "enemy death spawns enemy_death_burst")

	# --- elite spawn flash (made elite before entering the tree, like the level does)
	var e2: Enemy = load("res://scenes/enemies/walker.tscn").instantiate()
	e2.position = Vector2(60, 0)
	EliteModifier.make_elite(e2, &"burning")
	_root.add_child(e2)
	await wait(0.05)
	check(_count(&"elite_spawn") >= 1, "elite spawn flash")
	check(e2.get_node_or_null("EliteAura") is CPUParticles2D, "elite aura attached to enemy")
	e2.queue_free()

	# --- player: skill cast, flask, parry
	GameState.start_new_run()
	var p: Player = load("res://scenes/player/player.tscn").instantiate()
	p.position = Vector2(200, 0)
	_root.add_child(p)
	await wait(0.2)
	GameState.equip_skill(0, ItemDB.skill_by_id("test_pulse"))
	GameState.skill_cd[0] = 0.0
	GameState.mp = 999
	check((p.get_node("SkillCaster") as SkillCaster).cast(0), "skill cast")
	check(_count(&"skill_cast") >= 1, "skill cast spawns skill_cast")
	GameState.hp = 1
	var flask := p.get_node("Flask")
	GameState.flask_charges = maxi(GameState.flask_charges, 1)
	check(flask.start_drink(), "flask drink starts")
	await wait(b.flask_drink_time + 0.1)
	check(_count(&"flask_heal") >= 1, "flask drink spawns flask_heal")
	var shield: Node = load("res://scenes/weapons/shield.tscn").instantiate()
	add_child(shield)
	var pinfo := DamageInfo.new()
	pinfo.origin = p.global_position + Vector2(20, 0)
	shield._on_parry(p, pinfo)
	check(_count(&"parry_flash") >= 1, "parry spawns parry_flash")
	shield.queue_free()
	p.queue_free()
	await wait(0.2)

	# --- collapse dust
	var room := RoomTemplate.new()
	room.size_tiles = Vector2i(20, 10)
	room.position = Vector2(400, -160)
	_root.add_child(room)
	var front: CollapseFront = load("res://scenes/level/collapse_front.tscn").instantiate()
	front.delay = 999.0
	var rooms: Array[RoomTemplate] = [room]
	front.set_path(rooms)
	_root.add_child(front)
	front.collapse_room(room)
	check(_count(&"collapse_dust") >= 1, "room collapse spawns collapse_dust")
	front.queue_free()

	# --- hit-stop config
	b.hitstop_enabled = false
	GameState.hitstop(0.1)
	check(is_equal_approx(Engine.time_scale, 1.0), "hitstop can be disabled")
	b.hitstop_enabled = true
	GameState.hitstop(5.0)
	check(Engine.time_scale < 1.0, "hitstop slows time when enabled")
	var frames := 0
	while Engine.time_scale < 1.0 and frames < 600:
		await get_tree().process_frame
		frames += 1
	# --fixed-fps 60: one frame = 1/60 s of timer time
	check(frames <= ceili(b.hitstop_max * 60.0) + 3, "hitstop capped at hitstop_max (%d frames)" % frames)
	Engine.time_scale = 1.0

	GameState.effects_root = old_root
	_root.queue_free()
	GameState.start_new_run()


func _count(id: StringName) -> int:
	var n := 0
	for c in _root.get_children():
		if c.scene_file_path == DIR + String(id) + ".tscn":
			n += 1
	return n
