class_name Projectile
extends Hitbox
## A Hitbox that flies in a straight line. Destroyed when it hits the world or after `max_hits` Hurtboxes.
## Reusable by player AND enemies: set collision_layer in the scene/instance (enemy: 16 = layer 5,
## player: 8 = layer 4). Mask 1 (World).

@export var lifetime := 3.0
## How many Hurtboxes it can hit before it disappears (2 = pierces one enemy).
@export var max_hits := 1

var direction := Vector2.RIGHT
var speed := 200.0
var hits := 0


func launch(dir: Vector2, p_speed: float, p_damage: int, p_source: Node2D) -> void:
	direction = dir
	speed = p_speed
	damage = p_damage
	source = p_source
	rotation = dir.angle()
	if is_instance_valid(p_source) and p_source.is_in_group("enemies"):
		Audio.sfx("enemy_shoot", p_source.global_position) # A1


func _ready() -> void:
	start_active = true
	super()
	monitoring = true
	body_entered.connect(func(_b: Node2D) -> void: queue_free())
	hit_landed.connect(_on_hit)
	get_tree().create_timer(lifetime, false).timeout.connect(queue_free)


func _on_hit(_h: Hurtbox) -> void:
	hits += 1
	if hits >= max_hits:
		queue_free()


func _physics_process(delta: float) -> void:
	position += direction * speed * delta
