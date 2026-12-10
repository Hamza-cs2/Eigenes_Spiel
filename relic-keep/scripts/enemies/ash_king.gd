class_name AshKing
extends BossEnemy
## B5: Act 3 final boss. Attacks via _extra_options: "sword_combo", "fire_pillars", "dive".
## B6: phase 2 (<= phase2_ratio, 60%): roar, summons Ember walkers, "burning_floor" (alternating floor sections),
## "summon_embers". Phase 3 (<= phase3_ratio, 25%): roar, faster, arena edges burn forever, "fire_wave"
## (low sweeping wall of fire: jump or dash through). Phase changes: invulnerable roar + screen shake.
## Death: slow-mo + ember bursts, then the normal death (the arena drops shards + legendary).

@export var fire_pillar_scene: PackedScene
@export var dive_shadow_scene: PackedScene
@export var pillar_count := Vector2i(4, 6)
@export var arena_half_width := 150.0
@export var combo_swings := 3
@export var lunge_speed := 320.0
@export var dive_height := 320.0
@export var dive_follow_time := 1.0

@export_group("Phases (B6)")
@export_range(0.0, 1.0) var phase3_ratio := 0.25
## Invulnerable roar on each phase change.
@export var roar_time := 1.0
@export var roar_shake := 8.0
## Attack speed factor in phase 3 (phase 2 = 0.7, lower = faster).
@export var phase3_speed := 0.55
@export var phase3_move_mult := 1.2
@export_group("Burning floor (B6)")
@export var floor_fire_scene: PackedScene
## Arena floor is split into this many sections; every other one burns, then the others.
@export var floor_sections := 6
@export var edge_fire_width := 32.0
@export_group("Fire wave (B6)")
@export var fire_wave_scene: PackedScene
@export var wave_speed := 150.0
@export_group("Embers (B6)")
## Summoned helper (placeholder: walker tinted orange, burning hits) until an Ember Knight exists.
@export var ember_scene: PackedScene
@export var ember_count := 2
@export var ember_tint := Color(1.8, 0.75, 0.35)
@export var ember_spread := 70.0
@export_group("Death (B6)")
@export var death_burst_scene: PackedScene
@export_range(0.05, 1.0) var death_slowmo_scale := 0.3
## Real-time seconds of the slow-mo death sequence.
@export var death_slowmo_time := 1.4
@export var death_pulses := 4

var _home_x := 0.0
var _ground_y := 0.0
## Measured arena floor span (world x), lazily by raycast; Vector2.ZERO = not measured yet.
var _span := Vector2.ZERO
var _floor_parity := 0
var invulnerable := false
var dying := false
var _roar_id := 0
var _slowmo := false
var _spawned: Array[Node] = []


func _ready() -> void:
	super()
	boss_title = tr("BOSS_ASH_KING")
	_home_x = global_position.x
	_ground_y = global_position.y + 1.0


## Fight start: the arena is final now (level placed, doors sealed) -> remember home + floor, re-measure later.
func activate() -> void:
	super()
	_home_x = global_position.x
	_ground_y = global_position.y + (0.0 if is_on_floor() else 1.0)
	_span = Vector2.ZERO


func _exit_tree() -> void:
	if _slowmo:
		Engine.time_scale = 1.0
		_slowmo = false


func _extra_options(_dist: float) -> Array[String]:
	var o: Array[String] = ["fire_pillars", "dive"]
	if _dist < slash_range * 1.6:
		o.append_array(["sword_combo", "sword_combo"])
	if phase >= 2:
		o.append_array(["fire_pillars", "burning_floor", "burning_floor"])
		if embers_alive() == 0:
			o.append("summon_embers")
	if phase >= 3:
		o.append_array(["fire_wave", "fire_wave"])
	return o


# ---------------------------------------------------------------- phases

func _ai(delta: float) -> void:
	if dying:
		velocity.x = 0.0
		return
	if is_on_floor():
		_ground_y = global_position.y
	if phase == 2 and hp <= max_hp * phase3_ratio:
		_enter_phase3()
	super(delta)


func _enter_phase2() -> void:
	super()
	_roar()
	summon_embers()


func _enter_phase3() -> void:
	phase = 3
	move_speed *= phase3_move_mult
	sprite.self_modulate = Color(1.9, 0.6, 0.35)
	_roar()
	ignite_edges()


func _speed() -> float:
	return phase3_speed if phase >= 3 else super()


func _next_pause() -> float:
	return attack_pause * (0.45 if phase >= 3 else (0.6 if phase == 2 else 1.0))


## Phase change: cancels the current attack, invulnerable for roar_time, screen shake.
func _roar() -> void:
	_atk_id += 1
	var id := _atk_id
	_roar_id = id
	busy = true
	invulnerable = true
	melee_hitbox.set_active(false)
	body_hitbox.set_active(false)
	slash.visible = false
	velocity.x = 0.0
	var player := target as Player
	if player == null:
		player = get_tree().get_first_node_in_group("player") as Player
	if player:
		player.shake(roar_shake)
	var tw := create_tween().set_loops(4)
	tw.tween_property(sprite, "modulate", Color(2.6, 1.2, 0.5), roar_time / 8.0)
	tw.tween_property(sprite, "modulate", Color.WHITE, roar_time / 8.0)
	await get_tree().create_timer(roar_time, false).timeout
	tw.kill()
	if _roar_id == id:
		invulnerable = dying
		sprite.modulate = Color.WHITE
	if dead or dying or id != _atk_id:
		return
	_finish_attack(id)


func _on_hurt(info: DamageInfo) -> void:
	if invulnerable or dying:
		return
	super(info)


func apply_status_damage(amount: int, tint: Color) -> void:
	if invulnerable or dying:
		return
	super(amount, tint)


# ---------------------------------------------------------------- arena helpers

## World x range of the arena floor (raycast to the walls once; fallback: home ± arena_half_width).
func arena_span() -> Vector2:
	if _span != Vector2.ZERO:
		return _span
	var left := _home_x - arena_half_width
	var right := _home_x + arena_half_width
	if is_inside_tree():
		var space := get_world_2d().direct_space_state
		var from := Vector2(_home_x, _ground_y - 10.0)
		for side in [-1, 1]:
			var q := PhysicsRayQueryParameters2D.create(from, from + Vector2(side * 1200.0, 0), 1)
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				if side < 0:
					left = hit.position.x + 4.0
				else:
					right = hit.position.x - 4.0
	_span = Vector2(left, right)
	return _span


func _track(n: Node) -> void:
	_spawned = _spawned.filter(func(x: Node) -> bool: return is_instance_valid(x))
	_spawned.append(n)


func _spawn_floor_fire(x: float, width: float, burn_time: float) -> FloorFire:
	var f: FloorFire = floor_fire_scene.instantiate()
	f.width = width
	if burn_time != 0.0:
		f.burn_time = burn_time
	f.position = get_parent().to_local(Vector2(x, _ground_y))
	get_parent().add_child(f)
	_track(f)
	return f


## Ignites every other floor section (parity 0 or 1). Returns the new FloorFires.
func ignite_floor(parity: int) -> Array[FloorFire]:
	var res: Array[FloorFire] = []
	if floor_fire_scene == null:
		return res
	var span := arena_span()
	var w := (span.y - span.x) / floor_sections
	for i in floor_sections:
		if i % 2 == parity:
			res.append(_spawn_floor_fire(span.x + w * (i + 0.5), w - 4.0, 0.0))
	return res


## Phase 3: both arena edges burn until the boss dies.
func ignite_edges() -> Array[FloorFire]:
	var res: Array[FloorFire] = []
	if floor_fire_scene == null:
		return res
	var span := arena_span()
	for x in [span.x + edge_fire_width / 2.0, span.y - edge_fire_width / 2.0]:
		res.append(_spawn_floor_fire(x, edge_fire_width, -1.0))
	return res


## Sweeping wave from the arena edge farther from the player across the whole floor.
func spawn_fire_wave() -> FireWave:
	if fire_wave_scene == null:
		return null
	var span := arena_span()
	var px: float = target.global_position.x if target else _home_x
	var from_left := absf(px - span.x) > absf(px - span.y)
	var start_x := span.x + 8.0 if from_left else span.y - 8.0
	var wave: FireWave = fire_wave_scene.instantiate()
	wave.launch(1 if from_left else -1, wave_speed, span.y - span.x - 16.0)
	wave.source = self
	wave.position = get_parent().to_local(Vector2(start_x, _ground_y))
	get_parent().add_child(wave)
	_track(wave)
	return wave


func embers_alive() -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group("ember_summons"):
		if e is Enemy and not e.dead and e.get_parent() == get_parent():
			n += 1
	return n


## Calls in ember_count tinted helpers next to the boss (inside the arena). Returns them.
func summon_embers() -> Array[Enemy]:
	var res: Array[Enemy] = []
	if ember_scene == null:
		return res
	var span := arena_span()
	for i in ember_count:
		var x := clampf(global_position.x + (i * 2 - 1) * ember_spread, span.x + 16.0, span.y - 16.0)
		var e: Enemy = ember_scene.instantiate()
		e.setup(GameState.enemy_hp_mult(), GameState.enemy_damage_mult())
		e.position = get_parent().to_local(Vector2(x, _ground_y - 2.0))
		e.add_to_group("ember_summons")
		get_parent().add_child(e)
		e.sprite.self_modulate = ember_tint
		e.aggroed = true
		e.coin_drop = Vector2i.ZERO
		e.key_drop_chance = 0.0
		var hb := e.get_node_or_null("AttackPivot/Hitbox") as Hitbox
		if hb and not &"burn" in hb.statuses:
			hb.statuses.append(&"burn")
		if death_burst_scene:
			Effects.spawn(death_burst_scene, e.global_position + Vector2(0, -10), false, Color(1, 1, 1, 0.6))
		res.append(e)
	return res


# ---------------------------------------------------------------- B6 attacks

func _attack_burning_floor() -> void:
	busy = true
	_atk_id += 1
	var id := _atk_id
	velocity.x = 0.0
	await _windup(0.4 * _speed(), Color(2.6, 1.0, 0.2))
	if dead or dying or id != _atk_id:
		return
	_floor_parity = 1 - _floor_parity
	var first := ignite_floor(_floor_parity)
	var wait := first[0].burn_time if not first.is_empty() else 1.0
	await get_tree().create_timer(wait, false).timeout # second half telegraphs while the first burns
	if dead or dying or id != _atk_id:
		return
	ignite_floor(1 - _floor_parity)
	await get_tree().create_timer(0.6 * _speed(), false).timeout
	_finish_attack(id)


func _attack_summon_embers() -> void:
	busy = true
	_atk_id += 1
	var id := _atk_id
	velocity.x = 0.0
	await _windup(0.5, Color(2.2, 0.9, 0.3))
	if dead or dying or id != _atk_id:
		return
	summon_embers()
	await get_tree().create_timer(0.4, false).timeout
	_finish_attack(id)


func _attack_fire_wave() -> void:
	busy = true
	_atk_id += 1
	var id := _atk_id
	velocity.x = 0.0
	await _windup(0.5 * _speed(), Color(2.8, 1.4, 0.3))
	if dead or dying or id != _atk_id:
		return
	spawn_fire_wave()
	var player := target as Player
	if player:
		player.shake(3.0)
	await get_tree().create_timer(0.9 * _speed(), false).timeout
	_finish_attack(id)


# ---------------------------------------------------------------- death

func _die() -> void:
	if dying or dead:
		return
	dying = true
	invulnerable = true
	_atk_id += 1
	busy = true
	melee_hitbox.set_active(false)
	body_hitbox.set_active(false)
	slash.visible = false
	velocity = Vector2.ZERO
	for n in _spawned:
		if is_instance_valid(n):
			n.queue_free()
	_spawned.clear()
	_death_sequence()


## Slow-mo + ember bursts, then the real death (Enemy._die -> died -> arena drops loot).
func _death_sequence() -> void:
	_slowmo = true
	Engine.time_scale = death_slowmo_scale
	var player := get_tree().get_first_node_in_group("player") as Player
	var step := death_slowmo_time / maxi(death_pulses, 1)
	for i in death_pulses:
		if player and is_instance_valid(player):
			player.shake(4.0 + i * 2.0)
		if death_burst_scene:
			Effects.spawn(death_burst_scene, global_position + Vector2(randf_range(-22, 22), randf_range(-56, -8)), false, Color(1, 1, 1, 0.7))
		sprite.modulate = Color(3, 1.6, 0.6)
		create_tween().tween_property(sprite, "modulate", Color.WHITE, step * death_slowmo_scale * 0.8)
		await get_tree().create_timer(step, true, false, true).timeout # real time
		if not is_inside_tree():
			return
	Engine.time_scale = 1.0
	_slowmo = false
	if death_burst_scene:
		Effects.spawn(death_burst_scene, global_position + Vector2(0, -32))
	super._die()


func _attack_sword_combo() -> void:
	busy = true
	_atk_id += 1
	var id := _atk_id
	for i in combo_swings:
		var last := i == combo_swings - 1
		if target:
			facing = 1 if target.global_position.x > global_position.x else -1
			attack_pivot.scale.x = facing
		velocity.x = 0.0
		await _windup((0.55 if last else 0.4) * _speed(), Color(2.2, 0.8, 0.3))
		if dead or id != _atk_id:
			return
		melee_hitbox.damage = attack_damage if not last else roundi(attack_damage * 1.4)
		melee_hitbox.knockback = 220.0 if last else 160.0
		melee_hitbox.set_active(true)
		slash.visible = true
		velocity.x = facing * (lunge_speed if last else 60.0)
		await get_tree().create_timer(0.18, false).timeout
		melee_hitbox.set_active(false)
		slash.visible = false
		velocity.x = 0.0
		await get_tree().create_timer(0.12 * _speed(), false).timeout
		if dead or id != _atk_id:
			return
	await get_tree().create_timer(0.4 * _speed(), false).timeout
	_finish_attack(id)


func _attack_fire_pillars() -> void:
	busy = true
	_atk_id += 1
	var id := _atk_id
	velocity.x = 0.0
	await _windup(0.45 * _speed(), Color(2.4, 1.2, 0.3))
	if dead or id != _atk_id:
		return
	var n := randi_range(pillar_count.x, pillar_count.y)
	spawn_pillars(n)
	await get_tree().create_timer((0.8 + 0.6) * _speed(), false).timeout
	_finish_attack(id)


## Spawns n telegraphed pillars across the arena (one always under the player). Returns them.
func spawn_pillars(n: int) -> Array[FirePillar]:
	var res: Array[FirePillar] = []
	for i in n:
		var x := _home_x + (i - (n - 1) / 2.0) * (arena_half_width * 2.0 / maxf(n - 1, 1)) + randf_range(-8.0, 8.0)
		if i == 0 and target:
			x = target.global_position.x
		var p: FirePillar = fire_pillar_scene.instantiate()
		p.position = get_parent().to_local(Vector2(x, global_position.y))
		get_parent().add_child(p)
		res.append(p)
	return res


func _attack_dive() -> void:
	busy = true
	_atk_id += 1
	var id := _atk_id
	velocity = Vector2.ZERO
	await _windup(0.35 * _speed(), Color(1.8, 1.0, 0.5))
	if dead or id != _atk_id:
		return
	var floor_y := global_position.y
	var layer := collision_layer
	var mask := collision_mask
	collision_layer = 0
	collision_mask = 0
	uses_gravity = false
	sprite.visible = false
	global_position.y = floor_y - dive_height
	var shadow: Node2D = dive_shadow_scene.instantiate()
	shadow.position = get_parent().to_local(Vector2(target.global_position.x if target else global_position.x, floor_y))
	get_parent().add_child(shadow)
	var t := 0.0
	var dt := get_physics_process_delta_time()
	while t < dive_follow_time * _speed() and not dead and id == _atk_id:
		await get_tree().physics_frame
		t += dt
		if target:
			shadow.global_position.x = move_toward(shadow.global_position.x, target.global_position.x, 260.0 * dt)
	var land_x := shadow.global_position.x
	shadow.queue_free()
	if dead or id != _atk_id:
		_dive_restore(layer, mask)
		return
	await get_tree().create_timer(0.15, false).timeout # beat before the slam
	global_position = Vector2(land_x, floor_y - dive_height)
	sprite.visible = true
	_dive_restore(layer, mask)
	velocity.y = 420.0
	t = 0.0
	while not is_on_floor() and t < 2.0 and not dead:
		await get_tree().physics_frame
		t += dt
	if dead or id != _atk_id:
		return
	velocity.x = 0.0
	body_hitbox.damage = attack_damage
	body_hitbox.knockback = 200.0
	body_hitbox.set_active(true)
	if shockwave_scene:
		for dir in [-1, 1]:
			var wave: Projectile = shockwave_scene.instantiate()
			wave.position = get_parent().to_local(global_position + Vector2(dir * 12, -6))
			wave.launch(Vector2(dir, 0), 190.0, roundi(attack_damage * 0.7), self)
			wave.rotation = 0.0
			wave.scale.x = dir
			get_parent().add_child(wave)
	var player := target as Player
	if player:
		player.shake(6.0)
	await get_tree().create_timer(0.15, false).timeout
	body_hitbox.set_active(false)
	await get_tree().create_timer(0.6 * _speed(), false).timeout
	_finish_attack(id)


func _dive_restore(layer: int, mask: int) -> void:
	collision_layer = layer
	collision_mask = mask
	uses_gravity = true
	sprite.visible = true
