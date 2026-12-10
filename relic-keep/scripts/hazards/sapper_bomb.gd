class_name SapperBomb
extends Node2D
## Bomb planted by the Sapper: explodes after `fuse` seconds, hurting the player AND enemies in `radius`.

signal exploded

@export var fuse := 1.2
@export var damage := 20
@export var knockback := 160.0
@export var radius := 40.0
@export var explosion_fx: PackedScene

var has_exploded := false
var _t := 0.0

@onready var sprite: Sprite2D = $Sprite
@onready var player_hitbox: Hitbox = $PlayerHitbox
@onready var enemy_hitbox: Hitbox = $EnemyHitbox


func _ready() -> void:
	add_to_group("hazards")
	for hb: Hitbox in [player_hitbox, enemy_hitbox]:
		hb.damage = damage
		hb.knockback = knockback
		hb.source = self
		(hb.get_node("CollisionShape2D") as CollisionShape2D).shape = _circle()


func _circle() -> CircleShape2D:
	var c := CircleShape2D.new()
	c.radius = radius
	return c


func _physics_process(delta: float) -> void:
	if has_exploded:
		return
	_t += delta
	# Blink faster as the fuse runs down.
	sprite.modulate = Color(2, 0.5, 0.5) if int(_t * (4.0 + 8.0 * _t / fuse)) % 2 == 0 else Color.WHITE
	if _t >= fuse:
		_explode()


func _explode() -> void:
	has_exploded = true
	sprite.visible = false
	player_hitbox.set_active(true)
	enemy_hitbox.set_active(true)
	if explosion_fx:
		Effects.spawn(explosion_fx, global_position)
	exploded.emit()
	await get_tree().create_timer(0.2, false).timeout
	queue_free()
