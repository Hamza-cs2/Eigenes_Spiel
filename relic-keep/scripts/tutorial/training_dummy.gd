class_name TrainingDummy
extends StaticBody2D
## Tutorial target: takes hits (flash + wobble + damage number), never attacks, never dies.
## Body: layer 3 (Enemies, so skills/projectiles hit it), mask 0. Hurtbox mask 4 (PlayerAttack).

signal hit(info: DamageInfo)

## Wobble angle (radians) on a hit; heavy hits wobble this much x2.
@export var wobble := 0.25
@export var flash_color := Color(2.0, 2.0, 2.0)

var hits := 0
var heavy_hits := 0

var _tween: Tween

@onready var sprite: Sprite2D = $Sprite
@onready var hurtbox: Hurtbox = $Hurtbox


func _ready() -> void:
	add_to_group("training_dummies")
	hurtbox.hurt.connect(_on_hurt)


func _on_hurt(info: DamageInfo) -> void:
	hits += 1
	if info.is_heavy:
		heavy_hits += 1
	GameState.spawn_damage_number(global_position + Vector2(0, -34), info.amount,
			Color(1, 0.6, 0.2) if info.is_heavy else Color.WHITE)
	var dir := 1.0 if info.origin.x <= global_position.x else -1.0
	if _tween:
		_tween.kill()
	sprite.modulate = flash_color
	sprite.rotation = 0.0
	_tween = create_tween()
	_tween.tween_property(sprite, "rotation", dir * wobble * (2.0 if info.is_heavy else 1.0), 0.06)
	_tween.parallel().tween_property(sprite, "modulate", Color.WHITE, 0.15)
	_tween.tween_property(sprite, "rotation", 0.0, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	hit.emit(info)


## Status DoT (burn from the fire bomb etc.) – only a number, no reaction.
func apply_status_damage(amount: int, tint: Color) -> void:
	GameState.spawn_damage_number(global_position + Vector2(0, -34), amount, tint)
