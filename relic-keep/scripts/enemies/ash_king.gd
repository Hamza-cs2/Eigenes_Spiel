class_name AshKing
extends BossEnemy
## B5: Act 3 final boss, phase 1 (+ simple phase 2; full phases 2/3 = B6).
## Attacks via _extra_options: "sword_combo", "fire_pillars", "dive".

@export var fire_pillar_scene: PackedScene
@export var dive_shadow_scene: PackedScene
@export var pillar_count := Vector2i(4, 6)
@export var arena_half_width := 150.0
@export var combo_swings := 3
@export var lunge_speed := 320.0
@export var dive_height := 320.0
@export var dive_follow_time := 1.0

var _home_x := 0.0


func _ready() -> void:
	super()
	boss_title = tr("BOSS_ASH_KING")
	_home_x = global_position.x


func _extra_options(_dist: float) -> Array[String]:
	var o: Array[String] = ["fire_pillars", "dive"]
	if _dist < slash_range * 1.6:
		o.append_array(["sword_combo", "sword_combo"])
	if phase == 2:
		o.append("fire_pillars") # pillars twice as often
	return o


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
