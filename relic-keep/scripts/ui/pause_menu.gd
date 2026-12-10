extends CanvasLayer
## Esc pauses and shows the inventory (InventoryPanel scene - the same one the I screen uses):
## weapons (coming later), relics (max 3), backpack (1 spare relic) and upgrades.
## "Abandon Run" ends the run (counts as a death - permadeath).

signal abandon_requested

@onready var resume_button: Button = %ResumeButton
@onready var settings_button: Button = %SettingsButton
@onready var settings: SettingsMenu = %Settings
@onready var abandon_button: Button = %AbandonButton
@onready var inventory: InventoryPanel = %Inventory
@onready var codex_button: Button = %CodexButton # M6

var codex: CodexScreen


func _ready() -> void:
	visible = false
	resume_button.pressed.connect(_toggle)
	settings_button.pressed.connect(func() -> void: settings.show())
	settings.closed.connect(settings_button.grab_focus)
	abandon_button.pressed.connect(func() -> void:
		get_tree().paused = false
		visible = false
		abandon_requested.emit())
	# U9: W/S cycles the column, D jumps into the inventory buttons, Q/Esc resumes.
	codex_button.pressed.connect(func() -> void:
		codex = CodexScreen.open(self)
		codex.closed.connect(codex_button.grab_focus))
	MenuNav.link([resume_button, settings_button, abandon_button, codex_button])
	var nav := MenuInput.attach(self, self, _toggle, func() -> bool: return not settings.visible)
	settings.visibility_changed.connect(func() -> void: nav.prompts.visible = not settings.visible)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if settings.visible or is_instance_valid(codex):
			return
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
