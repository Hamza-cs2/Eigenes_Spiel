class_name Icicle
extends Projectile
## B3: telegraphed falling icicle. Shows a warning line on the floor for `telegraph` s, then falls and
## applies `status` (freeze) on hit. Spawn with setup_at(floor_pos, ceiling_y, dmg, source) BEFORE add_child.

@export var telegraph := 0.7
@export var status: StatusData
@export var status_stacks := 2

var _t := 0.0
var _fall_height := 200.0


func setup_at(floor_pos: Vector2, fall_height: float, p_damage: int, p_source: Node2D) -> void:
	position = floor_pos
	_fall_height = fall_height
	damage = p_damage
	source = p_source
	direction = Vector2.DOWN
	rotation = 0.0


func _ready() -> void:
	super()
	if status:
		statuses = [{"status": status, "stacks": status_stacks}]
	set_active(false)
	$Sprite.position.y = -_fall_height
	$CollisionShape2D.position.y = -_fall_height
	set_deferred("monitoring", false) # no wall-free() while it hangs in the ceiling


func _physics_process(delta: float) -> void:
	_t += delta
	if _t < telegraph:
		queue_redraw()
		return
	if not active:
		set_active(true)
		monitoring = true
	$Sprite.position.y += speed * delta
	$CollisionShape2D.position.y = $Sprite.position.y
	if $Sprite.position.y >= 0.0:
		queue_free()


func _draw() -> void:
	if _t < telegraph:
		draw_line(Vector2(0, 0), Vector2(0, -_fall_height), Color(1, 0.3, 0.3, 0.25 + 0.5 * (_t / telegraph)), 2.0)
		draw_rect(Rect2(-5, -2, 10, 3), Color(1, 0.3, 0.3, 0.8))
