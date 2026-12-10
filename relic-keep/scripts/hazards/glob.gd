class_name Glob
extends Projectile
## Arcing poison glob (gravity projectile). Hit or world impact -> poison puddle on the floor below.

@export var poison: StatusData
@export var puddle_scene: PackedScene
@export var puddle_time := 2.0
@export var puddle_search := 40.0

var arc_gravity := 400.0
var velocity := Vector2.ZERO
var _burst_done := false


func launch_arc(from: Vector2, to: Vector2, h_speed: float, g: float, p_damage: int, p_source: Node2D) -> void:
	arc_gravity = g
	damage = p_damage
	source = p_source
	var d := to - from
	var t := clampf(absf(d.x) / maxf(h_speed, 1.0), 0.5, 1.6)
	velocity = Vector2(d.x / t, (d.y - 0.5 * g * t * t) / t)


func _ready() -> void:
	super()
	if poison:
		statuses = [{"status": poison, "stacks": 1}]
	body_entered.connect(func(_b: Node2D) -> void: _burst())
	hit_landed.connect(func(_h: Hurtbox) -> void: _burst())


func _physics_process(delta: float) -> void:
	velocity.y += arc_gravity * delta
	position += velocity * delta
	rotation = velocity.angle()


func _burst() -> void:
	if _burst_done:
		return
	_burst_done = true
	if puddle_scene == null or get_parent() == null:
		return
	# Find the floor at/below the impact point.
	var q := PhysicsRayQueryParameters2D.create(global_position + Vector2(0, -6), global_position + Vector2(0, puddle_search), 1)
	var hit := get_world_2d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return
	var pool: PoisonPool = puddle_scene.instantiate()
	pool.lifetime = puddle_time
	pool.position = get_parent().to_local(hit["position"]) # before add_child
	get_parent().add_child.call_deferred(pool)
