extends CanvasLayer
## Esc pauses and shows the inventory (InventoryPanel scene - the same one the I screen uses):
## weapons (coming later), relics (max 3), backpack (1 spare relic) and upgrades.
## "Abandon Run" ends the run (counts as a death - permadeath).

signal abandon_requested

@onready var resume_button: Button = %ResumeButton
@onready var abandon_button: Button = %AbandonButton
@onready var inventory: InventoryPanel = %Inventory


func _ready() -> void:
	visible = false
	resume_button.pressed.connect(_toggle)
	abandon_button.pressed.connect(func() -> void:
		get_tree().paused = false
		visible = false
		abandon_requested.emit())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if get_tree().paused and not visible:
			return # another menu (upgrade choice) has the game paused
		_toggle()
		get_viewport().set_input_as_handled()


func _toggle() -> void:
	visible = not visible
	get_tree().paused = visible
	if visible:
		inventory.refresh()
		resume_button.grab_focus()
