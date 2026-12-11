class_name HudSlotBar
extends HBoxContainer
## Bottom-right: main hand, off-hand, skill Q, skill R.

@onready var main_hand: HudSlot = $MainHand
@onready var off_hand: HudSlot = $OffHand
@onready var skill_1: HudSlot = $Skill1
@onready var skill_2: HudSlot = $Skill2


var _last_main: WeaponData
var _last_off: WeaponData


func _ready() -> void:
	GameState.skills_changed.connect(refresh)
	refresh()


func _process(_delta: float) -> void:
	if GameState.main_hand != _last_main or GameState.off_hand != _last_off:
		refresh()
	_update_skill(skill_1, 0)
	_update_skill(skill_2, 1)


func _update_skill(slot: HudSlot, i: int) -> void:
	var total := GameState.skill_cooldown_total(i)
	slot.set_cooldown(clampf(GameState.skill_cd[i] / total, 0.0, 1.0) if total > 0.0 else 0.0)


## Weapons have no change signal: _process compares the equipped weapons and calls this on change.
func refresh() -> void:
	_last_main = GameState.main_hand
	_last_off = GameState.off_hand
	_set_weapon(main_hand, GameState.main_hand)
	_set_weapon(off_hand, GameState.off_hand)
	off_hand.set_disabled(GameState.main_hand != null and GameState.main_hand.is_two_handed())
	_set_skill(skill_1, 0)
	_set_skill(skill_2, 1)


func _set_weapon(slot: HudSlot, w: WeaponData) -> void:
	slot.tooltip_text = tr(w.weapon_name) if w else ""
	if w == null:
		slot.set_content(null, "")
		slot.fallback.visible = false
		return
	slot.set_content(w.icon, w.weapon_name, w.rarity_color() if w.has_method("rarity_color") else Color(0.6, 0.5, 0.35))


func _set_skill(slot: HudSlot, i: int) -> void:
	var d := GameState.skills[i] as SkillData
	slot.tooltip_text = tr(d.skill_name) if d else ""
	if d == null:
		slot.set_content(null, "")
		slot.fallback.visible = false
		slot.set_mp_cost(null)
		return
	slot.set_content(d.icon, tr(d.skill_name), Color(0.35, 0.5, 0.75))
	slot.set_mp_cost(d.get("mp_cost"))
