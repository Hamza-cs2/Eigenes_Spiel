extends OffHand
## Test off-hand: while held, halves damage from the front.

@export var frontal_mult := 0.5
var held := false


func on_press(_player: Node2D) -> void:
	held = true


func on_release(_player: Node2D) -> void:
	held = false


func modify_incoming_damage(info: DamageInfo) -> DamageInfo:
	if not held:
		return info
	var player := get_parent().get_parent() as Node2D
	var facing: int = player.get("facing") if player and player.get("facing") != null else 1
	var from_front := signf(info.origin.x - player.global_position.x) == float(facing)
	if from_front:
		info.amount = maxi(1, roundi(info.amount * frontal_mult))
	return info


## FIX4: shop power (front block only, no parry; can't move slower while held).
func power_score(bal: Balance, _weapon: WeaponData) -> float:
	return block_score(bal, frontal_mult, 1.0, 0.0, 0.0, 0.0)
