class_name EmberKnightEnemy
extends MeleeEnemy
## R6 Throne of Ash: slow armored knight. Its front shield blocks LIGHT hits from the front
## (heavy hits, hazards/explosions and hits from behind go through). Turns around slowly
## (`turn_delay`) so the player can get behind it. Attack = telegraphed overhead slam that applies
## `slam_status` (burn) and leaves a short FloorFire (`floor_fire_scene`) on the floor in front.

signal blocked(info: DamageInfo)

@export_group("Shield")
@export var shield_enabled := true
## Seconds the target must stay behind the knight before it turns around.
@export var turn_delay := 0.6
@export var block_flash := Color(2.5, 2.0, 1.2)
@export_group("Slam")
@export var slam_status: StatusData
@export var slam_status_stacks := 1
@export var floor_fire_scene: PackedScene
## Distance in front of the knight where the floor fire is centred.
@export var fire_offset := 16.0
@export var fire_width := 32.0
@export var fire_telegraph := 0.05
@export var fire_time := 1.2
@export var raise_px := 3.0
@export var telegraph_tint := Color(2.4, 1.2, 0.4)

var _behind_t := 0.0
var _flash_tween: Tween

@onready var shield: Sprite2D = $Shield
@onready var _shield_x := absf(($Shield as Sprite2D).position.x)


func _physics_process(delta: float) -> void:
	super(delta)
	if shield:
		shield.position.x = _shield_x * facing
		shield.flip_h = facing < 0
		shield.visible = shield_enabled and not dead


func _ai(delta: float) -> void:
	if not attacking and target:
		var side := 1 if target.global_position.x > global_position.x else -1
		if side != facing:
			_behind_t += delta
			if _behind_t < turn_delay:
				velocity.x = move_toward(velocity.x, 0.0, 700.0 * delta)
				return
		_behind_t = 0.0
	super(delta)


## True if this hit would be stopped by the shield.
func blocks(info: DamageInfo) -> bool:
	if not shield_enabled or dead or info.is_heavy or _from_world_or_enemy(info):
		return false
	return (info.origin.x - global_position.x) * facing > 0.0


func _on_hurt(info: DamageInfo) -> void:
	if blocks(info):
		_block(info)
		return
	super(info)


func _block(info: DamageInfo) -> void:
	aggroed = true
	Effects.hit(shield.global_position, info.origin, false)
	if _flash_tween:
		_flash_tween.kill()
	shield.modulate = block_flash
	_flash_tween = create_tween()
	_flash_tween.tween_property(shield, "modulate", Color.WHITE, 0.15)
	blocked.emit(info)


func _attack() -> void:
	attacking = true
	attack_timer = attack_cooldown
	_attack_id += 1
	var my_id := _attack_id
	attack_pivot.scale.x = facing
	attack_hitbox.statuses = [{"status": slam_status, "stacks": slam_status_stacks}] if slam_status else []
	# Telegraph: weapon raised (sprite lifts) and glows.
	var tw := create_tween().set_parallel()
	tw.tween_property(sprite, "self_modulate", telegraph_tint, windup)
	tw.tween_property(sprite, "offset:y", -raise_px, windup)
	await get_tree().create_timer(windup, false).timeout
	if tw.is_valid():
		tw.kill()
	sprite.self_modulate = Color.WHITE
	sprite.offset.y = 0.0
	if dead or my_id != _attack_id:
		return
	velocity.x = facing * lunge
	attack_hitbox.damage = attack_damage
	attack_hitbox.set_active(true)
	slash.visible = true
	spawn_slam_fire()
	await get_tree().create_timer(attack_active_time, false).timeout
	attack_hitbox.set_active(false)
	slash.visible = false
	if dead or my_id != _attack_id:
		return
	await get_tree().create_timer(0.45, false).timeout
	if my_id == _attack_id:
		attacking = false


func _interrupt() -> void:
	super()
	sprite.offset.y = 0.0


## Short floor fire in front of the knight (only if there is floor there). Returns it or null.
func spawn_slam_fire() -> FloorFire:
	if floor_fire_scene == null or not is_inside_tree():
		return null
	var x := global_position.x + facing * fire_offset
	var from := Vector2(x, global_position.y - 6.0)
	var q := PhysicsRayQueryParameters2D.create(from, from + Vector2(0, 22), FLOOR_MASK)
	var hit := get_world_2d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return null
	var fire := floor_fire_scene.instantiate() as FloorFire
	fire.width = fire_width
	fire.telegraph = fire_telegraph
	fire.burn_time = fire_time
	fire.position = get_parent().to_local(Vector2(x, hit["position"].y))
	get_parent().add_child(fire)
	return fire
