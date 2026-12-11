class_name EndingScreen
extends CanvasLayer
## B7: ending after the act-3 boss. Typewrites the lore lines (E / interact = finish line / next line),
## then shows clear time and "Continue to Loop N" / "Return to hub". Run handles both signals.

signal continue_pressed
signal hub_pressed

## Lore CSV keys shown one after another.
@export var line_keys: PackedStringArray = ["LORE_ENDING_1", "LORE_ENDING_2", "LORE_ENDING_3"]
## L3: data/text/dialog/<id>.json (DialogPicker variants by loop) replaces line_keys if it exists ("" = off).
@export var dialog_id := "ending"
## L3: bark file for the loop label (keys contain %d); "" or missing -> LORE_LOOP.
@export var loop_bark_id := "ending_loop"
@export var chars_per_sec := 40.0
## Clear time of this loop in seconds (set by Run before add_child; < 0 = hide).
var clear_time := -1.0

var line := 0
var finished := false
var _shown := 0.0

@onready var text_label: Label = %Text
@onready var prompt: Control = %Prompt
@onready var stats_label: Label = %Stats
@onready var loop_label: Label = %LoopLabel
@onready var buttons: Control = %Buttons
@onready var continue_button: Button = %ContinueButton
@onready var hub_button: Button = %HubButton


func _ready() -> void:
	Audio.music("ending")
	continue_button.text = tr("END_CONTINUE_LOOP") % (GameState.loop + 1)
	var lk := DialogPicker.pick_bark(loop_bark_id)
	loop_label.text = tr(lk if lk != "" else "LORE_LOOP") % (GameState.loop + 1)
	_pick_lines()
	continue_button.pressed.connect(continue_pressed.emit)
	hub_button.pressed.connect(hub_pressed.emit)
	if clear_time >= 0.0:
		var best := float(MetaState.stats.get("fastest_clear", 0.0))
		stats_label.text = tr("END_CLEAR_TIME") % [format_time(clear_time), format_time(best if best > 0.0 else clear_time)]
	_show_line(0)


## L3: ending lines for the loop that just ended (GameState.loop).
func _pick_lines() -> void:
	if dialog_id == "" or not FileAccess.file_exists(DialogBox.DIALOG_DIR + dialog_id + ".json"):
		return
	var keys := PackedStringArray()
	for l: Dictionary in DialogPicker.pick(DialogBox.load_dialog(dialog_id)).get("lines", []):
		keys.append(str(l.get("text", "")))
	if not keys.is_empty():
		line_keys = keys


static func format_time(sec: float) -> String:
	var s := int(sec)
	return "%d:%02d" % [s / 60, s % 60]


func is_typing() -> bool:
	var vc := text_label.visible_characters
	return not finished and vc >= 0 and vc < text_label.get_total_character_count()


func _show_line(i: int) -> void:
	line = i
	text_label.text = tr(line_keys[i]) if i < line_keys.size() else ""
	text_label.visible_characters = 0
	_shown = 0.0


func _process(delta: float) -> void:
	if finished or not is_typing():
		return
	_shown += chars_per_sec * delta
	text_label.visible_characters = mini(int(_shown), text_label.get_total_character_count())


## E / interact: finish the current line, else go to the next one, after the last: show the choices.
func advance() -> void:
	if finished:
		return
	if is_typing():
		text_label.visible_characters = -1
		_shown = text_label.get_total_character_count()
	elif line + 1 < line_keys.size():
		_show_line(line + 1)
	else:
		_finish()


func _finish() -> void:
	finished = true
	text_label.visible_characters = -1
	prompt.visible = false
	stats_label.visible = clear_time >= 0.0
	loop_label.visible = true
	buttons.visible = true
	if not has_node("MenuInput"):
		MenuInput.attach(self, buttons) # U9: WASD/E navigation once the choices are shown
	continue_button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if finished:
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept") or event.is_action_pressed("attack"):
		advance()
		get_viewport().set_input_as_handled()
