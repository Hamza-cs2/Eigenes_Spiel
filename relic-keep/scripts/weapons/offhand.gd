class_name OffHand
extends Node2D
## Base class for off-hand behaviours (shield, dagger, knives...). Override the virtuals.


## Off-hand button pressed.
func on_press(_player: Node2D) -> void:
	pass


## Off-hand button released.
func on_release(_player: Node2D) -> void:
	pass


## Called every physics frame while the button is held.
func on_hold(_player: Node2D, _delta: float) -> void:
	pass


## Lets the off-hand change incoming damage (e.g. shield block). Return the (modified) info.
func modify_incoming_damage(info: DamageInfo) -> DamageInfo:
	return info


## True while the off-hand action is running (player should not start other actions).
func is_busy() -> bool:
	return false


## Player speed multiplier while this off-hand is active (shield slows you).
func speed_mult() -> float:
	return 1.0
