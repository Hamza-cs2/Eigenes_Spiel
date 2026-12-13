class_name ScreenFlash
extends CanvasLayer
## Juice: full-screen colour flash (parry = white, player hurt = red). Spawned by Effects.screen_flash().
## Only one at a time; replace the scene/look freely.

@onready var rect: ColorRect = $Rect


func play(color: Color, alpha: float, duration: float) -> void:
	rect.color = Color(color, alpha)
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_property(rect, "color:a", 0.0, duration)
	tw.tween_callback(queue_free)
