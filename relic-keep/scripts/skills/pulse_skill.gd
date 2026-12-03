class_name PulseSkill
extends Skill
## Short-lived circular hitbox around the player.

@export var damage := 8
@export var knockback := 120.0
@export var duration := 0.25

@onready var hitbox: Hitbox = $Hitbox
@onready var ring: Sprite2D = $Ring


func activate(player: Node2D) -> void:
	hitbox.source = player
	hitbox.damage = damage
	hitbox.knockback = knockback
	hitbox.set_active(true)
	var tw := create_tween().set_parallel(true)
	ring.scale = Vector2(0.4, 0.4)
	ring.modulate.a = 0.8
	tw.tween_property(ring, "scale", Vector2(1.5, 1.5), duration)
	tw.tween_property(ring, "modulate:a", 0.0, duration)
	await get_tree().create_timer(duration).timeout
	finished.emit()
