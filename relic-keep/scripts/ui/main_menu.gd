extends Control

signal start_pressed
## U7: replay the tutorial.
signal tutorial_pressed

@onready var start_button: Button = %StartButton
@onready var tutorial_button: Button = %TutorialButton
@onready var settings_button: Button = %SettingsButton
@onready var settings: SettingsMenu = %Settings
@onready var quit_button: Button = %QuitButton
@onready var best_label: Label = %BestLabel
@onready var codex_button: Button = %CodexButton # M6


func _ready() -> void:
	Audio.music("menu")
	start_button.pressed.connect(start_pressed.emit)
	tutorial_button.pressed.connect(tutorial_pressed.emit)
	settings_button.pressed.connect(func() -> void: settings.show())
	settings.closed.connect(settings_button.grab_focus)
	quit_button.pressed.connect(get_tree().quit)
	best_label.text = tr("MENU_BEST") % [GameState.best_depth, GameState.runs_played]
	MenuNav.link([start_button, settings_button, quit_button])
	# U7: Tutorial sits right of Start (A/D), W/S from it behave like from Start.
	MenuNav.link([start_button, tutorial_button], false)
	tutorial_button.focus_neighbor_top = tutorial_button.get_path_to(quit_button)
	tutorial_button.focus_neighbor_bottom = tutorial_button.get_path_to(settings_button)
	var nav := MenuInput.attach(self, $Box, Callable(), func() -> bool: return not settings.visible)
	settings.visibility_changed.connect(func() -> void: nav.prompts.visible = not settings.visible)
	# M6: Codex sits right of Quit (A/D), like Tutorial next to Start.
	codex_button.pressed.connect(func() -> void: CodexScreen.open(self).closed.connect(codex_button.grab_focus))
	MenuNav.link([quit_button, codex_button], false)
	codex_button.focus_neighbor_top = codex_button.get_path_to(settings_button)
	codex_button.focus_neighbor_bottom = codex_button.get_path_to(start_button)
	start_button.grab_focus()
