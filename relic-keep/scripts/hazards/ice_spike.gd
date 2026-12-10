class_name IceSpike
extends Hitbox
## B4: telegraphed ice spike erupting from the floor (Frost Colossus "ice_spikes"). Origin = floor center.
## Marker for `telegraph` s, then erupts for `eruption_time` s and applies `status` (freeze). Layer 5, Mask 0.

@export var telegraph := 0.7
@export var eruption_time := 0.4
@export var status: StatusData
@export var status_stacks := 1

var _t := 0.0
var _erupted := false


func _ready() -> void:
	super()
	add_to_group("ice_spikes")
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
			$Sprite.scale.y = 0.2
			create_tween().tween_property($Sprite, "scale:y", 1.0, 0.06)
		queue_redraw()
	elif _t >= telegraph + eruption_time:
		queue_free()


func _draw() -> void:
	if not _erupted:
		var k := clampf(_t / telegraph, 0.0, 1.0)
		draw_rect(Rect2(-8, -3, 16, 3), Color(0.5, 0.85, 1.0, 0.3 + 0.6 * k))
		draw_rect(Rect2(-8 * k, -5, 16 * k, 2), Color(1.0, 1.0, 1.0, 0.9))
