class_name InventoryEntry
extends HBoxContainer
## U5: one row of the InventoryPanel: [Select button: icon + name] [action buttons...].
## Focusing / hovering any of its buttons emits `hovered` so the panel shows the tooltip.
## Icon slot: shows `item.icon` if the resource has such a Texture2D property (G3), else hidden.

signal hovered(entry: InventoryEntry)

## Shown item (WeaponData / SkillData / ItemData) and the item its tooltip compares against (or null).
var item: Resource = null
var compare_to: Resource = null

@onready var select: Button = %Select
@onready var icon: TextureRect = %Icon
@onready var name_label: Label = %Name
@onready var actions: HBoxContainer = %Actions


func _ready() -> void:
	_hook(select)


## `actions_list` = [[text, Callable], ...].
func setup(res: Resource, text: String, color: Color, actions_list: Array = [], ref: Resource = null) -> void:
	item = res
	compare_to = ref
	name_label.text = text
	name_label.add_theme_color_override("font_color", color)
	var tex := ItemTooltip.icon_of(res)
	icon.texture = tex
	icon.visible = tex != null
	for a in actions_list:
		var b := Button.new()
		b.text = a[0]
		b.add_theme_font_size_override("font_size", 8)
		b.pressed.connect(a[1])
		actions.add_child(b)
		_hook(b)


## All buttons of the row, left to right (Select first).
func buttons() -> Array[Button]:
	var out: Array[Button] = [select]
	for b in actions.get_children():
		if b is Button:
			out.append(b)
	return out


func _hook(b: Button) -> void:
	b.focus_entered.connect(func() -> void: hovered.emit(self))
	b.mouse_entered.connect(func() -> void: hovered.emit(self))
