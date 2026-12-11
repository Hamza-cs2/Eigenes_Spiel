class_name SkillCaster
extends Node
## Child of the Player: triggers equipped skills on input skill_1 / skill_2 (K1).


func _unhandled_input(event: InputEvent) -> void:
	var p := get_parent() as Node2D
	if p == null or ("dead" in p and p.dead) or ("input_locked" in p and p.input_locked):
		return
	for slot in GameState.SKILL_SLOTS:
		if event.is_action_pressed("skill_%d" % (slot + 1)):
			cast(slot)


## Casts the skill in `slot` if equipped and off cooldown. Returns true if cast.
func cast(slot: int) -> bool:
	var data := GameState.skills[slot] as SkillData
	var p := get_parent() as Node2D
	if data == null or data.scene == null or p == null or not GameState.skill_ready(slot):
		return false
	var s := data.scene.instantiate() as Skill
	if s == null:
		return false
	if not GameState.spend_mp(data.mp_cost):
		GameState.mp_denied.emit()
		return false
	GameState.start_skill_cooldown(slot)
	s.position = p.get_parent().to_local(p.global_position)
	p.get_parent().add_child(s)
	s.activate(p)
	Effects.spawn_id(&"skill_cast", p.global_position + Vector2(0, -10)) # G4
	return true
