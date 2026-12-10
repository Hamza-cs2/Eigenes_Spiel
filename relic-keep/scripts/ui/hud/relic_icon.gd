class_name HudRelicIcon
extends Control
## 12x12 relic icon: texture if the item has an `icon`, else a coloured square.

@onready var _fallback: ColorRect = $Fallback
@onready var _icon: TextureRect = $Icon


func set_item(item: ItemData) -> void:
	var tex := item.get("icon") as Texture2D
	_icon.texture = tex
	_icon.visible = tex != null
	_fallback.visible = tex == null
	_fallback.color = item.rarity_color()
	tooltip_text = item.item_name
