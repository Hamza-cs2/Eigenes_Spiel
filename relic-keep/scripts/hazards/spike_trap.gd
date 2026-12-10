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

@export var rise_time := 0.08
@export var shake_px := 0.7

@onready var slot: Sprite2D = $Slot
@onready var sprite: Sprite2D = $Sprite
@onready var dust: CPUParticles2D = $Dust
@onready var glint: ColorRect = $Glint
@onready var player_hitbox: Hitbox = $PlayerHitbox
@onready var enemy_hitbox: Hitbox = $EnemyHitbox

var _tween: Tween
var _tex_h := 16.0
## Visible spike height in px (0 = fully inside the floor). Clipped at the floor line via region.
var spike_h := 0.0:
	set(v):
		spike_h = clampf(v, 0.0, _tex_h)
		if sprite == null:
			return
		sprite.visible = spike_h >= 1.0
		var h := maxf(1.0, roundf(spike_h))
		sprite.region_rect = Rect2(0, 0, sprite.texture.get_width(), h)
		sprite.position = Vector2(-sprite.texture.get_width() * 0.5, -h)


func _ready() -> void:
	_tex_h = float(sprite.texture.get_height())
	player_hitbox.damage = damage
	enemy_hitbox.damage = damage
	add_to_group("hazards")
	add_to_group("patrol_avoid") # enemies turn around before it while patrolling
	enemy_hitbox.source = self
	player_hitbox.source = self
	_set_state(State.HIDDEN)
	_t = randf() * hidden_time


func _physics_process(delta: float) -> void:
	_t -= delta
	if state == State.WARNING:
		var k := 0.5 + 0.5 * sin(_t * 50.0)
		slot.modulate = Color(1.0, 1.0 - 0.6 * k, 1.0 - 0.6 * k).lerp(Color(2.0, 0.3, 0.3), 0.6 + 0.4 * k)
		slot.position.x = randf_range(-shake_px, shake_px)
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
	if _tween:
		_tween.kill()
	slot.modulate = Color.WHITE
	slot.position.x = 0.0
	glint.visible = false
	if s == State.WARNING:
		dust.restart()
		dust.emitting = true
	if up:
		_tween = create_tween()
		_tween.tween_property(self, "spike_h", _tex_h, rise_time).from(2.0)
		_tween.tween_callback(_glint)
	elif s == State.HIDDEN:
		spike_h = 0.0
	else:
		spike_h = 0.0
	player_hitbox.set_active(up)
	enemy_hitbox.set_active(up)


func _glint() -> void:
	glint.visible = true
	glint.modulate.a = 1.0
	_tween = create_tween().set_loops(2)
	_tween.tween_property(glint, "modulate:a", 0.0, 0.15)
	_tween.tween_property(glint, "modulate:a", 1.0, 0.1)
