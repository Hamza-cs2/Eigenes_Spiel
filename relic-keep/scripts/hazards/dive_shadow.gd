class_name DiveShadow
extends Node2D
## B5: ground shadow marker for the Ash King's dive. The boss moves it (follows the player).

func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.25))
	draw_circle(Vector2.ZERO, 22.0, Color(0, 0, 0, 0.55))
	draw_arc(Vector2.ZERO, 22.0, 0.0, TAU, 24, Color(1.0, 0.4, 0.1, 0.9), 2.0)
