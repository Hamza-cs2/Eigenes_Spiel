class_name SpikeTrap
extends Node2D
## Floor spike trap, 16x8: hidden -> warning (flash) -> up -> hidden. Hurts player and enemies while up.

enum State { HIDDEN, WARNING, UP }

@export var hidden_time := 1.6
@export var warning_time := 0.4
@export var up_time := 0.6
@export var damage := 12

var state: State = State.HIDDEN
var _t := 0.0

@onready var sprite: Sprite2D = $Sprite
@onready var player_hitbox: Hitbox = $PlayerHitbox
@onready var enemy_hitbox: Hitbox = $EnemyHitbox


func _ready() -> void:
	player_hitbox.damage = damage
	enemy_hitbox.damage = damage
	add_to_group("hazards")
	enemy_hitbox.source = self
	player_hitbox.source = self
	_set_state(State.HIDDEN)
	_t = randf() * hidden_time


func _physics_process(delta: float) -> void:
	_t -= delta
	if state == State.WARNING:
		sprite.modulate.a = 0.35 + 0.65 * float(int(_t * 20.0) % 2)
	if _t > 0.0:
		return
	match state:
		State.HIDDEN: _set_state(State.WARNING)
		State.WARNING: _set_state(State.UP)
		State.UP: _set_state(State.HIDDEN)


func _set_state(s: State) -> void:
	state = s
	var up := s == State.UP
	_t = [hidden_time, warning_time, up_time][s]
	sprite.visible = s != State.HIDDEN
	sprite.modulate.a = 1.0
	sprite.scale.y = 1.0 if up else 0.4
	player_hitbox.set_active(up)
	enemy_hitbox.set_active(up)
