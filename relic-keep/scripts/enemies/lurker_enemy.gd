class_name LurkerEnemy
extends MeleeEnemy
## Fast ambusher; invisible unless inside a light (group "light_sources": enabled PointLight2Ds).

@export var fade_speed := 8.0


## True if `pos` is within the radius of any enabled light in group "light_sources".
func in_light(pos: Vector2) -> bool:
	for n in get_tree().get_nodes_in_group("light_sources"):
		var l := n as PointLight2D
		if l and l.enabled and l.is_visible_in_tree() and l.global_position.distance_to(pos) <= DarknessTwist.light_radius(l):
			return true
	return false


func _process(delta: float) -> void:
	var a := 1.0 if in_light(global_position + Vector2(0, -9)) else 0.0
	sprite.modulate.a = a if fade_speed <= 0.0 else move_toward(sprite.modulate.a, a, fade_speed * delta)
