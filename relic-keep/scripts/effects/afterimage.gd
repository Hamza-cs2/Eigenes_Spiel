class_name Afterimage
extends Sprite2D
## Juice: fading copy of a sprite frame (dash afterimages). Spawned by Effects.afterimage().


func play(tint: Color, duration: float) -> void:
	add_to_group(&"vfx")
	modulate = tint
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, duration)
	tw.tween_callback(queue_free)
