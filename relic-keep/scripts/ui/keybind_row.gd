class_name KeybindRow
extends HBoxContainer
## U2: one row of the keybind menu: action name + keyboard button + gamepad button.

signal rebind_requested(action: StringName, pad: bool)

var action: StringName = &""

@onready var name_label: Label = $Name
@onready var key_button: Button = $Key
@onready var pad_button: Button = $Pad


func _ready() -> void:
	key_button.pressed.connect(func() -> void: rebind_requested.emit(action, false))
	pad_button.pressed.connect(func() -> void: rebind_requested.emit(action, true))


func setup(act: StringName) -> void:
	action = act
	name_label.text = "S_ACT_" + String(act).to_upper()
	refresh()


## Re-reads the current bindings; `waiting_pad` -1 = none, 0 = keyboard waits, 1 = gamepad waits.
func refresh(waiting_pad := -1) -> void:
	key_button.text = "…" if waiting_pad == 0 else _or_dash(InputPrompt.label_for(action, false))
	pad_button.text = "…" if waiting_pad == 1 else _or_dash(InputPrompt.label_for(action, true))


static func _or_dash(t: String) -> String:
	return t if t != "" else "-"
