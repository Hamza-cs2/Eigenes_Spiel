class_name CollapseWarning
extends CanvasLayer
## HUD-independent warning: red edge vignette + screen shake pulses when the collapse front is close.

@export var warn_distance := 200.0
@export var pulse_interval := 0.6
@export var max_alpha := 0.8

var intensity := 0.0
var _pulse := 0.0

@onready var vignette: ColorRect = $Vignette


func _ready() -> void:
	vignette.modulate.a = 0.0


## distance = px between the front and the player (negative/NaN = no player).
func update_distance(distance: float, delta: float) -> void:
	intensity = clampf(1.0 - distance / warn_distance, 0.0, 1.0)
	vignette.modulate.a = intensity * max_alpha
	if intensity <= 0.0:
		_pulse = 0.0
		return
	_pulse -= delta
	if _pulse <= 0.0:
		_pulse = pulse_interval
		var player := get_tree().get_first_node_in_group("player")
		if player and player.has_method("shake"):
			player.shake(1.0 + 3.0 * intensity)
