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
## U6: credits overlay + version placeholder.
@onready var credits_button: Button = %CreditsButton
@onready var credits: CreditsScreen = %Credits
@onready var version_label: Label = %VersionLabel

## Shown when project setting application/config/version is empty.
@export var fallback_version := "0.1.0-dev"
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
	# U6: Credits sits right of Quit (A/D); W/S from it behave like from Quit.
	MenuNav.link([quit_button, credits_button], false)
	credits_button.focus_neighbor_top = credits_button.get_path_to(settings_button)
	credits_button.focus_neighbor_bottom = credits_button.get_path_to(start_button)
	credits_button.pressed.connect(credits.open)
	credits.closed.connect(credits_button.grab_focus)
	var ver := str(ProjectSettings.get_setting("application/config/version", ""))
	version_label.text = tr("MENU_VERSION") % (ver if ver != "" else fallback_version)
	var nav := MenuInput.attach(self, $Box, Callable(),
			func() -> bool: return not settings.visible and not credits.visible)
	var sync := func() -> void: nav.prompts.visible = not settings.visible and not credits.visible
	settings.visibility_changed.connect(sync)
	credits.visibility_changed.connect(sync)
	# M6: Codex right of Credits (Quit -> D -> Credits -> D -> Codex, wraps); W/S like from Quit.
	MenuNav.link([quit_button, credits_button, codex_button], false)
	codex_button.focus_neighbor_top = codex_button.get_path_to(settings_button)
	codex_button.focus_neighbor_bottom = codex_button.get_path_to(start_button)
	codex_button.pressed.connect(func() -> void: CodexScreen.open(self).closed.connect(codex_button.grab_focus))
	start_button.grab_focus()
