class_name PerfCuller
extends Node
## Q3: keeps off-screen work low on iGPUs / weak CPUs (target: Intel UHD 630, Compatibility renderer).
## Added by Level as child "PerfCuller". Every Balance.perf_cull_interval seconds it compares things in
## the level against the current Camera2D view and:
##  - enemies: idle ones (no target, not aggroed, no relic, standing / flying, not a boss) far outside
##    the view (perf_enemy_margin) stop _process/_physics_process, their Animator and sprite animation.
##    Collision, hurtboxes, timers, tweens and statuses keep running, so hits / DoT still work; a hit
##    aggroes the enemy and it wakes on the next check.
##  - looping CPUParticles2D (hazards, auras; NOT one-shot "vfx" bursts) stop simulating while their
##    whole reach (emission box + travel) is outside the view.
##  - PointLight2Ds in group "light_sources" are hidden while their circle is outside the view.
## Nothing here changes gameplay inside the visible area. No camera (tests, tools) = no culling.

const ASLEEP := &"q3_asleep"
const PREV_MODE := &"q3_prev_mode"
const CULLED := &"q3_culled"
const RESCAN := 2.0

var enabled := true
## Counters of the last check (perf report / tests).
var stats := {"enemies": 0, "enemies_asleep": 0, "particles": 0, "particles_culled": 0, "lights": 0, "lights_culled": 0}

var _t := 0.0
var _level: Node
## Looping emitters found by the last scan (re-scanned every RESCAN s: hazards can appear later).
var _particles: Array[CPUParticles2D] = []
var _scan_t := 0.0


func _ready() -> void:
	name = "PerfCuller"
	_level = get_parent()
	enabled = Balance.get_default().perf_cull_enabled


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	var interval := Balance.get_default().perf_cull_interval
	_t = interval
	_scan_t -= interval
	refresh()


## World rect the camera shows, or an empty Rect2 when there is no current camera.
func view_rect() -> Rect2:
	var cam := get_viewport().get_camera_2d() if is_inside_tree() else null
	if cam == null:
		return Rect2()
	var size := get_viewport().get_visible_rect().size / cam.zoom
	return Rect2(cam.get_screen_center_position() - size * 0.5, size)


## Runs one check now (also called by tests). With culling off or no camera, wakes everything.
## `rescan` = look for new looping emitters now (otherwise every RESCAN s).
func refresh(rescan := false) -> void:
	var view := view_rect() if enabled else Rect2()
	var b := Balance.get_default()
	for k in stats:
		stats[k] = 0
	for e in get_tree().get_nodes_in_group(&"enemies"):
		if e is Enemy and _level.is_ancestor_of(e):
			stats.enemies += 1
			var sleep := view.has_area() and _can_sleep(e) \
					and not view.grow(b.perf_enemy_margin).has_point(e.global_position)
			set_enemy_asleep(e, sleep)
			if sleep:
				stats.enemies_asleep += 1
	if _scan_t <= 0.0 or rescan:
		_scan_t = RESCAN
		_particles.clear()
		for n in _level.find_children("*", "CPUParticles2D", true, false):
			var cp := n as CPUParticles2D
			if not cp.is_in_group(&"vfx") and not cp.one_shot:
				_particles.append(cp)
	for p in _particles:
		if not is_instance_valid(p) or not p.is_inside_tree():
			continue
		stats.particles += 1
		var off := view.has_area() and not view.grow(b.perf_particle_margin).intersects(particle_rect(p))
		_set_culled(p, off)
		if off:
			stats.particles_culled += 1
	for n in get_tree().get_nodes_in_group(&"light_sources"):
		var l := n as PointLight2D
		if l == null or not _level.is_ancestor_of(l):
			continue
		stats.lights += 1
		var r := DarknessTwist.light_radius(l) if l.texture else 0.0
		var off := view.has_area() and not view.grow(b.perf_light_margin + r).has_point(l.global_position)
		if off != l.has_meta(CULLED):
			l.visible = not off
			if off:
				l.set_meta(CULLED, true)
			else:
				l.remove_meta(CULLED)
		if off:
			stats.lights_culled += 1


## Idle enemies only: anything chasing, attacking, defending, stunned, falling or a boss stays awake.
func _can_sleep(e: Enemy) -> bool:
	if e.dead or e.aggroed or e.target != null or e is BossEnemy or e.stun_time > 0.0:
		return false
	if is_instance_valid(e.relic):
		return false
	if e.uses_gravity and not e.is_on_floor():
		return false
	for f in EnemyAnimator.BUSY_FLAGS:
		if e.get(f) == true:
			return false
	return true


## Pauses / resumes an enemy's own processing, its Animator and its sprite animation.
static func set_enemy_asleep(e: Enemy, asleep: bool) -> void:
	if asleep == e.has_meta(ASLEEP):
		return
	if asleep:
		e.set_meta(ASLEEP, [e.is_processing(), e.is_physics_processing()])
		e.set_process(false)
		e.set_physics_process(false)
	else:
		var prev: Array = e.get_meta(ASLEEP)
		e.remove_meta(ASLEEP)
		e.set_process(prev[0])
		e.set_physics_process(prev[1])
	for path in [^"Animator", ^"Sprite"]:
		var c := e.get_node_or_null(path)
		if c:
			_set_culled(c, asleep)


static func is_asleep(e: Node) -> bool:
	return e.has_meta(ASLEEP)


## World rect a looping emitter can draw into: emission box + how far a particle travels in its lifetime.
static func particle_rect(p: CPUParticles2D) -> Rect2:
	var ext := Vector2.ZERO
	match p.emission_shape:
		CPUParticles2D.EMISSION_SHAPE_RECTANGLE:
			ext = p.emission_rect_extents
		CPUParticles2D.EMISSION_SHAPE_SPHERE, CPUParticles2D.EMISSION_SHAPE_SPHERE_SURFACE:
			ext = Vector2.ONE * p.emission_sphere_radius
		CPUParticles2D.EMISSION_SHAPE_RING:
			ext = Vector2.ONE * p.emission_ring_radius
	var t := p.lifetime
	var travel := p.initial_velocity_max * t + p.gravity.length() * t * t * 0.5 + 8.0
	ext = (ext + Vector2.ONE * travel) * p.global_scale.abs()
	return Rect2(p.global_position - ext, ext * 2.0)


## Stops / restores a node's processing (process_mode) without touching what game code toggles.
static func _set_culled(n: Node, culled: bool) -> void:
	if culled == n.has_meta(PREV_MODE):
		return
	if culled:
		n.set_meta(PREV_MODE, n.process_mode)
		n.process_mode = Node.PROCESS_MODE_DISABLED
	else:
		n.process_mode = n.get_meta(PREV_MODE)
		n.remove_meta(PREV_MODE)
