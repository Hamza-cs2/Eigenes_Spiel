class_name Blacksmith
extends Npc
## Hub NPC: interacting opens the perm-upgrade shop instead of a dialog.

const MENU_SCENE := preload("res://scenes/ui/blacksmith_menu.tscn")

var menu: BlacksmithMenu


func talk() -> bool:
	if menu != null and is_instance_valid(menu):
		return false
	menu = MENU_SCENE.instantiate() as BlacksmithMenu
	get_tree().root.add_child(menu)
	menu.tree_exited.connect(_mark_closed)
	prompt.visible = false
	bark_label.visible = false # L3
	return true


func _is_talking() -> bool:
	return menu != null and is_instance_valid(menu)
