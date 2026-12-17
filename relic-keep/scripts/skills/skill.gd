class_name Skill
extends Node2D
## Base of every skill scene. The SkillCaster instances it at the player and calls activate().
## Override activate(); emit `finished` when done (the base frees itself afterwards).

signal finished


## Called once after the skill was added to the tree at the player's position.
func activate(_player: Node2D) -> void:
	finished.emit()


func _ready() -> void:
	finished.connect(queue_free)


## Playtest 5: deployables (turret, bear trap) drop onto the ground below instead of hanging in the
## air when cast mid-jump. Ray down up to max_drop px against World + Platforms + Ledges.
func snap_to_ground(max_drop := 400.0) -> void:
	if not is_inside_tree():
		return
	var from := global_position + Vector2(0, -2)
	var q := PhysicsRayQueryParameters2D.create(from, from + Vector2(0, max_drop), 1 | 64 | 128)
	var hit := get_world_2d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		global_position = (hit.position as Vector2).round()
