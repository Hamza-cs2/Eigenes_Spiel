class_name ArcherEnemy
extends Enemy
## Keeps its distance and shoots arrows at the target.
## Normal hits don't cancel the shot windup (only a heavy attack does).

@export var projectile_scene: PackedScene
@export var preferred_distance := 120.0
@export var shot_windup := 0.6
@export var projectile_speed := 220.0
## Archers only shoot (nearly) straight: the target must be within this many degrees of horizontal,
## and the arrow is clamped to this angle. Jump or stand on another level to dodge.
@export var max_shot_angle_deg := 5.0

var shooting := false
var _shot_id := 0
var _glow: Tween

@onready var muzzle: Marker2D = $Muzzle


func _ai(delta: float) -> void:
	if shooting:
		velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
		return
	var to := target.global_position - global_position
	facing = 1 if to.x > 0.0 else -1
	var dist := absf(to.x)
	if dist < preferred_distance * 0.6 and not is_on_wall() and _floor_behind():
		velocity.x = -facing * move_speed # back off
	elif dist > preferred_distance * 1.3 and has_floor_ahead():
		velocity.x = facing * move_speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
	if attack_timer <= 0.0 and in_shot_cone(target_center()):
		_shoot()


## Is `point` within ±max_shot_angle_deg of horizontal (seen from the muzzle) and visible?
func in_shot_cone(point: Vector2) -> bool:
	var to := point - _muzzle_world()
	if absf(to.x) < 1.0:
		return false
	return absf(atan2(to.y, absf(to.x))) <= deg_to_rad(max_shot_angle_deg) and can_see(point + Vector2(0, 10))


func _muzzle_world() -> Vector2:
	return global_position + Vector2(absf(muzzle.position.x) * facing, muzzle.position.y)


## Clamps a shot direction to the allowed near-horizontal cone (keeps left/right).
func clamp_shot(dir: Vector2) -> Vector2:
	var side := 1.0 if dir.x >= 0.0 else -1.0
	var a := clampf(atan2(dir.y, absf(dir.x)), -deg_to_rad(max_shot_angle_deg), deg_to_rad(max_shot_angle_deg))
	return Vector2(cos(a) * side, sin(a))


func _floor_behind() -> bool:
	facing *= -1
	var ok := has_floor_ahead()
	facing *= -1
	return ok


func _shoot() -> void:
	shooting = true
	attack_timer = attack_cooldown
	_shot_id += 1
	var my_id := _shot_id
	_glow = create_tween()
	_glow.tween_property(sprite, "self_modulate", Color(2.0, 1.6, 0.6), shot_windup)
	await get_tree().create_timer(shot_windup, false).timeout
	_stop_glow()
	shooting = false
	if dead or my_id != _shot_id or target == null or not is_instance_valid(target):
		return
	muzzle.position.x = absf(muzzle.position.x) * facing
	var dir := clamp_shot((target_center() - muzzle.global_position).normalized())
	if signf(dir.x) != float(facing):
		dir = Vector2(facing, 0.0) # playtest 4: committed to its side; target went behind -> shoots straight ahead
	_release(dir)


## Fires the shot after the windup. Override for volleys (FrostArcher).
func _release(dir: Vector2) -> void:
	_spawn_arrow(dir)


func _spawn_arrow(dir: Vector2) -> Projectile:
	var arrow: Projectile = projectile_scene.instantiate()
	arrow.position = get_parent().to_local(muzzle.global_position) # set before add_child -> must be local
	arrow.launch(dir, projectile_speed, attack_damage, self)
	get_parent().add_child(arrow)
	return arrow


func _can_interrupt(info: DamageInfo) -> bool:
	return not shooting or info.is_heavy


func _interrupt() -> void:
	_shot_id += 1
	shooting = false
	_stop_glow()


func _stop_glow() -> void:
	if _glow:
		_glow.kill()
	sprite.self_modulate = Color.WHITE
