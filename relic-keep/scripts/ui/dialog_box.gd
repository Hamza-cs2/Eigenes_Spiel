class_name DialogBox
extends CanvasLayer
## Modal dialog UI. Call `open(dialog_id)` (loads data/text/dialog/<id>.json) or `open_data(dict)`.
## Pauses the game while open. Advance with interact / attack / ui_accept; pressing while typing skips to full text.
## All strings are translation keys (tr()).

signal finished(choice_id: String)

const DIALOG_DIR := "res://data/text/dialog/"
const ADVANCE_ACTIONS: Array[StringName] = [&"interact", &"attack", &"ui_accept"]
@export var chars_per_second := 45.0
## FIX2: after the closing key press the dialog waits (hidden, paused) for that key's release,
## at most this long.
@export var close_release_timeout := 1.0

var is_open := false
var lines: Array = []
var choices: Array = []
var line_index := 0
var typing := false
var _was_paused := false
var _shown := 0.0
var _opened_frame := -1
var _closing := false
var _closing_choice := ""
var _closing_wait := 0.0
## Actions of the key press being handled right now / of the press that closed the dialog.
var _press_actions: Array[StringName] = []
var _closing_actions: Array[StringName] = []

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
	if _closing:
		_closing_wait += delta
		if _closing_wait >= close_release_timeout:
			_finish_close()
		return
	if typing:
		_shown += delta * chars_per_second
		text_label.visible_characters = int(_shown)
		if _shown >= text_label.text.length():
			_finish_typing()


func _finish_typing() -> void:
	typing = false
	text_label.visible_characters = -1


func _input(event: InputEvent) -> void:
	if _closing:
		# FIX2: swallow everything until the closing key is let go.
		get_viewport().set_input_as_handled()
		for a in _closing_actions:
			if event.is_action_released(a):
				_finish_close()
				return
		return
	if not is_open or Engine.get_process_frames() == _opened_frame:
		return
	var pressed := false
	for a in ADVANCE_ACTIONS:
		if event.is_action_pressed(a, false, true):
			pressed = true
	if not pressed:
		return
	get_viewport().set_input_as_handled()
	_press_actions.clear()
	for a in ADVANCE_ACTIONS:
		if event.is_action(a):
			_press_actions.append(a)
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
	_press_actions.clear()


## True while the key that closed the dialog (E / attack / accept) is still held down.
func _closing_key_held() -> bool:
	for a in _closing_actions:
		if Input.is_action_pressed(a):
			return true
	return false


func _close(choice_id: String) -> void:
	panel.visible = false
	choice_box.visible = false
	for c in choice_box.get_children():
		choice_box.remove_child(c)
		c.queue_free()
	# FIX2: the key press that closed the dialog is used up. Stay open (hidden, game paused) until
	# it is released, so the same press can't re-trigger interact (NPC, doors, pedestals, attack).
	_closing_choice = choice_id
	_closing_actions = _press_actions.duplicate()
	_closing = true
	_closing_wait = 0.0
	if not _closing_key_held():
		_finish_close()


func _finish_close() -> void:
	_closing = false
	is_open = false
	get_tree().paused = _was_paused
	finished.emit(_closing_choice)
