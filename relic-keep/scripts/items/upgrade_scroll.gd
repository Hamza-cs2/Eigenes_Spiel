class_name UpgradeScroll
extends Area2D
## Scroll of Power: lies somewhere in the level. Touch it -> purple burst, the game pauses and you
## choose 1 of 3 upgrades (UpgradeChoice menu). Permanent for this run. Layer 6, mask 2.
## In group "upgrade_scrolls" so the map can show it (once you've visited its room).

var upgrade: Dictionary
var _time := 0.0
var _taken := false

@onready var icon: Sprite2D = $Icon
@onready var label: Label = $Label


func _ready() -> void:
	add_to_group("upgrade_scrolls")
	label.text = "Scroll of Power"
	body_entered.connect(func(b: Node2D) -> void:
		if b is Player and not _taken:
			_taken = true
			remove_from_group("upgrade_scrolls")
			Effects.spawn(Effects.SCROLL_BURST, global_position + Vector2(0, -12))
			Audio.sfx("pickup", global_position)
			var menu := get_tree().get_first_node_in_group("upgrade_choice")
			if menu:
				menu.call_deferred("open")
			else:
				GameState.apply_scroll(GameState.roll_upgrade_options(1)[0])
			queue_free())


func _process(delta: float) -> void:
	_time += delta
	icon.position.y = -12.0 + sin(_time * 3.0) * 2.0
	icon.rotation = sin(_time * 1.7) * 0.08
