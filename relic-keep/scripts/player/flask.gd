class_name Flask
extends Node
## Healing flask drink logic (child of Player, scenes/player/flask.tscn). Press "flask": drinking takes
## Balance.flask_drink_time, movement is slowed, getting hit cancels it (charge lost), heal at the end.

signal drink_started
signal drink_finished
signal drink_cancelled

const HEAL_FX := preload("res://scenes/effects/flask_heal.tscn")
const SIP_FX := preload("res://scenes/effects/flask_sip.tscn")

## FIX6: sip droplets spawn here (from the player's feet; x is mirrored with facing).
@export var sip_offset := Vector2(4, -22)

var drinking := false
var _time_left := 0.0
var _sip_left := 0.0
## FIX6: number of sip effects spawned in the current/last drink (tests).
var sips := 0
var _player: Player


func _ready() -> void:
	_player = get_parent() as Player
	if _player:
		(_player.get_node("Hurtbox") as Hurtbox).hurt.connect(func(_info: DamageInfo) -> void: cancel())


func speed_mult() -> float:
	return Balance.get_default().flask_drink_speed if drinking else 1.0


func can_drink() -> bool:
	if drinking or _player == null or _player.dead or _player.input_locked:
		return false
	return not GameState.flask_disabled and GameState.flask_charges > 0 and GameState.hp < GameState.get_max_hp()


func start_drink() -> bool:
	if not can_drink() or not GameState.use_flask_charge():
		return false
	drinking = true
	_time_left = Balance.get_default().flask_drink_time
	sips = 0
	_sip()
	drink_started.emit()
	Audio.sfx("flask_drink", _player.global_position)
	return true


func cancel() -> void:
	if not drinking:
		return
	drinking = false
	Audio.sfx("flask_cancel")
	drink_cancelled.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("flask"):
		start_drink()


func _physics_process(delta: float) -> void:
	if not drinking:
		return
	if _player.dead:
		cancel()
		return
	_time_left -= delta
	_sip_left -= delta
	if _sip_left <= 0.0 and _time_left > 0.0:
		_sip()
	if _time_left <= 0.0:
		drinking = false
		GameState.heal_player(roundi(GameState.get_max_hp() * GameState.flask_heal_pct()))
		Effects.spawn(HEAL_FX, _player.global_position + Vector2(0, -10))
		Audio.sfx("flask_heal", _player.global_position)
		drink_finished.emit()


## FIX6: one burst of droplets at the mouth; schedules the next one.
func _sip() -> void:
	_sip_left = Balance.get_default().flask_sip_interval
	sips += 1
	var face := float(_player.facing) if _player.facing != 0 else 1.0
	Effects.spawn(SIP_FX, _player.global_position + Vector2(sip_offset.x * face, sip_offset.y), face < 0.0)
