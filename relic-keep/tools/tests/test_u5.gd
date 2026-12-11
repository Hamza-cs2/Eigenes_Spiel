extends TestCase
## U5: Inventory v2 - weapon + skill sections, InventoryEntry rows with icon slot, ItemTooltip with
## stat compare (green/red deltas), keyboard navigation shows the tooltip of the focused row.


func _key(k: Key, pressed: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = pressed
	Input.parse_input_event(e)


func _tap(k: Key) -> void:
	_key(k, true)
	await _frames(2)
	_key(k, false)
	await _frames(2)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _relic(n: String, stats: Dictionary) -> ItemData:
	var r := ItemData.new()
	r.item_name = n
	r.description = "test relic"
	r.stats = stats
	return r


func run() -> void:
	var old_loc := TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	GameState.start_new_run()
	_test_compare_math()
	await _test_panel()
	GameState.start_new_run()
	TranslationServer.set_locale(old_loc)


func _test_compare_math() -> void:
	var a := _relic("A", {"damage": 2.0, "dash_cooldown": -0.2})
	var b := _relic("B", {"damage": 3.0, "crit_chance": 0.1})
	var lines := ItemTooltip.compare(a, b)
	var by := {}
	for l in lines:
		by[l.key] = l
	check(by.size() == 3, "compare lists the union of stats (%d)" % by.size())
	check(is_equal_approx(by["damage"].delta, -1.0) and by["damage"].better == -1, "lower damage = worse (red)")
	check(by["dash_cooldown"].better == 1, "lower dash cooldown = better (green)")
	check(by["crit_chance"].value == 0.0 and by["crit_chance"].better == -1, "losing a stat = worse")
	check(not ItemTooltip.compare(a).front().has("delta"), "no reference -> no deltas")

	var s1 := SkillData.new()
	s1.cooldown = 6.0
	s1.mp_cost = 10.0
	var s2 := SkillData.new()
	s2.cooldown = 8.0
	s2.mp_cost = 10.0
	var sl := {}
	for l in ItemTooltip.compare(s1, s2):
		sl[l.key] = l
	check(sl["s_cooldown"].better == 1 and sl["s_mp"].better == 0, "shorter skill cooldown = better, same MP = neutral")
	check(ItemTooltip.compare(s1, a).front().has("delta") == false, "different kinds are not compared")

	var swords := ItemDB.weapons.filter(func(w: WeaponData) -> bool: return not w.light_combo.is_empty())
	if swords.size() >= 2:
		var wl := ItemTooltip.compare(swords[0], swords[1])
		check(wl.any(func(l: Dictionary) -> bool: return l.key == "w_damage" and l.has("delta")), "weapons compare damage")
	check(ItemTooltip.format_delta("crit_chance", 0.1) == "(+10%)", "percent delta format (%s)" % ItemTooltip.format_delta("crit_chance", 0.1))
	check(ItemTooltip.stat_name("w_speed") == "Attack speed", "stat names are translated")


func _test_panel() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel: InventoryPanel = load("res://scenes/ui/inventory_panel.tscn").instantiate()
	panel.position = Vector2(110, 40)
	layer.add_child(panel)
	var weak := _relic("Weak", {"damage": 1.0})
	var strong := _relic("Strong", {"damage": 4.0})
	GameState.add_item(weak)
	GameState.backpack = strong
	if not ItemDB.skills.is_empty():
		GameState.skills[0] = ItemDB.skills[0]
	panel.refresh()
	await _frames(2)

	var txt := ""
	for l in panel.find_children("*", "Label", true, false):
		txt += l.text + "\n"
	check(txt.contains("WEAPONS") and txt.contains("SKILLS") and txt.contains("RELICS"), "weapon, skill and relic sections")
	check(txt.contains("Main hand") and txt.contains("Skill R"), "slot rows")
	var entries := panel.entries()
	check(entries.size() >= 4, "entries for main hand, skill, relic, backpack (%d)" % entries.size())
	var main_e: InventoryEntry = entries[0]
	check(main_e.item == GameState.main_hand, "first entry is the main hand")
	# Icon slot: shown iff the resource has an icon texture
	for e in entries:
		var tex := ItemTooltip.icon_of(e.item)
		check(e.icon.visible == (tex != null) and e.icon.texture == tex, "icon slot matches item.icon (%s)" % ItemTooltip.display_name(e.item))
	var relic_e: InventoryEntry = null
	var bp_e: InventoryEntry = null
	for e in entries:
		if e.item == weak:
			relic_e = e
		elif e.item == strong:
			bp_e = e
	check(relic_e != null and relic_e.compare_to == strong, "relic slot compares vs the backpack relic")
	check(bp_e != null and bp_e.compare_to == null, "backpack has no reference in normal mode")

	# Keyboard: focus first, tooltip shows the main hand; S moves down -> tooltip follows
	panel.first_button().grab_focus()
	await _frames(3)
	check(panel.tooltip.visible and panel.tooltip.item == GameState.main_hand, "focus shows the tooltip of the main hand")
	check(panel.tooltip.reference == null, "equipped weapon is not compared with itself")
	var vp := get_viewport().get_visible_rect()
	check(vp.encloses(panel.tooltip.get_global_rect()), "tooltip stays on screen")
	var guard := 0
	while panel.tooltip.item != weak and guard < 10:
		await _tap(KEY_S)
		guard += 1
	check(panel.tooltip.item == weak and panel.tooltip.reference == strong, "S navigates to the relic, tooltip compares vs backpack")
	var red := 0
	for l in panel.tooltip.stats_box.find_children("*", "Label", true, false):
		if (l as Label).get_theme_color("font_color") == ItemTooltip.WORSE:
			red += 1
	check(red == 1, "weaker damage shown as a red delta")
	await _tap(KEY_D)
	check(panel.get_viewport().gui_get_focus_owner() in relic_e.buttons() and panel.tooltip.item == weak, "D moves into the row's actions, tooltip stays")

	# Focus leaving the panel hides the tooltip
	var outside := Button.new()
	layer.add_child(outside)
	outside.grab_focus()
	await _frames(1)
	check(not panel.tooltip.visible, "tooltip hides when focus leaves the inventory")

	# Swap mode: slots compare vs the new relic
	var pickup: ItemPickup = load("res://scenes/items/item_pickup.tscn").instantiate()
	pickup.item = _relic("New", {"damage": 2.0})
	pickup.position = Vector2(4000, 4000)
	add_child(pickup)
	await _frames(1)
	panel.show_swap(pickup)
	await _frames(1)
	var swap_ok := true
	for e in panel.entries():
		if e.item == weak or e.item == strong:
			swap_ok = swap_ok and e.compare_to == pickup.item
	check(swap_ok, "swap mode compares slots vs the new relic")

	pickup.queue_free()
	layer.queue_free()
	GameState.items.clear()
	GameState.backpack = null
	GameState.skills[0] = null
	await _frames(1)
