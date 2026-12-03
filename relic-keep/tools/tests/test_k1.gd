extends TestCase
## K1: skill framework.


func run() -> void:
	var d := ItemDB.skill_by_id("test_pulse")
	check(d != null and ItemDB.skills.has(d), "ItemDB loads test_pulse")
	check(ItemDB.random_skill(ItemData.Rarity.COMMON) != d, "random_skill skips non-lootable test_pulse")
	GameState.start_new_run()
	check(GameState.skills[0] == null and GameState.skills[1] == null, "slots empty on new run")
	check(is_equal_approx(GameState.get_stat("skill_cooldown"), 1.0), "skill_cooldown default 1.0")

	var room := Node2D.new()
	room.position = Vector2(5000, 5000)
	add_child(room)
	var player: Player = load("res://scenes/player/player.tscn").instantiate()
	room.add_child(player)
	var enemy: Enemy = load("res://scenes/enemies/walker.tscn").instantiate()
	room.add_child(enemy)
	enemy.global_position = player.global_position + Vector2(20, 0)
	await wait(0.2)
	var caster := player.get_node("SkillCaster") as SkillCaster
	check(caster != null, "player has SkillCaster")
	check(not caster.cast(0), "empty slot does not cast")
	GameState.equip_skill(0, d)
	var hp0 := enemy.hp
	var ev := InputEventAction.new()
	ev.action = "skill_1"
	ev.pressed = true
	Input.parse_input_event(ev)
	await wait(0.4)
	check(enemy.hp == hp0 - 8, "pulse hit for 8 (hp %d -> %d)" % [hp0, enemy.hp])
	check(not GameState.skill_ready(0), "cooldown running")
	check(is_equal_approx(GameState.skill_cd[0], 5.0 - 0.4) or GameState.skill_cd[0] > 4.0, "cooldown ~5s")
	check(not caster.cast(0), "cannot cast on cooldown")
	GameState.upgrades["skill_cooldown"] = -0.5
	GameState.start_skill_cooldown(0)
	check(is_equal_approx(GameState.skill_cd[0], 2.5), "skill_cooldown stat halves cooldown")
	GameState.skill_cd[0] = 0.0
	check(caster.cast(0), "casts when ready")
	GameState.start_next_loop()
	check(GameState.skills[0] == d, "skill kept on loop")
	GameState.start_new_run()
	check(GameState.skills[0] == null, "reset on new run")
	var w: Control = load("res://scenes/ui/hud_widgets/30_skills.tscn").instantiate()
	add_child(w)
	GameState.equip_skill(1, d)
	await wait(0.1)
	check(w.get_node("Row/Slot2/Icon").texture == d.icon, "widget shows icon")
	w.queue_free()
	room.queue_free()
