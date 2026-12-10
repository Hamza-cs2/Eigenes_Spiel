class_name PenitentBlast
extends Node2D
## R11: telegraphed explosion left by a dead Penitent. After `fuse` it damages the player and enemies within `radius`.

@export var radius := 48.0
@export var fuse := 0.6
@export var damage := 25

var _t := 0.0
var _done := false


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()
	if _t >= fuse and not _done:
		_done = true
		_explode()
		queue_free()


func _explode() -> void:
	for n in get_tree().get_nodes_in_group("player") + get_tree().get_nodes_in_group("enemies"):
		var b := n as Node2D
		if b == null or b.global_position.distance_to(global_position) > radius:
			continue
		if "dead" in b and b.dead:
			continue
		var hb := b.get_node_or_null("Hurtbox") as Hurtbox
		if hb == null:
			continue
		var info := DamageInfo.new()
		info.amount = damage
		info.knockback = 160.0
		info.source = self
		info.origin = global_position
		hb.hurt.emit(info)
	Effects.spawn(Effects.ENEMY_DEATH, global_position)


func _draw() -> void:
	var k := clampf(_t / fuse, 0.0, 1.0)
	draw_circle(Vector2.ZERO, radius, Color(1.0, 0.1, 0.1, 0.12 + 0.25 * k))
	draw_arc(Vector2.ZERO, radius * k, 0.0, TAU, 32, Color(1.0, 0.3, 0.2, 0.9), 1.5)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, Color(1.0, 0.2, 0.2, 0.6), 1.0)


func _enter_tree() -> void:
	add_to_group("hazards")
