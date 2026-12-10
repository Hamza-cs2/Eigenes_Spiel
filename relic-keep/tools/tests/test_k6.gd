extends TestCase
## K6: MP system.


func run() -> void:
	GameState.start_new_run()
	var mx := GameState.get_max_mp()
	check(is_equal_approx(mx, 50.0), "max mp 50")
	check(is_equal_approx(GameState.mp, mx), "mp full on new run")
	GameState.upgrades["max_mp"] = 15.0
	check(is_equal_approx(GameState.get_max_mp(), 65.0), "upgrade raises max")
	GameState.upgrades.erase("max_mp")
	var room := Node2D.new()
	room.position = Vector2(5000, 5000)
	add_child(room)
	var player: Player = load("res://scenes/player/player.tscn").instantiate()
	room.add_child(player)
	var d := ItemDB.skill_by_id("test_pulse")
	GameState.equip_skill(0, d)
	var caster := player.get_node("SkillCaster") as SkillCaster
	GameState.set_mp(0.0)
	check(not caster.cast(0), "blocked without MP")
	check(GameState.skill_ready(0), "no cooldown when blocked")
	await wait(1.0)
	check(GameState.mp > 3.0 and GameState.mp < 9.0, "regen ~4/s (mp %.2f)" % GameState.mp)
	GameState.set_mp(20.0)
	check(caster.cast(0), "casts with MP")
	check(GameState.mp < 20.0 and GameState.mp > 14.0, "cost spent (mp %.2f)" % GameState.mp)
	GameState.set_mp(1000.0)
	check(is_equal_approx(GameState.mp, GameState.get_max_mp()), "capped at max")
	MetaState.set_perm_level(&"max_mp", 2)
	check(is_equal_approx(GameState.get_max_mp(), 70.0), "perm level raises max")
	MetaState.set_perm_level(&"max_mp", 0)
	GameState.set_mp(5.0)
	GameState.advance_level()
	check(is_equal_approx(GameState.mp, GameState.get_max_mp()), "refill on new level")
	room.queue_free()
