class_name ImpactFrame
extends CanvasLayer
## Juice: 1-3 frames of black/white silhouettes on really strong hits (heavy, crit, slam, boss hits).
## Spawned by Effects.impact_frame(). Counts rendered frames (works during hit-stop).

@onready var rect: ColorRect = $Rect

var _frames_left := 0
var _shown := 0


func play(frames: int) -> void:
	_frames_left = maxi(1, frames)


func _process(_delta: float) -> void:
	if _frames_left <= 0:
		queue_free()
		return
	(rect.material as ShaderMaterial).set_shader_parameter("invert", float(_shown % 2))
	_shown += 1
	_frames_left -= 1
