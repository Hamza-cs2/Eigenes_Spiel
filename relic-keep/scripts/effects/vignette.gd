class_name Vignette
extends CanvasLayer
## Rounded vignette on the screen edges (below the HUD). Strength/shape from Balance "Juice"
## (vignette_strength 0 = off). Instanced in run.tscn and hub.tscn.

@onready var rect: ColorRect = $Rect


func _ready() -> void:
	var b := Balance.get_default()
	visible = b.vignette_strength > 0.0
	var m := rect.material as ShaderMaterial
	m.set_shader_parameter("strength", b.vignette_strength)
	m.set_shader_parameter("inner", b.vignette_inner)
	m.set_shader_parameter("roundness", b.vignette_roundness)
