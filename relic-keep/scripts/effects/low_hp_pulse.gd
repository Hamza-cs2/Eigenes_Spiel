class_name LowHpPulse
extends CanvasLayer
## Red pulsing screen edges while the player's HP is low. Tunables in Balance "Low HP pulse";
## toggle in Settings ("low_hp_pulse", default on). Instanced in run.tscn. Swap the look in
## assets/shaders/low_hp_pulse.gdshader.

@onready var rect: ColorRect = $Rect
var _t := 0.0


func _ready() -> void:
	rect.visible = false


func _process(delta: float) -> void:
	var b := Balance.get_default()
	var max_hp := maxi(GameState.get_max_hp(), 1)
	var ratio := float(GameState.hp) / max_hp
	var on := bool(MetaState.settings.get("low_hp_pulse", true)) and b.low_hp_max_alpha > 0.0 \
			and GameState.hp > 0 and ratio <= b.low_hp_threshold
	rect.visible = on
	if not on:
		_t = 0.0
		return
	# Lower HP = stronger and faster pulse.
	var danger := 1.0 - clampf(ratio / maxf(b.low_hp_threshold, 0.01), 0.0, 1.0)
	_t += delta * b.low_hp_pulse_speed * (1.0 + danger)
	var pulse := 0.5 + 0.5 * sin(_t * TAU)
	var a := b.low_hp_max_alpha * (0.35 + 0.65 * danger) * (0.4 + 0.6 * pulse)
	(rect.material as ShaderMaterial).set_shader_parameter("alpha", a)


## Current shader alpha (tests).
func current_alpha() -> float:
	return float((rect.material as ShaderMaterial).get_shader_parameter("alpha")) if rect.visible else 0.0
