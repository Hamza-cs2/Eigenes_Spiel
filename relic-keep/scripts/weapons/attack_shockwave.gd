class_name AttackShockwave
extends Node2D
## W9: short ground shockwave spawned by an attack (AttackData.spawn_scene, e.g. War Hammer heavy).
## The player calls setup(source, damage, statuses) right after adding it; it frees itself.

@export var damage_mult := 0.5
@export var radius := 36.0
@export var knockback := 140.0
@export var duration := 0.25
@export var burst_fx: PackedScene

@onready var hitbox: Hitbox = $Hitbox
@onready var shape: CollisionShape2D = $Hitbox/CollisionShape2D
@onready var ring: Sprite2D = $Ring


func setup(source: Node2D, damage: int, statuses: Array) -> void:
	(shape.shape as CircleShape2D).radius = radius
	hitbox.source = source
	hitbox.heavy = true
	hitbox.damage = maxi(1, roundi(damage * damage_mult))
	hitbox.knockback = knockback
	hitbox.statuses = statuses.duplicate()
	hitbox.hit_landed.connect(func(_h: Hurtbox) -> void: GameState.on_player_dealt_damage(hitbox.damage))
	hitbox.set_active(true)
	if burst_fx:
		Effects.spawn(burst_fx, global_position)
	var s := radius / 16.0
	ring.scale = Vector2(0.3, 0.3)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector2(s, s), duration)
	tw.tween_property(ring, "modulate:a", 0.0, duration)
	await get_tree().create_timer(duration, false).timeout
	queue_free()
