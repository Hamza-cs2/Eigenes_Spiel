class_name HudSlot
extends VBoxContainer
## Framed 24x24 slot with icon (fallback: coloured square + initial), key prompt below,
## optional cooldown overlay (darkening that shrinks), MP cost and a "disabled" cross.

@export var action: StringName = &"attack":
	set(v):
		action = v
		if is_node_ready():
			$Prompt.action = v

@onready var icon: TextureRect = %Icon
@onready var fallback: ColorRect = %Fallback
@onready var initial: Label = %Initial
@onready var cooldown: ColorRect = %Cooldown
@onready var cross: Control = %Cross
@onready var mp_cost: Label = %MpCost
@onready var content: Control = %Content


func _ready() -> void:
	for l in $Prompt.find_children("*", "Label", true, false):
		l.add_theme_font_size_override("font_size", 7)
	$Prompt.action = action
	clear()


func clear() -> void:
	icon.texture = null
	icon.visible = false
	fallback.visible = false
	initial.text = ""
	mp_cost.text = ""
	cooldown.visible = false
	set_disabled(false)


## icon may be null -> coloured square with the first letter of `label`.
func set_content(tex: Texture2D, label: String, color := Color(0.45, 0.4, 0.55)) -> void:
	icon.texture = tex
	icon.visible = tex != null
	fallback.visible = tex == null
	fallback.color = color
	initial.text = label.left(1) if tex == null else ""


## Greyed + crossed (e.g. off-hand while a two-hander is held).
func set_disabled(on: bool) -> void:
	cross.visible = on
	content.modulate = Color(0.45, 0.45, 0.45) if on else Color.WHITE


## fraction 0..1 of the cooldown still left (overlay covers that share from the bottom).
func set_cooldown(frac: float) -> void:
	cooldown.visible = frac > 0.0
	cooldown.anchor_top = 1.0 - clampf(frac, 0.0, 1.0)


func set_mp_cost(cost: Variant) -> void:
	mp_cost.text = str(int(cost)) if cost != null and float(cost) > 0.0 else ""
