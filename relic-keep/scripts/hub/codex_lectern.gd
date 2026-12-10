class_name CodexLectern
extends Npc
## M6: hub lectern. Interact (E) opens the Codex screen instead of a dialog.

var screen: CodexScreen


func _ready() -> void:
	super._ready()
	prompt.text_before = tr("CX_READ")


func talk() -> bool:
	if _is_talking():
		return false
	screen = CodexScreen.open(self)
	screen.tree_exited.connect(func() -> void: prompt.visible = player_inside)
	prompt.visible = false
	return true


func _is_talking() -> bool:
	return screen != null and is_instance_valid(screen)
