class_name RelicBarrierSkill
extends Skill
## Bubble that follows the player and absorbs the next `absorb_amount` damage (Player._on_hurt
## calls absorb() on every node in group "player_barrier"). Breaks when used up or after `max_duration`.

@export var absorb_amount := 30
@export var max_duration := 12.0
@export var tint := Color(1.0, 0.85, 0.35, 0.6)
@export var break_fx: PackedScene

@onready var bubble: Sprite2D = $Bubble

var remaining := 0
var _player: Node2D
var _age := 0.0
var _broken := false


func activate(player: Node2D) -> void:
	_player = player
	# A new barrier replaces an old one instead of stacking.
	for b in get_tree().get_nodes_in_group("player_barrier"):
		if b != self and b.has_method("pop"):
			b.pop(false)
	remaining = absorb_amount
	add_to_group("player_barrier")
	bubble.modulate = tint
	global_position = player.global_position
	Audio.sfx("skill_barrier", global_position)


## Takes damage out of `amount`; returns what is left for the player.
func absorb(amount: int) -> int:
	if _broken or amount <= 0:
		return amount
	var used := mini(amount, remaining)
	remaining -= used
	GameState.spawn_damage_number(global_position + Vector2(0, -28), used, Color(1.0, 0.85, 0.35))
	if remaining <= 0:
		pop(true)
	else:
		bubble.modulate = Color(1, 1, 1, 0.9)
		create_tween().tween_property(bubble, "modulate", tint, 0.15)
	return amount - used


func pop(with_fx := true) -> void:
	if _broken:
		return
	_broken = true
	remove_from_group("player_barrier")
	if with_fx:
		Audio.sfx("skill_barrier_break", global_position)
		if break_fx:
			Effects.spawn(break_fx, global_position + Vector2(0, -10))
	finished.emit()


func _physics_process(delta: float) -> void:
	if _broken:
		return
	if not is_instance_valid(_player) or ("dead" in _player and _player.dead):
		pop(false)
		return
	global_position = _player.global_position
	_age += delta
	if _age >= max_duration:
		pop(true)
