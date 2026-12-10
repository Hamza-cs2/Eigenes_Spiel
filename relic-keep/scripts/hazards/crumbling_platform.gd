class_name CrumblingPlatform
extends StaticBody2D
## R3 Ossuary: one-way platform piece (layer 7, 16 px wide, origin = top centre of the tile).
## Player stands on it -> shakes for `shake_time` -> falls / fades and stops colliding ->
## comes back after `respawn_time`.

enum State { IDLE, SHAKING, FALLEN }

@export var shake_time := 0.5
@export var respawn_time := 4.0
@export var shake_px := 1.0
@export var fall_distance := 24.0

var state := State.IDLE
var _t := 0.0
var _tween: Tween

@onready var sprite: Sprite2D = $Sprite
@onready var shape: CollisionShape2D = $CollisionShape2D
@onready var sensor: Area2D = $Sensor
@onready var _sprite_home := sprite.position


func _ready() -> void:
	add_to_group("hazards")
	add_to_group("crumbling_platforms")


func _physics_process(delta: float) -> void:
	match state:
		State.IDLE:
			if _player_on_top():
				_set_state(State.SHAKING)
		State.SHAKING:
			_t -= delta
			sprite.position = _sprite_home + Vector2(randf_range(-shake_px, shake_px), 0)
			if _t <= 0.0:
				_set_state(State.FALLEN)
		State.FALLEN:
			_t -= delta
			if _t <= 0.0:
				_set_state(State.IDLE)


func _player_on_top() -> bool:
	for b in sensor.get_overlapping_bodies():
		if b is Player and (b as Player).is_on_floor() and (b as Player).global_position.y <= global_position.y + 1.0:
			return true
	return false


func _set_state(s: State) -> void:
	state = s
	if _tween:
		_tween.kill()
	match s:
		State.IDLE:
			shape.set_deferred("disabled", false)
			sprite.position = _sprite_home
			sprite.modulate = Color(1, 1, 1, 0)
			_tween = create_tween()
			_tween.tween_property(sprite, "modulate:a", 1.0, 0.3)
		State.SHAKING:
			_t = shake_time
		State.FALLEN:
			_t = respawn_time
			shape.set_deferred("disabled", true)
			_tween = create_tween().set_parallel()
			_tween.tween_property(sprite, "position:y", _sprite_home.y + fall_distance, 0.4).set_ease(Tween.EASE_IN)
			_tween.tween_property(sprite, "modulate:a", 0.0, 0.4)
