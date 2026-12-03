class_name SkillWidget
extends Control
## HUD widget (K1): two skill slots with icon/initial and a cooldown overlay.

@onready var slots: Array[Control] = [$Row/Slot1, $Row/Slot2]


func _ready() -> void:
	GameState.skills_changed.connect(_refresh)
	_refresh()


func _process(_delta: float) -> void:
	for i in slots.size():
		var cd := slots[i].get_node("Cooldown") as ColorRect
		var total := GameState.skill_cooldown_total(i)
		var frac := clampf(GameState.skill_cd[i] / total, 0.0, 1.0) if total > 0.0 else 0.0
		cd.visible = frac > 0.0
		cd.anchor_top = 1.0 - frac


func _refresh() -> void:
	for i in slots.size():
		var d := GameState.skills[i] as SkillData
		var icon := slots[i].get_node("Icon") as TextureRect
		var lbl := slots[i].get_node("Initial") as Label
		icon.texture = d.icon if d else null
		lbl.text = d.skill_name.left(1) if d and d.icon == null else ""
