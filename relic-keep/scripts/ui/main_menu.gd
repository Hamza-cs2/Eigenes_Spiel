extends Control

signal start_pressed

@onready var start_button: Button = %StartButton
@onready var settings_button: Button = %SettingsButton
@onready var settings: SettingsMenu = %Settings
@onready var quit_button: Button = %QuitButton
@onready var best_label: Label = %BestLabel


func _ready() -> void:
	Audio.music("menu")
	start_button.pressed.connect(start_pressed.emit)
	settings_button.pressed.connect(func() -> void: settings.show())
	settings.closed.connect(settings_button.grab_focus)
	quit_button.pressed.connect(get_tree().quit)
	best_label.text = tr("MENU_BEST") % [GameState.best_depth, GameState.runs_played]
	MenuNav.link([start_button, settings_button, quit_button])
	var nav := MenuInput.attach(self, $Box, Callable(), func() -> bool: return not settings.visible)
	settings.visibility_changed.connect(func() -> void: nav.prompts.visible = not settings.visible)
	start_button.grab_focus()
