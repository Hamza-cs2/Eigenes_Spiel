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


## FIX4: power score for shop prices (see WeaponData.power_score). < 0 = unknown -> the weapon's
## hand-set `price` is used. Called on a fresh, un-added instance (no _ready): read @exports only.
func power_score(_bal: Balance, _weapon: WeaponData) -> float:
	return -1.0


## FIX4: shared score for blocking off-hands (shield, buckler). All weights in balance.gd.
static func block_score(bal: Balance, front_mult: float, held_speed: float, parry_window: float, stun: float, reflect: float) -> float:
	return bal.offhand_block_weight * (1.0 - front_mult) + bal.offhand_move_weight * held_speed \
		+ bal.offhand_parry_window_weight * parry_window + bal.offhand_stun_weight * stun + bal.offhand_reflect_weight * reflect
