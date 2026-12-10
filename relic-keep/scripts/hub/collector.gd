class_name Collector
extends Npc
## Hub NPC: interacting opens the blueprint unlock menu instead of a dialog.

const MENU_SCENE := preload("res://scenes/ui/collector_menu.tscn")

var menu: CollectorMenu


func talk() -> bool:
	if menu != null and is_instance_valid(menu):
		return false
	menu = MENU_SCENE.instantiate() as CollectorMenu
	get_tree().root.add_child(menu)
	menu.tree_exited.connect(func() -> void: prompt.visible = player_inside)
	prompt.visible = false
	return true


func _is_talking() -> bool:
	return menu != null and is_instance_valid(menu)
