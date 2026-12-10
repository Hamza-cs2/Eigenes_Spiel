class_name BoneRevenantEnemy
extends MeleeEnemy
## R3 Ossuary: melee skeleton. The first "death" collapses it into a bone pile that reassembles
## after `reassemble_time` with `reassemble_hp_ratio` of max HP (only once). A heavy attack or a
## ground slam as the killing blow (also on the pile) destroys it for good.

@export_group("Reassemble")
@export var reassemble_time := 3.0
@export_range(0.0, 1.0) var reassemble_hp_ratio := 0.5

## Lying as a bone pile, waiting to reassemble.
var collapsed := false
## Already came back once: the next death is final.
var reassembled := false

var _final_blow := false
var _collapse_id := 0

@onready var pile: Sprite2D = $Pile


func _physics_process(delta: float) -> void:
	if not collapsed:
		super(delta)
		return
	velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
	velocity.y = minf(velocity.y + GRAVITY * delta, 500.0)
	move_and_slide()


func _on_hurt(info: DamageInfo) -> void:
	if dead:
		return
	_final_blow = is_final_blow(info)
	if collapsed:
		# Smash the pile for good with a heavy / slam; other hits just rattle the bones.
		if _final_blow:
			collapsed = false
			super._die()
		return
	super(info)


func apply_status_damage(amount: int, tint: Color) -> void:
	if collapsed:
		return
	_final_blow = false
	super(amount, tint)


## Heavy attacks and the player's ground slam (landing or falling hitbox) kill for good.
func is_final_blow(info: DamageInfo) -> bool:
	if info.is_heavy:
		return true
	var src := info.source
	if src is Player and is_instance_valid(src):
		var p := src as Player
		return p.is_slamming or p.slam_hitbox.active or p.slam_fall_hitbox.active
	return false


func _die() -> void:
	if reassembled or _final_blow:
		pile.visible = false
		super()
		return
	_collapse()


func _collapse() -> void:
	collapsed = true
	hp = 0
	_interrupt()
	aggroed = false
	target = null
	sprite.visible = false
	pile.visible = true
	queue_redraw()
	Effects.spawn(Effects.ENEMY_DEATH, global_position + Vector2(0, -6))
	_collapse_id += 1
	var my_id := _collapse_id
	await get_tree().create_timer(reassemble_time, false).timeout
	if my_id == _collapse_id and collapsed and not dead:
		_reassemble()


func _reassemble() -> void:
	collapsed = false
	reassembled = true
	hp = maxi(1, ceili(max_hp * reassemble_hp_ratio))
	sprite.visible = true
	pile.visible = false
	sprite.modulate = Color(2, 2, 1.6)
	create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.3)
	attack_timer = attack_cooldown
	health_changed.emit(hp, max_hp)
	queue_redraw()


func _draw() -> void:
	if collapsed:
		return
	super()
