extends CanvasLayer
## Inventory screen: press I (or LB) to open/close, Esc also closes. Pauses the game.
## Lives in run.tscn (group "inventory_screen"). process_mode = Always so it works while paused.
## Also opens in SWAP mode when you tap E on a relic while all slots are full (ItemPickup.take).

@onready var panel: InventoryPanel = %InventoryPanel
@onready var title: Label = %Title


func _ready() -> void:
	add_to_group("inventory_screen")
	visible = false
	panel.swap_finished.connect(func(_replaced: bool) -> void: close())
	MenuInput.attach(self, self, close) # U9: Q / Esc / B closes (swap mode = cancel)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("inventory"):
		if visible:
			close()
		elif not get_tree().paused: # another menu has the game paused
			open()
		get_viewport().set_input_as_handled()
	elif visible and event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()


func open() -> void:
	title.text = tr("INV_TITLE")
	panel.refresh()
	_show()


## "Which relic should this one replace?"
func open_swap(pickup: ItemPickup) -> void:
	if visible or get_tree().paused or not is_instance_valid(pickup):
		return
	title.text = tr("INV_TITLE_SWAP")
	panel.show_swap(pickup)
	_show()


func close() -> void:
	visible = false
	get_tree().paused = false


func _show() -> void:
	visible = true
	get_tree().paused = true
	var b := panel.first_button()
	if b:
		b.grab_focus()
