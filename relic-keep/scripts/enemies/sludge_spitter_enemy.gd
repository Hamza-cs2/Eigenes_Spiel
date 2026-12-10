class_name SludgeSpitterEnemy
extends Enemy
## Keeps its distance and lobs a slow arcing glob that bursts into a poison puddle.
## Normal hits don't cancel the windup (only heavy attacks do).

@export var projectile_scene: PackedScene
@export var preferred_distance := 110.0
@export var shot_windup := 0.7
## Horizontal glob speed (px/s); flight time = distance / this, clamped.
@export var glob_speed := 90.0
@export var glob_gravity := 400.0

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
		velocity.x = -facing * move_speed
	elif dist > preferred_distance * 1.3 and has_floor_ahead():
		velocity.x = facing * move_speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
	if attack_timer <= 0.0:
		_spit()


func _floor_behind() -> bool:
	facing *= -1
	var ok := has_floor_ahead()
	facing *= -1
	return ok


func _spit() -> void:
	shooting = true
	attack_timer = attack_cooldown
	_shot_id += 1
	var my_id := _shot_id
	_glow = create_tween()
	_glow.tween_property(sprite, "self_modulate", Color(1.4, 2.0, 0.8), shot_windup)
	await get_tree().create_timer(shot_windup, false).timeout
	_stop_glow()
	shooting = false
	if dead or my_id != _shot_id or target == null or not is_instance_valid(target):
		return
	fire_at(target.global_position)


## Lobs a glob towards a world position.
func fire_at(world_pos: Vector2) -> Glob:
	muzzle.position.x = absf(muzzle.position.x) * facing
	var glob: Glob = projectile_scene.instantiate()
	glob.position = get_parent().to_local(muzzle.global_position) # before add_child
	glob.launch_arc(muzzle.global_position, world_pos, glob_speed, glob_gravity, attack_damage, self)
	get_parent().add_child(glob)
	return glob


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
