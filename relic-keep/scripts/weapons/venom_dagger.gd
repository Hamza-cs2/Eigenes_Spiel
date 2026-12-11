class_name VenomDagger
extends ParryDagger
## W10: parry dagger variant tuned for a quick stab (tiny parry window); stab + riposte apply `hit_statuses`.

@export var hit_statuses: Array[StatusData] = []


func _ready() -> void:
	super()
	for hb: Hitbox in [riposte_hitbox, stab_hitbox]:
		hb.statuses = hit_statuses.duplicate()


func _hit_status_count() -> int:
	return hit_statuses.size()
