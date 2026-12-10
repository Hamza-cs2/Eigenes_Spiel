class_name TutorialSign
extends Area2D
## Tutorial sign: shows a translated text + InputPrompts for `actions` while the player is near.
## Area2D: layer 0, mask 2 (Player).

const PROMPT_SCENE := preload("res://scenes/ui/input_prompt.tscn")

## Key in data/text/tutorial.csv.
@export var text_key := "TUT_MOVE"
## One InputPrompt per action, in order.
@export var actions: Array[StringName] = []
## Shown between two prompts (e.g. "+" for down + jump). Empty = just a gap.
@export var joiner := ""
@export var font_size := 8

var player_inside := false

@onready var panel: Control = $Panel
@onready var text_label: Label = $Panel/Text
@onready var prompts: HBoxContainer = $Panel/Prompts


func _ready() -> void:
	body_entered.connect(func(b: Node2D) -> void: if b is Player: _set_inside(true))
	body_exited.connect(func(b: Node2D) -> void: if b is Player: _set_inside(false))
	text_label.text = tr(text_key)
	for i in actions.size():
		var p: InputPrompt = PROMPT_SCENE.instantiate()
		p.action = actions[i]
		if i > 0 and joiner != "":
			p.text_before = joiner
		prompts.add_child(p)
		for c in p.get_children():
			if c is Label:
				(c as Label).add_theme_font_size_override("font_size", font_size)
	_set_inside(false)


func _set_inside(v: bool) -> void:
	player_inside = v
	panel.visible = v
