class_name IcePatch
extends Area2D
## B3: slippery floor patch (32x8, origin = floor center). While the player overlaps it, accel/friction drop (Player.ice_contacts).
## Layer 0, Mask 2 (Player). Disappears after `lifetime` (0 = permanent).

@export var lifetime := 3.0

var _touching: Array[Player] = []


func _ready() -> void:
	add_to_group("hazards")
	add_to_group("ice_patches")
	body_entered.connect(_on_enter)
	body_exited.connect(_on_exit)
	if lifetime <= 0.0: # R4: 0 = permanent (IceFloor)
		return
	var tw := create_tween()
	tw.tween_interval(maxf(lifetime - 0.5, 0.0))
	tw.tween_property(self, "modulate:a", 0.0, 0.5)
	tw.tween_callback(queue_free)


func _on_enter(b: Node2D) -> void:
	if b is Player and not _touching.has(b):
		_touching.append(b)
		b.ice_contacts += 1


func _on_exit(b: Node2D) -> void:
	if b is Player and _touching.has(b):
		_touching.erase(b)
		b.ice_contacts = maxi(b.ice_contacts - 1, 0)


func _exit_tree() -> void:
	for p in _touching:
		if is_instance_valid(p):
			p.ice_contacts = maxi(p.ice_contacts - 1, 0)
