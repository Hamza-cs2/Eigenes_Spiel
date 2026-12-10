class_name WardenBoss
extends BossEnemy
## B10: The Warden (mini boss). Base HP from Balance.warden_hp (arena scaling on top).
## Attacks: "slash", "charge" (BossEnemy) + "shield_bash", "leap_slam", "chain_sweep" (via _extra_options).
## Choice is weighted by distance (close_weights / far_weights) and never picks the same attack 3x in a row.
## Phase 2 (BossEnemy.phase2_ratio): faster, adds "combo" (2-hit slash) and roars ONCE, summoning roar_summons.
## Every attack has a 0.4-0.7 s telegraph: color flash + wind-up pose (sprite leans back / squashes).

@export_group("Warden")
## Below this distance (px) the close weights are used, else the far weights.
@export var close_range := 64.0
@export var close_weights := {"slash": 3.0, "shield_bash": 3.0, "chain_sweep": 2.0, "leap_slam": 1.0, "combo": 3.0}
@export var far_weights := {"charge": 3.0, "leap_slam": 3.0, "chain_sweep": 1.0}
@export var bash_stun: StatusData
@export var bash_stun_time := 0.6
@export var leap_air_time := 0.8
@export var leap_max_dist := 260.0
@export var wave_speed := 170.0
@export var roar_summons: PackedStringArray = ["walker", "walker"]
@export var roar_offset := 56.0

var history: Array[String] = []
var roared := false
var _roar_pending := false
var _hp_from_balance := false
var _pose_tw: Tween

@onready var bash_hitbox: Hitbox = $AttackPivot/ShieldBash
@onready var sweep_hitbox: Hitbox = $AttackPivot/ChainSweep
@onready var chain_sprite: Sprite2D = $AttackPivot/ChainSweep/Chain
@onready var shield_sprite: Sprite2D = $AttackPivot/ShieldBash/Shield


func setup(hp_mult: float, damage_mult: float, p_relic: DefenseRelic = null) -> void:
	_apply_balance_hp()
	super(hp_mult, damage_mult, p_relic)


func _ready() -> void:
	_apply_balance_hp() # spawned without setup() (tests, editor)
	super()
	bash_hitbox.source = self
	sweep_hitbox.source = self


func _apply_balance_hp() -> void:
	if _hp_from_balance:
		return
	_hp_from_balance = true
	max_hp = Balance.get_default().warden_hp


func _extra_options(_dist: float) -> Array[String]:
	var o: Array[String] = ["shield_bash", "leap_slam", "chain_sweep"]
	if phase == 2:
		o.append("combo")
	return o


## Weighted by distance; an attack used twice in a row is blocked. Pending roar wins.
func _choose_attack(options: Array[String], dist: float) -> String:
	if _roar_pending:
		return "roar"
	var weights: Dictionary = close_weights if dist < close_range else far_weights
	var blocked := history[-1] if history.size() >= 2 and history[-1] == history[-2] else ""
	var pool: Array[String] = []
	var w: Array[float] = []
	for o in options:
		if o != blocked and float(weights.get(o, 0.0)) > 0.0:
			pool.append(o)
			w.append(float(weights[o]))
	if pool.is_empty(): # nothing weighted at this distance: any option except the blocked one
		for o in options:
			if o != blocked:
				pool.append(o)
				w.append(1.0)
	if pool.is_empty():
		return options[0]
	var total := 0.0
	for x in w:
		total += x
	var r := randf() * total
	var pick := pool[-1]
	for i in pool.size():
		r -= w[i]
		if r <= 0.0:
			pick = pool[i]
			break
	_remember(pick)
	return pick


func _remember(attack: String) -> void:
	history.append(attack)
	if history.size() > 4:
		history.pop_front()


func _enter_phase2() -> void:
	super()
	if not roared:
		_roar_pending = true


## Wind-up pose on top of the color flash: lean back + squash, then snap back.
func _windup(time: float, color: Color) -> void:
	if _pose_tw:
		_pose_tw.kill()
	_pose_tw = create_tween().set_parallel()
	_pose_tw.tween_property(sprite, "rotation", -0.18 * facing, maxf(time, min_windup) * 0.6)
	_pose_tw.tween_property(sprite, "scale", Vector2(1.08, 0.92), maxf(time, min_windup) * 0.6)
	await super(time, color)
	_reset_pose()


func _reset_pose() -> void:
	if _pose_tw:
		_pose_tw.kill()
	sprite.rotation = 0.0
	sprite.scale = Vector2.ONE


# ---------------------------------------------------------------- attacks

func _attack_shield_bash() -> void:
	busy = true
	_atk_id += 1
	var id := _atk_id
	velocity.x = 0.0
	shield_sprite.visible = true
	shield_sprite.modulate = Color(1, 1, 1, 0.5)
	await _windup(0.5 * _speed(), Color(1.4, 1.6, 2.4))
	if dead or id != _atk_id:
		return
	shield_sprite.modulate = Color.WHITE
	velocity.x = facing * 120.0
	bash_hitbox.damage = roundi(attack_damage * 0.75)
	if bash_stun:
		var stun := bash_stun.duplicate() as StatusData
		stun.duration = bash_stun_time
		bash_hitbox.statuses = [stun]
	bash_hitbox.set_active(true)
	await get_tree().create_timer(0.15, false).timeout
	bash_hitbox.set_active(false)
	shield_sprite.visible = false
	velocity.x = 0.0
	await get_tree().create_timer(0.45 * _speed(), false).timeout
	_finish_attack(id)


func _attack_leap_slam() -> void:
	busy = true
	_atk_id += 1
	var id := _atk_id
	velocity.x = 0.0
	await _windup(0.55 * _speed(), Color(1.8, 1.0, 2.2))
	if dead or id != _atk_id or target == null:
		return
	var dx := clampf(target.global_position.x - global_position.x, -leap_max_dist, leap_max_dist)
	var land_x := global_position.x + dx
	velocity.y = -GRAVITY * leap_air_time / 2.0
	var t := 0.0
	# Steer so it lands on the spot the player stood on when it jumped.
	while not dead and id == _atk_id and t < 2.0 and (t < 0.1 or not is_on_floor()):
		var left := maxf(leap_air_time - t, 0.1)
		var rest := land_x - global_position.x
		velocity.x = 0.0 if absf(rest) < 2.0 else rest / left
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	if dead or id != _atk_id:
		return
	velocity.x = 0.0
	body_hitbox.damage = attack_damage
	body_hitbox.knockback = 200.0
	body_hitbox.set_active(true)
	if shockwave_scene:
		for dir in [-1, 1]:
			var wave: Projectile = shockwave_scene.instantiate()
			wave.position = get_parent().to_local(global_position + Vector2(dir * 14, -4))
			wave.launch(Vector2(dir, 0), wave_speed, roundi(attack_damage * 0.5), self)
			wave.rotation = 0.0
			wave.scale.x = dir
			get_parent().add_child(wave)
	var player := target as Player
	if player:
		player.shake(4.0)
	await get_tree().create_timer(0.15, false).timeout
	body_hitbox.set_active(false)
	await get_tree().create_timer(0.55 * _speed(), false).timeout
	_finish_attack(id)


func _attack_chain_sweep() -> void:
	busy = true
	_atk_id += 1
	var id := _atk_id
	velocity.x = 0.0
	chain_sprite.visible = true # ground indicator: jump over this
	chain_sprite.modulate = Color(1, 0.6, 0.3, 0.35)
	await _windup(0.65 * _speed(), Color(2.2, 1.4, 0.6))
	if dead or id != _atk_id:
		return
	chain_sprite.modulate = Color.WHITE
	sweep_hitbox.damage = attack_damage
	sweep_hitbox.set_active(true)
	await get_tree().create_timer(0.25, false).timeout
	sweep_hitbox.set_active(false)
	chain_sprite.visible = false
	await get_tree().create_timer(0.5 * _speed(), false).timeout
	_finish_attack(id)


## Phase 2: two slashes, the second one with a shorter (still telegraphed) wind-up.
func _attack_combo() -> void:
	busy = true
	_atk_id += 1
	var id := _atk_id
	velocity.x = 0.0
	for i in 2:
		await _windup((0.5 if i == 0 else 0.4) * _speed(), Color(2.2, 0.5, 0.5))
		if dead or id != _atk_id:
			return
		velocity.x = facing * (150.0 if i == 0 else 220.0)
		melee_hitbox.damage = attack_damage
		melee_hitbox.knockback = 120.0 if i == 0 else 220.0
		melee_hitbox.set_active(true)
		slash.visible = true
		await get_tree().create_timer(0.16, false).timeout
		melee_hitbox.set_active(false)
		slash.visible = false
		velocity.x = 0.0
		if dead or id != _atk_id:
			return
	await get_tree().create_timer(0.45 * _speed(), false).timeout
	_finish_attack(id)


## Once, at the start of phase 2.
func _attack_roar() -> void:
	busy = true
	_roar_pending = false
	roared = true
	_atk_id += 1
	var id := _atk_id
	velocity.x = 0.0
	await _windup(0.6, Color(2.4, 0.6, 0.6))
	if dead or id != _atk_id:
		return
	for i in roar_summons.size():
		var side := -1 if i % 2 == 0 else 1
		summon_requested.emit(roar_summons[i], global_position + Vector2(side * roar_offset * (1 + i / 2), 0))
	var player := target as Player
	if player:
		player.shake(3.0)
	await get_tree().create_timer(0.5, false).timeout
	_finish_attack(id)


func _die() -> void:
	bash_hitbox.set_active(false)
	sweep_hitbox.set_active(false)
	chain_sprite.visible = false
	shield_sprite.visible = false
	_reset_pose()
	super()
