class_name FirePillar
extends Hitbox
## B5: telegraphed floor fire. Origin = floor center. Shows a marker for `telegraph` s, then erupts for
## `eruption_time` s and applies `status` (burn) to the player. Layer 5 (EnemyAttack), Mask 0.

@export var telegraph := 0.8
@export var eruption_time := 0.45
@export var status: StatusData
@export var status_stacks := 1

var _t := 0.0
var _erupted := false


func _ready() -> void:
	super()
	add_to_group("fire_pillars")
	if status:
		statuses = [{"status": status, "stacks": status_stacks}]
	$Sprite.visible = false
	queue_redraw()


func is_erupted() -> bool:
	return _erupted


func _physics_process(delta: float) -> void:
	_t += delta
	if not _erupted:
		if _t >= telegraph:
			_erupted = true
			set_active(true)
			$Sprite.visible = true
		queue_redraw()
	elif _t >= telegraph + eruption_time:
		queue_free()


func _draw() -> void:
	if not _erupted:
		var k := clampf(_t / telegraph, 0.0, 1.0)
		draw_rect(Rect2(-14, -3, 28, 3), Color(1.0, 0.45, 0.1, 0.35 + 0.6 * k))
		draw_rect(Rect2(-14 * k, -5, 28 * k, 2), Color(1.0, 0.8, 0.2, 0.9))
