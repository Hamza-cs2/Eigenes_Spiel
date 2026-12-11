class_name Portal
extends Area2D
## Hub portal. E while standing in it emits `activated` (unless locked).
## FIX4: Arch = stone archway (untinted), Sprite = white swirl sheet (hframes) tinted with `tint`.

signal activated

@export var title_key := "HUB_PORTAL_RUN"
@export var locked_text_key := "HUB_PORTAL_HARD_LOCKED"
@export var locked := false:
	set(v):
		locked = v
		if is_node_ready():
			_refresh()
@export var tint := Color(0.4, 0.8, 1.0)
@export var swirl_fps := 8.0

var player_inside := false

@onready var sprite: Sprite2D = $Sprite
@onready var arch: Sprite2D = $Arch

var _anim_t := 0.0
@onready var label: Label = $Label
@onready var prompt: InputPrompt = $InputPrompt


func _ready() -> void:
	body_entered.connect(func(b: Node2D) -> void: if b is Player: _set_inside(true))
	body_exited.connect(func(b: Node2D) -> void: if b is Player: _set_inside(false))
	_refresh()


func _refresh() -> void:
	sprite.modulate = Color(0.3, 0.3, 0.35) if locked else tint
	arch.modulate = Color(0.6, 0.6, 0.6) if locked else Color.WHITE
	label.text = tr(locked_text_key) if locked else tr(title_key)
	label.modulate = Color(0.6, 0.6, 0.6) if locked else Color.WHITE
	prompt.visible = player_inside and not locked


func _process(delta: float) -> void:
	if locked or sprite.hframes <= 1:
		return
	_anim_t += delta * swirl_fps
	sprite.frame = int(_anim_t) % (sprite.hframes * sprite.vframes)


func _set_inside(v: bool) -> void:
	player_inside = v
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if player_inside and not locked and event.is_action_pressed(&"interact"):
		get_viewport().set_input_as_handled()
		player_inside = false
		Audio.sfx("door")
		activated.emit()
