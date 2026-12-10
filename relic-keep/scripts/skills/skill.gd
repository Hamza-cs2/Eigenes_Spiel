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
