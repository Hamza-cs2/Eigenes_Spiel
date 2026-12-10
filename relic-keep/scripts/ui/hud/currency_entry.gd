class_name HudCurrencyEntry
extends HBoxContainer
## Small icon + number.

@export var icon: Texture2D:
	set(v):
		icon = v
		if is_node_ready():
			$Icon.texture = v
@export var tint := Color.WHITE

@onready var value_label: Label = $Value


func _ready() -> void:
	$Icon.texture = icon
	value_label.add_theme_color_override("font_color", tint)


func set_value(n: int) -> void:
	value_label.text = str(n)
