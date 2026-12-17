class_name BearTrapSkill
extends Skill
## Placed at the player's feet. Arms after `arm_time`; the first enemy that steps in is hit and rooted.

@export var damage := 15
@export var arm_time := 0.3
@export var lifetime := 15.0
@export var statuses: Array[StatusData] = []
@export var snap_fx: PackedScene

@onready var hitbox: Hitbox = $Hitbox
@onready var sprite: Sprite2D = $Sprite2D

var armed := false
var triggered := false
var _player: Node2D


func activate(player: Node2D) -> void:
	_player = player
	snap_to_ground()
	sprite.modulate.a = 0.5
	hitbox.source = player
	hitbox.damage = damage
	hitbox.knockback = 0.0
	hitbox.statuses = statuses.duplicate()
	hitbox.hit_landed.connect(_on_hit)
	await get_tree().create_timer(arm_time).timeout
	if triggered:
		return
	armed = true
	sprite.modulate.a = 1.0
	hitbox.set_active(true)
	await get_tree().create_timer(lifetime).timeout
	if not triggered:
		finished.emit()


func _on_hit(_hurtbox: Hurtbox) -> void:
	if triggered:
		return
	triggered = true
	hitbox.set_deferred("monitorable", false)
	hitbox.set_active(false)
	if snap_fx:
		Effects.spawn(snap_fx, global_position)
	sprite.modulate = Color(1, 0.6, 0.6)
	await get_tree().create_timer(0.4).timeout
	finished.emit()
