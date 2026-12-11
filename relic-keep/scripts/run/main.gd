extends Node
## Main scene: switches between main menu, a run, and the game-over screen.

const MAIN_MENU := preload("res://scenes/ui/main_menu.tscn")
const RUN := preload("res://scenes/run/run.tscn")
const HUB := preload("res://scenes/hub/hub.tscn")
const GAME_OVER := preload("res://scenes/ui/game_over.tscn")
const TUTORIAL := preload("res://scenes/tutorial/tutorial.tscn")

var current: Node


func _ready() -> void:
	SettingsMenu.apply_saved()
	show_menu()


func show_menu() -> void:
	var menu := MAIN_MENU.instantiate()
	menu.start_pressed.connect(show_play)
	menu.tutorial_pressed.connect(show_tutorial)
	_swap(menu)


## U7: main menu Play -> tutorial the very first time (flag unset), else the hub.
func show_play() -> void:
	if MetaState.get_flag(Tutorial.FLAG):
		show_hub()
	else:
		show_tutorial()


func show_tutorial() -> void:
	var tut := TUTORIAL.instantiate()
	tut.finished.connect(func(_completed: bool) -> void: show_hub.call_deferred())
	_swap(tut)


func show_hub() -> void:
	var hub := HUB.instantiate()
	hub.run_requested.connect(func(hard: bool) -> void: start_run(hard))
	hub.tutorial_requested.connect(show_tutorial)
	_swap(hub)


func start_run(hard := false) -> void:
	GameState.start_new_run(hard and MetaState.get_flag(&"hard_act1_unlocked"))
	GameState.apply_start_kit() # S1
	var run := RUN.instantiate()
	run.run_finished.connect(show_game_over)
	run.hub_requested.connect(show_hub)
	_swap(run)


func show_game_over() -> void:
	var screen := GAME_OVER.instantiate()
	screen.new_run_pressed.connect(show_hub)
	screen.menu_pressed.connect(show_menu)
	_swap(screen)


func _swap(node: Node) -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	if current:
		current.queue_free()
	current = node
	add_child(node)
