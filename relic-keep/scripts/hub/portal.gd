class_name Portal
extends Area2D
## Hub portal. E while standing in it emits `activated` (unless locked).

signal activated

@export var title_key := "HUB_PORTAL_RUN"
@export var locked_text_key := "HUB_PORTAL_HARD_LOCKED"
@export var locked := false:
	set(v):
		locked = v
		if is_node_ready():
			_refresh()
@export var tint := Color(0.4, 0.8, 1.0)

var player_inside := false

@onready var sprite: Sprite2D = $Sprite
@onready var label: Label = $Label
@onready var prompt: InputPrompt = $InputPrompt


func _ready() -> void:
	body_entered.connect(func(b: Node2D) -> void: if b is Player: _set_inside(true))
	body_exited.connect(func(b: Node2D) -> void: if b is Player: _set_inside(false))
	_refresh()


func _refresh() -> void:
	sprite.modulate = Color(0.5, 0.5, 0.5) if locked else tint
	label.text = tr(locked_text_key) if locked else tr(title_key)
	label.modulate = Color(0.6, 0.6, 0.6) if locked else Color.WHITE
	prompt.visible = player_inside and not locked


func _set_inside(v: bool) -> void:
	player_inside = v
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if player_inside and not locked and event.is_action_pressed(&"interact"):
		get_viewport().set_input_as_handled()
		player_inside = false
		Audio.sfx("door")
		activated.emit()
