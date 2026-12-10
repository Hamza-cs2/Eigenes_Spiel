class_name HudFlaskRow
extends HBoxContainer
## One bottle icon per max flask charge (full red / empty grey) + key prompt.

@export var full_texture: Texture2D
@export var empty_texture: Texture2D

@onready var bottles: HBoxContainer = $Bottles


func _ready() -> void:
	for l in $Prompt.find_children("*", "Label", true, false):
		l.add_theme_font_size_override("font_size", 7)
	GameState.flask_changed.connect(_update)
	_update(GameState.flask_charges, GameState.flask_charges_max())


func _update(charges: int, max_charges: int) -> void:
	while bottles.get_child_count() > max_charges:
		var c := bottles.get_child(bottles.get_child_count() - 1)
		bottles.remove_child(c)
		c.queue_free()
	while bottles.get_child_count() < max_charges:
		var t := TextureRect.new()
		t.custom_minimum_size = Vector2(8, 12)
		t.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bottles.add_child(t)
	for i in bottles.get_child_count():
		var full := i < charges
		var t := bottles.get_child(i) as TextureRect
		t.texture = full_texture if full else empty_texture
		t.modulate = Color(0.6, 0.6, 0.6) if GameState.flask_disabled else Color.WHITE
