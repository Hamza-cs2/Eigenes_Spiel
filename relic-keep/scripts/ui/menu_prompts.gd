class_name MenuPrompts
extends HBoxContainer
## U9: bottom-right prompt bar for menus: "[E] Confirm  [Q] Back" (keys follow the last used device).
## Built from two InputPrompt scenes (actions ui_accept / ui_cancel).

@export var show_confirm := true
@export var show_back := true
@export var confirm_key := "NAV_CONFIRM"
@export var back_key := "NAV_BACK"

@onready var confirm: InputPrompt = $Confirm
@onready var back: InputPrompt = $Back


func _ready() -> void:
	confirm.text_after = tr(confirm_key)
	back.text_after = tr(back_key)
	confirm.visible = show_confirm
	back.visible = show_back
