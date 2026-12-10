class_name FrostNova
extends Hitbox
## B4: telegraphed ice burst around the Frost Colossus. Origin = burst center (boss feet, a bit up).
## Draws a growing ring for `telegraph` s (get out!), then hits everything in `radius` for `active_time` s
## and applies `status` (freeze). Layer 5, Mask 0. Visual: Sprite (shown on burst) + optional burst_effect.

@export var telegraph := 0.9
@export var active_time := 0.15
@export var radius := 84.0
@export var status: StatusData
@export var status_stacks := 2
@export var burst_effect: PackedScene

var _t := 0.0
var _burst := false


func _ready() -> void:
	super()
	add_to_group("frost_novas")
	if status:
		statuses = [{"status": status, "stacks": status_stacks}]
	var shape := CircleShape2D.new()
	shape.radius = radius
	$CollisionShape2D.shape = shape
	$Sprite.visible = false
	queue_redraw()


func is_burst() -> bool:
	return _burst


func _physics_process(delta: float) -> void:
	_t += delta
	if not _burst:
		if _t >= telegraph:
			_burst = true
			set_active(true)
			var spr: Sprite2D = $Sprite
			spr.visible = true
			spr.scale = Vector2.ONE * (radius * 2.0 / maxf(spr.texture.get_width(), 1.0))
			create_tween().tween_property(spr, "modulate:a", 0.0, active_time + 0.2)
			if burst_effect:
				Effects.spawn(burst_effect, global_position)
		queue_redraw()
	elif _t >= telegraph + active_time:
		set_active(false)
		if _t >= telegraph + active_time + 0.2:
			queue_free()


func _draw() -> void:
	if not _burst:
		var k := clampf(_t / telegraph, 0.0, 1.0)
		draw_circle(Vector2.ZERO, radius, Color(0.5, 0.85, 1.0, 0.08 + 0.17 * k))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(0.6, 0.9, 1.0, 0.5 + 0.5 * k), 2.0)
		draw_arc(Vector2.ZERO, radius * k, 0.0, TAU, 48, Color(1, 1, 1, 0.8), 1.0)
