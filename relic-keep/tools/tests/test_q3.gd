extends TestCase
## Q3: PerfCuller (idle off-screen enemies sleep, looping emitters / lights culled), Catacombs background unlit.

const ORIGIN := Vector2(7000, 4000)


func run() -> void:
	var b := Balance.get_default()
	check(b.perf_enemy_margin > 130.0 + 32.0, "enemy margin bigger than the default aggro range")
	var level := Node2D.new()
	level.position = ORIGIN
	add_child(level)
	var floor_body := StaticBody2D.new()
	floor_body.collision_layer = 1
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(4000, 32)
	shape.shape = rect
	floor_body.position = Vector2(0, 16)
	floor_body.add_child(shape)
	level.add_child(floor_body)
	var cam := Camera2D.new()
	level.add_child(cam)
	cam.make_current()

	var near: Enemy = load("res://scenes/enemies/walker.tscn").instantiate()
	near.position = Vector2(100, -2)
	level.add_child(near)
	var far: Enemy = load("res://scenes/enemies/walker.tscn").instantiate()
	far.position = Vector2(1400, -2)
	level.add_child(far)
	var hot: Enemy = load("res://scenes/enemies/walker.tscn").instantiate()
	hot.position = Vector2(-1400, -2)
	level.add_child(hot)
	# looping emitter far away + near, one-shot burst far away, a light far away
	var em_far := CPUParticles2D.new()
	em_far.position = Vector2(0, -1500)
	level.add_child(em_far)
	var em_near := CPUParticles2D.new()
	em_near.position = Vector2(60, -20)
	level.add_child(em_near)
	var burst := CPUParticles2D.new()
	burst.one_shot = true
	burst.position = Vector2(0, 1500)
	level.add_child(burst)
	var light := DarknessTwist.make_light(90.0)
	light.add_to_group("light_sources")
	light.position = Vector2(-900, -400)
	level.add_child(light)

	var culler := PerfCuller.new()
	level.add_child(culler)
	culler.enabled = true
	await wait(0.6) # enemies land
	hot.aggroed = true
	culler.refresh(true)
	check(culler.view_rect().has_point(ORIGIN), "view rect follows the camera")
	check(not PerfCuller.is_asleep(near) and near.is_physics_processing(), "on-screen enemy awake")
	check(PerfCuller.is_asleep(far) and not far.is_physics_processing(), "idle off-screen enemy asleep")
	check(far.get_node("Animator").process_mode == Node.PROCESS_MODE_DISABLED \
			and far.get_node("Sprite").process_mode == Node.PROCESS_MODE_DISABLED, "its animator + sprite paused")
	check(far.hurtbox.can_process() and far.can_process(),
			"sleeping enemy can still be hit")
	check(not PerfCuller.is_asleep(hot), "aggroed off-screen enemy stays awake")
	check(em_far.process_mode == Node.PROCESS_MODE_DISABLED and em_near.process_mode != Node.PROCESS_MODE_DISABLED,
			"far looping emitter paused, near one runs")
	check(burst.process_mode != Node.PROCESS_MODE_DISABLED, "one-shot bursts untouched")
	check(not light.visible and culler.stats.lights_culled == 1, "off-screen light hidden")
	var far_pos := far.global_position
	await wait(0.3)
	check(far.global_position == far_pos, "asleep enemy does not move")

	# a hit aggroes -> wakes on the next check
	far.aggroed = true
	culler.refresh()
	check(not PerfCuller.is_asleep(far) and far.is_physics_processing(), "aggroed enemy wakes")
	check(far.get_node("Animator").process_mode == Node.PROCESS_MODE_INHERIT, "animator restored")
	far.aggroed = false
	far.target = null
	# camera moves over -> everything there wakes / shows
	culler.refresh()
	check(PerfCuller.is_asleep(far), "idle again -> asleep")
	cam.global_position = far.global_position
	light.position = far.position + Vector2(0, -40)
	em_far.position = far.position + Vector2(0, -40)
	await get_tree().process_frame
	culler.refresh()
	check(not PerfCuller.is_asleep(far) and light.visible and em_far.process_mode == Node.PROCESS_MODE_INHERIT,
			"camera nearby wakes enemy, light, emitter")
	check(PerfCuller.is_asleep(near), "now the first enemy is off-screen and asleep")
	# disabled -> nothing culled
	culler.enabled = false
	culler.refresh()
	check(not PerfCuller.is_asleep(near) and near.is_physics_processing() and em_far.process_mode == Node.PROCESS_MODE_INHERIT,
			"culling off wakes everything")
	# rect of a wide emitter reaches far
	var wide := CPUParticles2D.new()
	wide.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	wide.emission_rect_extents = Vector2(300, 10)
	add_child(wide)
	check(PerfCuller.particle_rect(wide).size.x >= 600.0, "emitter reach includes its emission box")
	wide.queue_free()
	level.queue_free()

	# Catacombs: background ignores lights, the rest is still lit
	var lvl := Node2D.new()
	lvl.position = ORIGIN
	add_child(lvl)
	var bg := Node2D.new()
	bg.name = "Background"
	var bgs := Sprite2D.new()
	bg.add_child(bgs)
	lvl.add_child(bg)
	var twist := DarknessTwist.new()
	lvl.add_child(twist)
	twist.setup(lvl)
	check(bgs.light_mask == 0 and bg.light_mask == 0, "catacombs background unlit (perf_light_background off)")
	await get_tree().process_frame
	lvl.queue_free()
	await get_tree().process_frame
