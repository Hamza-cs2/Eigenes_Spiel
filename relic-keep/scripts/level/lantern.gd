class_name Lantern
extends Area2D
## Interact (E) while standing next to it: lights up permanently. Light only enabled when lit.

signal lit

@export var light_radius := 140.0
@export var light_energy := 1.1

var is_lit := false
var player_inside := false
var light: PointLight2D

@onready var prompt: InputPrompt = $InputPrompt
@onready var sprite: Sprite2D = $Sprite


func _ready() -> void:
	body_entered.connect(func(b: Node2D) -> void: if b is Player: _set_inside(true))
	body_exited.connect(func(b: Node2D) -> void: if b is Player: _set_inside(false))
	sprite.modulate = Color(0.5, 0.5, 0.5)
	prompt.visible = false


func _set_inside(v: bool) -> void:
	player_inside = v
	prompt.visible = v and not is_lit


func light_up() -> void:
	if is_lit:
		return
	is_lit = true
	light = DarknessTwist.make_light(light_radius, light_energy, Color(1, 0.75, 0.4))
	light.position = Vector2(0, -16)
	light.add_to_group("light_sources")
	add_child(light)
	sprite.modulate = Color.WHITE
	prompt.visible = false
	lit.emit()


func _unhandled_input(event: InputEvent) -> void:
	if player_inside and not is_lit and event.is_action_pressed(&"interact"):
		get_viewport().set_input_as_handled()
		light_up()
