extends Control
## Placeholder ending after the act-3 boss. Continue starts the next loop (handled by Run).

signal continue_pressed

@onready var loop_label: Label = %LoopLabel
@onready var continue_button: Button = %ContinueButton


func _ready() -> void:
	Audio.music("ending")
	loop_label.text = tr("END_LOOP") % (GameState.loop + 1)
	continue_button.pressed.connect(continue_pressed.emit)
	MenuInput.attach(self, $Box)
	continue_button.grab_focus()
