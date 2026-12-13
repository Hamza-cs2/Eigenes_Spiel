class_name ParryDagger
extends OffHand
## Off-hand parry dagger: tap = parry window; a hit in the window is negated -> riposte.
## No hit -> quick stab at the end of the window.

enum State { IDLE, PARRY, RIPOSTE, STAB }

@export var parry_window := 0.25
@export var riposte_mult := 3.0
@export var riposte_active := 0.15
@export var iframes := 0.4
@export var stun_time := 1.0
@export var stab_mult := 0.6
@export var stab_active := 0.1
@export var cooldown := 0.6
@export var riposte_fx: PackedScene

var state := State.IDLE
var _timer := 0.0
var _cd := 0.0
var _stun: StatusData = preload("res://data/statuses/stun.tres")

@onready var pivot: Node2D = $Pivot
@onready var riposte_hitbox: Hitbox = $Pivot/RiposteHitbox
@onready var stab_hitbox: Hitbox = $Pivot/StabHitbox


func _ready() -> void:
	for hb in [riposte_hitbox, stab_hitbox]:
		hb.set_active(false)
		hb.hit_landed.connect(_on_hit_landed.bind(hb))


func on_press(player: Node2D) -> void:
	if state != State.IDLE or _cd > 0.0:
		return
	state = State.PARRY
	_timer = parry_window
	_cd = cooldown
	_face(player)


func is_busy() -> bool:
	return state != State.IDLE


func _physics_process(delta: float) -> void:
	_cd = maxf(_cd - delta, 0.0)
	if state == State.IDLE:
		return
	_timer -= delta
	if _timer > 0.0:
		return
	match state:
		State.PARRY:
			_start_attack(stab_hitbox, stab_mult, State.STAB, stab_active, false)
		_:
			_end()


func modify_incoming_damage(info: DamageInfo) -> DamageInfo:
	if state != State.PARRY:
		return info
	info.amount = 0
	info.knockback = 0.0
	var player := get_parent().get_parent() as Node2D
	if is_instance_valid(info.source):
		var st = info.source.get("status")
		if st != null and st.has_method("apply"):
			var stun: StatusData = _stun.duplicate()
			stun.duration = stun_time
			st.apply(stun, 1)
	var inv = player.get("invincible_timer")
	if inv is Timer:
		inv.start(iframes)
	Audio.sfx("parry", player.global_position)
	GameState.hitstop(Balance.get_default().hitstop_parry) # G4
	GameState.slowmo(Balance.get_default().parry_slowmo_scale, Balance.get_default().parry_slowmo_time) # juice
	Effects.screen_flash(Color.WHITE, 0.6)
	if player.has_method("shake"):
		player.shake(Balance.get_default().shake_parry)
	_start_attack(riposte_hitbox, riposte_mult, State.RIPOSTE, riposte_active, true)
	if riposte_fx:
		Effects.spawn(riposte_fx, player.global_position + Vector2(_dir(player) * 12, -10), _dir(player) < 0)
	return info


func _start_attack(hb: Hitbox, mult: float, new_state: State, time: float, crit: bool) -> void:
	var player := get_parent().get_parent() as Node2D
	_face(player)
	state = new_state
	_timer = time
	hb.source = player
	hb.damage = roundi(GameState.get_stat("damage") * mult)
	hb.is_crit = crit
	hb.set_active(true)


func _end() -> void:
	riposte_hitbox.set_active(false)
	stab_hitbox.set_active(false)
	state = State.IDLE


func _on_hit_landed(_hurtbox: Hurtbox, hb: Hitbox) -> void:
	GameState.on_player_dealt_damage(hb.damage)


func _dir(player: Node2D) -> int:
	var f = player.get("facing")
	return int(f) if f != null else 1


func _face(player: Node2D) -> void:
	pivot.scale.x = float(_dir(player))


## FIX4: shop power = stab DPS + parry/riposte value (weights in balance.gd).
func power_score(bal: Balance, _weapon: WeaponData) -> float:
	var stab_dps := stab_mult / maxf(stab_active + cooldown, 0.05)
	return bal.offhand_stab_weight * stab_dps / maxf(bal.weapon_ref_dps, 0.01) \
		+ bal.offhand_parry_window_weight * parry_window + bal.offhand_riposte_weight * riposte_mult \
		+ bal.offhand_stun_weight * stun_time + bal.offhand_iframes_weight * iframes \
		+ bal.weapon_status_value * _hit_status_count()


## Statuses every stab/riposte applies (VenomDagger overrides).
func _hit_status_count() -> int:
	return 0
