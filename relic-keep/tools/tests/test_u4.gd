extends TestCase
## U4: HUD v2 (vitals, flask row, slots, old widgets gone).


func run() -> void:
	GameState.start_new_run()
	var vit: HudVitals = load("res://scenes/ui/hud/vitals.tscn").instantiate()
	add_child(vit)
	await wait(0.05)
	GameState.hp = 40
	GameState.hp_changed.emit(40, GameState.get_max_hp())
	check(is_equal_approx(vit.hp_bar.value, 40.0) and vit.hp_label.text.begins_with("40/"), "HP bar follows GameState")
	GameState.set_mp(20.0)
	check(is_equal_approx(vit.mp_bar.value, 20.0) and is_equal_approx(vit.mp_bar.max_value, GameState.get_max_mp()), "MP bar follows GameState")
	var row := vit.get_node("FlaskRow") as HudFlaskRow
	var n := GameState.flask_charges_max()
	check(row.bottles.get_child_count() == n, "flask row shows %d bottles" % n)
	GameState.use_flask_charge()
	var empties := 0
	for b in row.bottles.get_children():
		if (b as TextureRect).texture == row.empty_texture:
			empties += 1
	check(empties == 1, "one bottle empty after drinking")
	GameState.flask_changed.emit(1, 5)
	check(row.bottles.get_child_count() == 5, "flask row grows with max charges")
	GameState.refill_flask()
	vit.queue_free()

	var bar: HudSlotBar = load("res://scenes/ui/hud/slot_bar.tscn").instantiate()
	add_child(bar)
	await wait(0.05)
	var two := WeaponData.new()
	two.type = WeaponData.Type.TWO_HANDED
	var one := WeaponData.new()
	GameState.main_hand = one
	GameState.off_hand = null
	await wait(0.05)
	check(not bar.off_hand.cross.visible, "off-hand not greyed with one-hander")
	GameState.main_hand = two
	await wait(0.05)
	check(bar.off_hand.cross.visible, "two-hander greys/crosses off-hand slot")
	var sk := ItemDB.skill_by_id("test_pulse")
	GameState.equip_skill(0, sk)
	GameState.start_skill_cooldown(0)
	await wait(0.05)
	check(bar.skill_1.cooldown.visible, "skill cooldown overlay shows")
	GameState.skill_cd[0] = 0.0
	GameState.skills[0] = null
	bar.queue_free()

	var hud: CanvasLayer = load("res://scenes/ui/hud.tscn").instantiate()
	add_child(hud)
	await wait(0.05)
	hud.set_level(3, "Catacombs")
	check(hud.currency_panel.info.text.contains("Catacombs"), "currency panel shows region")
	check(hud.get_node("TopLeft/Widgets") != null, "Widgets box kept")
	hud.queue_free()
	for f in ["10_flask", "20_shards", "30_skills"]:
		check(not FileAccess.file_exists("res://scenes/ui/hud_widgets/%s.tscn" % f), "old widget %s gone" % f)
	GameState.main_hand = null
