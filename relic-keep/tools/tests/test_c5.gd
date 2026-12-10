extends TestCase
## C5: weapon data framework.


func _mk(t: WeaponData.Type) -> WeaponData:
	var w := WeaponData.new()
	w.id = "t_%d" % t
	w.type = t
	return w


func run() -> void:
	var w := ItemDB.weapon_by_id("rusty_sword")
	check(w != null, "ItemDB finds rusty_sword")
	check(ItemDB.weapons.has(w), "weapons list has it")
	var rw := ItemDB.random_weapon(ItemData.Rarity.COMMON)
	check(rw != null and rw.rarity == ItemData.Rarity.COMMON and rw.lootable, "random_weapon(COMMON) is a common lootable weapon")
	check(w.light_combo.size() == 3, "3 combo hits")
	var player_script: GDScript = load("res://scripts/player/player.gd")
	var c: Dictionary = player_script.get_script_constant_map()
	for i in 3:
		var a: AttackData = w.light_combo[i]
		check(is_equal_approx(a.damage_mult, c["COMBO_DAMAGE"][i]), "hit %d damage" % i)
		check(is_equal_approx(a.knockback, c["COMBO_KNOCKBACK"][i]), "hit %d knockback" % i)
		check(is_equal_approx(a.windup, c["SWING_WINDUP"]) and is_equal_approx(a.active, c["SWING_ACTIVE"]) and is_equal_approx(a.recovery, c["SWING_RECOVER"]), "hit %d timings" % i)
	var h := w.heavy
	check(is_equal_approx(h.windup, c["HEAVY_WINDUP"]) and is_equal_approx(h.active, c["HEAVY_ACTIVE"]) and is_equal_approx(h.recovery, c["HEAVY_RECOVER"]), "heavy timings")
	check(is_equal_approx(h.damage_mult, c["HEAVY_DAMAGE_MULT"]) and is_equal_approx(h.knockback, c["HEAVY_KNOCKBACK"]) and is_equal_approx(h.lunge, c["HEAVY_LUNGE"]), "heavy values")
	check(w.icon != null and w.icon.get_width() == 16, "icon is 16x16")

	GameState.start_new_run()
	check(GameState.main_hand == w and GameState.off_hand == null, "new run: rusty sword, empty off hand")
	GameState.equip_weapon(_mk(WeaponData.Type.OFF_HAND))
	check(GameState.off_hand != null, "off hand equipped")
	GameState.equip_weapon(_mk(WeaponData.Type.TWO_HANDED))
	check(GameState.off_hand == null, "two-handed clears off hand")
	GameState.equip_weapon(_mk(WeaponData.Type.OFF_HAND))
	check(GameState.off_hand == null, "off hand refused with 2H")
	GameState.start_new_run()
	check(GameState.main_hand == w, "new run resets to rusty sword")
