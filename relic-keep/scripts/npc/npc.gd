class_name Npc
extends Area2D
## Talkable NPC. Area2D: layer 6 (Pickups), mask 2 (Player). Walk close, press E -> DialogBox opens.
## Add instances via scenes/npc/old_keeper.tscn (inherits npc.tscn): set npc_name key, dialog_id, texture.

signal dialog_finished(choice_id: String)

const DIALOG_SCENE := preload("res://scenes/ui/dialog_box.tscn")

@export var npc_name := "DLG_OLD_KEEPER_NAME"
@export var dialog_id := ""
## L3: bark file (data/text/dialog/<id>.json, DialogPicker format): one line shown above the head on approach.
@export var bark_id := ""
@export var texture: Texture2D:
	set(v):
		texture = v
		if is_node_ready():
			$Sprite2D.texture = v

var player_inside := false
var _box: DialogBox
## FIX2: process frame in which the dialog/menu closed; interact is ignored in it and the next one,
## so the press that closed it can't open it again.
var _closed_frame := -10

@onready var prompt: InputPrompt = $InputPrompt
@onready var bark_label: Label = $BarkLabel


func _ready() -> void:
	if texture:
		$Sprite2D.texture = texture
	$NameLabel.text = npc_name
	prompt.text_before = tr("DLG_TALK")
	prompt.visible = false
	bark_label.visible = false
	body_entered.connect(func(b: Node2D) -> void: if b is Player: _set_inside(true))
	body_exited.connect(func(b: Node2D) -> void: if b is Player: _set_inside(false))


func _set_inside(v: bool) -> void:
	player_inside = v
	prompt.visible = v and not _is_talking()
	show_bark(v)


## L3: shows (or hides) one bark line from bark_id. Returns the key shown ("" = none).
func show_bark(on := true) -> String:
	var key := DialogPicker.pick_bark(bark_id) if on else ""
	bark_label.text = tr(key) if key != "" else ""
	bark_label.visible = key != ""
	return key


func _is_talking() -> bool:
	return _box != null and is_instance_valid(_box) and _box.is_open


func _unhandled_input(event: InputEvent) -> void:
	if player_inside and not _is_talking() and event.is_action_pressed(&"interact"):
		get_viewport().set_input_as_handled()
		if Engine.get_process_frames() - _closed_frame > 1:
			talk()


## Call when the dialog/menu closed (starts the one-frame interact cooldown).
func _mark_closed() -> void:
	_closed_frame = Engine.get_process_frames()
	prompt.visible = player_inside


func talk() -> bool:
	if dialog_id == "" or _is_talking():
		return false
	_box = DIALOG_SCENE.instantiate()
	get_tree().root.add_child(_box)
	_box.finished.connect(_on_finished)
	prompt.visible = false
	bark_label.visible = false
	return _box.open_data(DialogPicker.pick(DialogBox.load_dialog(dialog_id))) # L3: conditional variants


func _on_finished(choice_id: String) -> void:
	_box.queue_free()
	_box = null
	_mark_closed()
	dialog_finished.emit(choice_id)
