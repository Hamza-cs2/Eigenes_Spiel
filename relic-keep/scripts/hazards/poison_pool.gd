class_name PoisonPool
extends Area2D
## 32x8 floor strip (origin = bottom centre). Standing in it applies poison to player and enemies.
## lifetime 0 = permanent (placed hazard); > 0 = puddle that fades out.

@export var poison: StatusData
@export var lifetime := 0.0
@export var apply_interval := 0.5
@export var stacks := 1

var _t := 0.0
var _life := 0.0

@onready var sprite: Sprite2D = $Sprite


func _ready() -> void:
	add_to_group("hazards")
	add_to_group("patrol_avoid") # enemies turn around before it while patrolling
	_life = lifetime
	_t = apply_interval


func _physics_process(delta: float) -> void:
	if lifetime > 0.0:
		_life -= delta
		sprite.modulate.a = clampf(_life / 0.5, 0.0, 1.0)
		if _life <= 0.0:
			queue_free()
			return
	_t -= delta
	if _t > 0.0:
		return
	_t = apply_interval
	for b in get_overlapping_bodies():
		var sc := b.get_node_or_null("StatusComponent") as StatusComponent
		if sc and poison:
			sc.apply(poison, stacks)
