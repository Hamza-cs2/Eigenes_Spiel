class_name OffHandUser
extends Node2D
## Child of the player (Node2D so off-hand hitboxes follow the player): instantiates GameState.off_hand.offhand_scene, forwards input, filters damage.

var current: OffHand = null
var _data: WeaponData = null
var _held := false


func _physics_process(delta: float) -> void:
	if GameState.off_hand != _data:
		_swap()
	if current == null:
		return
	var down := Input.is_action_pressed("offhand")
	var player := get_parent() as Node2D
	if down and not _held:
		current.on_press(player)
	elif not down and _held:
		current.on_release(player)
	elif down:
		current.on_hold(player, delta)
	_held = down


func _swap() -> void:
	if current:
		current.queue_free()
		current = null
	_held = false
	_data = GameState.off_hand
	if _data and _data.offhand_scene:
		current = _data.offhand_scene.instantiate() as OffHand
		if current:
			add_child(current)


func modify_incoming_damage(info: DamageInfo) -> DamageInfo:
	return current.modify_incoming_damage(info) if current else info


func is_busy() -> bool:
	return current != null and current.is_busy()


func speed_mult() -> float:
	return current.speed_mult() if current else 1.0
