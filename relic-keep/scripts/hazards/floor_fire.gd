class_name FloorFire
extends Hitbox
## B6: burning floor section. Origin = floor center. Shows a glowing strip for `telegraph` s, then
## burns for `burn_time` s (re-hits after the hurtbox's rehit delay) and applies `status` (burn).
## burn_time < 0 = burns forever (arena edges in phase 3). Layer 5 (EnemyAttack), Mask 0, group "hazards".

@export var width := 48.0:
	set(v):
		width = v
		_apply_width()
@export var telegraph := 0.9
@export var burn_time := 1.6
@export var status: StatusData
@export var status_stacks := 1

var _t := 0.0
var _burning := false


func _ready() -> void:
	once_per_activation = false
	super()
	add_to_group("hazards")
	add_to_group("floor_fires")
	if status:
		statuses = [{"status": status, "stacks": status_stacks}]
	$Flames.emitting = false
	_apply_width()
	queue_redraw()


func _apply_width() -> void:
	if not is_inside_tree():
		return
	var shape := $CollisionShape2D.shape as RectangleShape2D
	shape = shape.duplicate() # several sections share the scene's shape
	shape.size.x = width
	$CollisionShape2D.shape = shape
	$Flames.emission_rect_extents.x = width / 2.0
	$Flames.amount = maxi(8, int(width / 3.0))


func is_burning() -> bool:
	return _burning


func _physics_process(delta: float) -> void:
	_t += delta
	if not _burning:
		if _t >= telegraph:
			_burning = true
			set_active(true)
			$Flames.emitting = true
		queue_redraw()
	elif burn_time >= 0.0 and _t >= telegraph + burn_time:
		queue_free()


func _draw() -> void:
	var hw := width / 2.0
	if not _burning:
		var k := clampf(_t / telegraph, 0.0, 1.0)
		draw_rect(Rect2(-hw, -3, width, 3), Color(1.0, 0.4, 0.1, 0.25 + 0.6 * k))
		draw_rect(Rect2(-hw * k, -5, width * k, 2), Color(1.0, 0.8, 0.2, 0.9))
	else:
		draw_rect(Rect2(-hw, -4, width, 4), Color(1.0, 0.55, 0.15, 0.85))
