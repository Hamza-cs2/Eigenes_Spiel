class_name ThrowingKnives
extends OffHandLauncher
## W6 off-hand: tap = throw a knife (uses 1 charge). Charges regenerate one at a time.
## Joins group "offhand_charges" so the HUD widget (scenes/ui/hud_widgets/50_knives.tscn) can show it.

signal charges_changed(charges: int, max_charges: int)

@export var max_charges := 3
## Seconds to regenerate one charge.
@export var regen_time := 2.5
@export var throw_cooldown := 0.15
@export var regen_sfx := "knife_regen"

var charges := 0
var _regen := 0.0
var _cd := 0.0


func _ready() -> void:
	add_to_group("offhand_charges")
	charges = max_charges


func on_press(player: Node2D) -> void:
	try_throw(player)


## Throws one knife if a charge is ready. Returns the projectile or null.
func try_throw(player: Node2D = null) -> Projectile:
	if player == null:
		player = get_player()
	if charges <= 0 or _cd > 0.0 or not can_act(player):
		return null
	charges -= 1
	_cd = throw_cooldown
	charges_changed.emit(charges, max_charges)
	return launch(player)


## 0..1 progress of the charge currently regenerating (0 when full).
func regen_progress() -> float:
	return 0.0 if charges >= max_charges else clampf(_regen / regen_time, 0.0, 1.0)


func _physics_process(delta: float) -> void:
	_cd = maxf(_cd - delta, 0.0)
	if charges >= max_charges:
		_regen = 0.0
		return
	_regen += delta
	if _regen >= regen_time:
		_regen -= regen_time
		charges += 1
		charges_changed.emit(charges, max_charges)
		if regen_sfx != "":
			Audio.sfx(regen_sfx)


func sustained_shots_per_second() -> float:
	return 1.0 / maxf(regen_time, 0.05)


func burst_shots() -> int:
	return max_charges
