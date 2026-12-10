class_name HudRelicRow
extends HBoxContainer
## Row of 12x12 icons for GameState.items (icon if ItemData has one, else rarity-coloured square).

@export var icon_scene: PackedScene


func _ready() -> void:
	GameState.items_changed.connect(refresh)
	refresh()


func refresh() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	for item in GameState.items:
		var ic := icon_scene.instantiate() as HudRelicIcon
		add_child(ic)
		ic.set_item(item)
