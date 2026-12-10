class_name ConfirmBox
extends Control
## U6: reusable yes/no confirmation overlay (keyboard-only: A/D switch, E confirm, Q/Esc = No).
## Call ask(text); listen to confirmed / cancelled. "No" is focused first so E can't confirm by accident.

signal confirmed
signal cancelled

@onready var message: Label = %Message
@onready var no_button: Button = %NoButton
@onready var yes_button: Button = %YesButton

var nav: MenuInput


func _ready() -> void:
	visible = false
	no_button.pressed.connect(_cancel)
	yes_button.pressed.connect(func() -> void:
		hide()
		confirmed.emit())
	MenuNav.link([no_button, yes_button], false)
	for b: Button in [no_button, yes_button]:
		b.focus_neighbor_top = b.get_path_to(b)
		b.focus_neighbor_bottom = b.get_path_to(b)
	nav = MenuInput.attach(self, self, _cancel)


func ask(text: String) -> void:
	message.text = text
	show()
	no_button.grab_focus()


func _cancel() -> void:
	if not visible:
		return
	hide()
	cancelled.emit()
