class_name GhoulEnemy
extends MeleeEnemy
## Shackled Ghoul: walker-like melee, plus a telegraphed chain throw that pulls the player in.

@export_group("Chain")
@export var chain_range := 120.0
@export var chain_min_range := 40.0
@export var chain_windup := 0.6
@export var chain_damage := 8
@export var chain_cooldown := 4.0
@export var pull_distance := 60.0
@export var pull_speed := 400.0

var _chain_timer := 2.0

@onready var chain: Line2D = $Chain


func _ai(delta: float) -> void:
	_chain_timer -= delta
	if not attacking and _chain_timer <= 0.0 and _chain_ready():
		_throw_chain()
		return
	super(delta)


func _chain_ready() -> bool:
	if not is_instance_valid(target) or not target is Player:
		return false
	var to := target.global_position - global_position
	var d := to.length()
	return d <= chain_range and d >= chain_min_range \
			and absf(to.y) < 36.0 and can_see(target.global_position)


func _throw_chain() -> void:
	attacking = true
	_chain_timer = chain_cooldown
	_attack_id += 1
	var my_id := _attack_id
	facing = 1 if target.global_position.x > global_position.x else -1
	velocity.x = 0.0
	var tw := create_tween()
	tw.tween_property(sprite, "self_modulate", Color(0.7, 2.0, 0.7), chain_windup)
	await get_tree().create_timer(chain_windup, false).timeout
	sprite.self_modulate = Color.WHITE
	if dead or my_id != _attack_id:
		return
	if _chain_ready():
		await _pull_target(my_id)
	else:
		await get_tree().create_timer(0.2, false).timeout
	if my_id == _attack_id:
		chain.visible = false
		await get_tree().create_timer(0.3, false).timeout
	if my_id == _attack_id:
		attacking = false


func _pull_target(my_id: int) -> void:
	var player := target as Player
	chain.visible = true
	if not player.hurtbox.invincible:
		var info := DamageInfo.new()
		info.amount = chain_damage
		info.knockback = 0.0
		info.source = self
		info.origin = global_position
		player.hurtbox.hurt.emit(info)
	var left := pull_distance
	while left > 0.0 and my_id == _attack_id and is_instance_valid(player) and not player.dead:
		var to := global_position - player.global_position
		if absf(to.x) < 14.0:
			break
		var step := minf(left, pull_speed * get_physics_process_delta_time())
		step = minf(step, absf(to.x) - 12.0)
		player.velocity = Vector2.ZERO
		player.move_and_collide(Vector2(signf(to.x) * step, 0.0))
		left -= step
		chain.points = PackedVector2Array([Vector2(0, -12), to_local(player.global_position + Vector2(0, -12))])
		await get_tree().physics_frame


func _interrupt() -> void:
	super()
	chain.visible = false
