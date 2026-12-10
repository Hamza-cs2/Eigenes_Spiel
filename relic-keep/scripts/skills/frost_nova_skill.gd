class_name FrostNovaSkill
extends Skill
## Instant ring around the player: damage + freeze stacks.

@export var damage := 10
@export var knockback := 40.0
@export var radius := 56.0
@export var duration := 0.25
@export var freeze_stacks := 2
@export var freeze: StatusData
@export var burst_fx: PackedScene

@onready var hitbox: Hitbox = $Hitbox
@onready var shape: CollisionShape2D = $Hitbox/CollisionShape2D
@onready var ring: Sprite2D = $Ring


func activate(player: Node2D) -> void:
	(shape.shape as CircleShape2D).radius = radius
	hitbox.source = player
	hitbox.damage = damage
	hitbox.knockback = knockback
	if freeze:
		hitbox.statuses = [{"status": freeze, "stacks": freeze_stacks}]
	hitbox.set_active(true)
	if burst_fx:
		Effects.spawn(burst_fx, global_position + Vector2(0, -10))
	var tw := create_tween().set_parallel(true)
	ring.scale = Vector2(0.4, 0.4)
	ring.modulate = Color(0.5, 0.85, 1.0, 0.8)
	var s := radius / 32.0
	tw.tween_property(ring, "scale", Vector2(s, s), duration)
	tw.tween_property(ring, "modulate:a", 0.0, duration)
	await get_tree().create_timer(duration).timeout
	finished.emit()
