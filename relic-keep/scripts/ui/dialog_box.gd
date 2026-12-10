class_name DialogBox
extends CanvasLayer
## Modal dialog UI. Call `open(dialog_id)` (loads data/text/dialog/<id>.json) or `open_data(dict)`.
## Pauses the game while open. Advance with interact / attack / ui_accept; pressing while typing skips to full text.
## All strings are translation keys (tr()).

signal finished(choice_id: String)

const DIALOG_DIR := "res://data/text/dialog/"
@export var chars_per_second := 45.0

var is_open := false
var lines: Array = []
var choices: Array = []
var line_index := 0
var typing := false
var _was_paused := false
var _shown := 0.0
var _opened_frame := -1

@onready var panel: PanelContainer = $Panel
@onready var name_label: Label = $Panel/Margin/VBox/NameLabel
@onready var text_label: Label = $Panel/Margin/VBox/TextLabel
@onready var choice_box: VBoxContainer = $Panel/Margin/VBox/Choices
@onready var hint: Label = $Panel/Margin/VBox/Hint


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	panel.visible = false


static func load_dialog(dialog_id: String) -> Dictionary:
	var path := DIALOG_DIR + dialog_id + ".json"
	if not FileAccess.file_exists(path):
		push_warning("DialogBox: missing dialog " + path)
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}


func open(dialog_id: String) -> bool:
	return open_data(load_dialog(dialog_id))


func open_data(data: Dictionary) -> bool:
	lines = data.get("lines", [])
	choices = data.get("choices", [])
	if lines.is_empty() or is_open:
		return false
	is_open = true
	_opened_frame = Engine.get_process_frames()
	_was_paused = get_tree().paused
	get_tree().paused = true
	panel.visible = true
	line_index = -1
	_next_line()
	return true


func _show_line(i: int) -> void:
	var l: Dictionary = lines[i]
	name_label.text = tr(str(l.get("speaker", "")))
	text_label.text = tr(str(l.get("text", "")))
	text_label.visible_characters = 0
	_shown = 0.0
	typing = true
	hint.visible = true


func _next_line() -> void:
	line_index += 1
	if line_index < lines.size():
		_show_line(line_index)
	elif choices.is_empty():
		_close("")
	else:
		_show_choices()


func _show_choices() -> void:
	hint.visible = false
	for c: Dictionary in choices:
		var b := Button.new()
		b.text = tr(str(c.get("text", "")))
		b.pressed.connect(_close.bind(str(c.get("id", ""))))
		choice_box.add_child(b)
	choice_box.visible = true
	MenuNav.link(choice_box.get_children()) # U9: W/S cycles choices, E picks
	(choice_box.get_child(0) as Button).grab_focus()


func _process(delta: float) -> void:
	if typing:
		_shown += delta * chars_per_second
		text_label.visible_characters = int(_shown)
		if _shown >= text_label.text.length():
			_finish_typing()


func _finish_typing() -> void:
	typing = false
	text_label.visible_characters = -1


func _input(event: InputEvent) -> void:
	if not is_open or Engine.get_process_frames() == _opened_frame:
		return
	var pressed := false
	for a in [&"interact", &"attack", &"ui_accept"]:
		if event.is_action_pressed(a, false, true):
			pressed = true
	if not pressed:
		return
	get_viewport().set_input_as_handled()
	if typing:
		_finish_typing()
	elif choice_box.visible:
		var f := get_viewport().gui_get_focus_owner()
		if f is Button and choice_box.is_ancestor_of(f):
			(f as Button).pressed.emit()
		else:
			MenuNav.focus_first(choice_box) # U9: focus was lost (mouse) -> E refocuses first
	else:
		_next_line()


func _close(choice_id: String) -> void:
	is_open = false
	panel.visible = false
	choice_box.visible = false
	for c in choice_box.get_children():
		choice_box.remove_child(c)
		c.queue_free()
	get_tree().paused = _was_paused
	finished.emit(choice_id)
