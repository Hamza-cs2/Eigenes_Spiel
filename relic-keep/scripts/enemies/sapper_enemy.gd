class_name SapperEnemy
extends Enemy
## Sapper: runs at the player, plants a bomb at its feet, backs off while it ticks.

@export var bomb_scene: PackedScene
@export var plant_range := 36.0
@export var plant_cooldown := 3.5
@export var retreat_time := 1.0
@export var jump_velocity := -300.0
## Playtest 4: no jumping by default (Dead-Cells style).
@export var can_jump := false

var _retreat := 0.0
var _jump_cooldown := 0.0


func _ai(delta: float) -> void:
	_jump_cooldown -= delta
	var to := target.global_position - global_position
	if _retreat > 0.0:
		_retreat -= delta
		facing = -1 if to.x > 0.0 else 1
		velocity.x = facing * move_speed
		return
	facing = 1 if to.x > 0.0 else -1
	if absf(to.x) <= plant_range and absf(to.y) < 36.0:
		velocity.x = move_toward(velocity.x, 0.0, 700.0 * delta)
		if attack_timer <= 0.0:
			plant_bomb()
		return
	if is_on_floor() and not has_floor_ahead() and to.y < 16.0:
		velocity.x = move_toward(velocity.x, 0.0, 700.0 * delta)
	else:
		velocity.x = facing * move_speed
	if can_jump and is_on_floor() and _jump_cooldown <= 0.0 and (is_on_wall() or (to.y < -30.0 and absf(to.x) < 70.0)):
		velocity.y = jump_velocity
		_jump_cooldown = 0.8


## Drops a bomb at the sapper's feet. Returns it.
func plant_bomb() -> SapperBomb:
	attack_timer = plant_cooldown
	_retreat = retreat_time
	var bomb: SapperBomb = bomb_scene.instantiate()
	bomb.damage = attack_damage
	bomb.position = get_parent().to_local(global_position)
	get_parent().add_child(bomb)
	return bomb


func _interrupt() -> void:
	_retreat = 0.0
