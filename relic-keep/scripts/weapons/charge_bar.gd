class_name ChargeBar
extends Node2D
## Small placeholder bar above the player showing bow charge. Replace freely.

var ratio := 0.0
var level := 0
@export var size := Vector2(16, 3)
@export var colors: Array[Color] = [Color.GRAY, Color.WHITE, Color.YELLOW, Color.ORANGE_RED]


func set_charge(r: float, lvl: int) -> void:
	ratio = r
	level = lvl
	visible = r > 0.0
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-size.x / 2.0, 0, size.x, size.y), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(-size.x / 2.0, 0, size.x * clampf(ratio, 0.0, 1.0), size.y), colors[clampi(level, 0, colors.size() - 1)])
