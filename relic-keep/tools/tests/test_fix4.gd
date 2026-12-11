extends TestCase
## FIX4: HUD weapon names above the slot bar (no overlaps), hub portal/lectern/exit-door sprites,
## Old Keeper "advice" choice, route map door names fit, weapon power for hammer/off-hands/bows,
## settings toggle "Hit-stop / screen shake" (MetaState.settings["hitstop"]).


func run() -> void:
	await _check_hud()
	_check_widget_prefixes()
	await _check_props()
	await _check_keeper()
	_check_icons()
	await _check_route_map()
	_check_power()
	await _check_hitstop_setting()


func _rect(c: Control) -> Rect2:
	return c.get_global_rect()


func _check_hud() -> void:
	var hud: CanvasLayer = load("res://scenes/ui/hud.tscn").instantiate()
	add_child(hud)
	GameState.main_hand = ItemDB.weapon_by_id("war_hammer")
	GameState.off_hand = null
	await wait(0.1)
	GameState.main_hand = ItemDB.weapon_by_id("worn_sword")
	GameState.off_hand = ItemDB.weapon_by_id("throwing_knives")
	await wait(0.1)
	var widget := hud.find_child("WeaponsWidget", true, false) as Control
	var slots := hud.get_node("%SlotBar") as HudSlotBar
	check(widget != null and widget.top_level, "weapons widget is top-level (out of the TopLeft widget row)")
	if widget == null:
		hud.queue_free()
		return
	var view := Rect2(Vector2.ZERO, Vector2(640, 360)) # canvas_items stretch: same layout at 1280x720 / 1920x1080
	var wr := _rect(widget)
	var sr := _rect(slots)
	check(view.encloses(wr), "weapon names inside the 640x360 base view (%s)" % wr)
	check(wr.end.y <= sr.position.y + 0.5 and wr.position.x >= view.size.x * 0.5, "weapon names sit right above the slot bar (%s / %s)" % [wr, sr])
	for n in ["KnivesWidget", "StatusWidget", "Vitals", "RelicRow", "CurrencyPanel"]:
		var other := hud.find_child(n, true, false) as Control
		if other:
			check(not wr.intersects(_rect(other)), "weapon names don't overlap %s" % n)
	for n in ["BossPanel", "Toast", "DefensePanel"]:
		check(not wr.intersects(_rect(hud.get_node("%" + n))), "weapon names don't overlap %s" % n)
	var main_l: Label = widget.get_node("Main")
	check(main_l.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING and main_l.clip_text, "long weapon names are trimmed")
	check(slots.main_hand.tooltip_text == "Worn Sword" and slots.off_hand.tooltip_text == "Throwing Knives", "slot tooltips show weapon names")
	hud.queue_free()
	GameState.main_hand = null
	GameState.off_hand = null
	await wait(0.05)


func _check_widget_prefixes() -> void:
	var seen := {}
	var dup := ""
	for f in DirAccess.get_files_at("res://scenes/ui/hud_widgets/"):
		f = f.trim_suffix(".remap")
		if not f.ends_with(".tscn"):
			continue
		var prefix := f.get_slice("_", 0)
		if seen.has(prefix):
			dup = f
		seen[prefix] = true
	check(dup == "", "HUD widget prefixes are unique (%s)" % dup)


## A real sprite, not a flat rectangle: pow2 and several colours.
func _is_art(tex: Texture2D, what: String, min_colors := 4) -> void:
	check(tex != null, what + ": has a texture")
	if tex == null:
		return
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	var colors := {}
	for y in range(0, img.get_height()):
		for x in range(0, img.get_width()):
			var c := img.get_pixel(x, y)
			if c.a > 0.1:
				colors[c.to_html()] = true
	var w := img.get_width()
	var h := img.get_height()
	check(w & (w - 1) == 0 and h & (h - 1) == 0, what + ": pow2 size")
	check(colors.size() >= min_colors, "%s: pixel art, not a flat rectangle (%d colours)" % [what, colors.size()])


func _check_props() -> void:
	var portal: Portal = load("res://scenes/hub/portal.tscn").instantiate()
	portal.tint = Color(0.9, 0.3, 0.3)
	portal.position = Vector2(4000, 4000)
	add_child(portal)
	_is_art(portal.arch.texture, "portal arch")
	_is_art(portal.sprite.texture, "portal swirl")
	check(portal.sprite.modulate == portal.tint and portal.arch.modulate == Color.WHITE, "swirl takes the portal colour, arch stays stone")
	var f0 := portal.sprite.frame
	await wait(0.3)
	check(portal.sprite.hframes > 1 and portal.sprite.frame != f0, "portal swirl animates")
	portal.locked = true
	check(portal.sprite.modulate != portal.tint, "locked portal is dimmed")
	portal.queue_free()

	var lectern: Npc = load("res://scenes/hub/codex_lectern.tscn").instantiate()
	_is_art(lectern.texture, "codex lectern")
	lectern.free()

	var door: ExitDoor = load("res://scenes/rooms/exit_door.tscn").instantiate()
	door.position = Vector2(4100, 4000)
	add_child(door)
	_is_art((door.get_node("Frame") as Sprite2D).texture, "exit door frame")
	_is_art(door.sprite.texture, "exit door glow", 3) # white tones, tinted in-game
	var locked_col := door.sprite.modulate
	door.set_locked(false)
	check(door.sprite.modulate != locked_col, "exit door glow shows lock state")
	door.queue_free()
	await wait(0.05)


func _check_keeper() -> void:
	var d := DialogBox.load_dialog("old_keeper_intro")
	var ids: Array[String] = []
	for c: Dictionary in d.get("choices", []):
		ids.append(String(c["id"]))
	check(not ids.has("buy"), "Old Keeper no longer offers wares")
	check(ids.has("advice"), "Old Keeper offers advice")
	var npc: OldKeeper = load("res://scenes/npc/old_keeper.tscn").instantiate()
	npc.position = Vector2(4200, 4000)
	add_child(npc)
	await wait(0.05)
	check(npc.talk(), "keeper dialog opens")
	var box: DialogBox = npc._box
	box._close("advice")
	await wait(0.05)
	check(npc.last_advice in npc.advice_keys and npc._is_talking(), "advice choice opens a hint (%s)" % npc.last_advice)
	check(tr(npc.last_advice) != npc.last_advice, "hint text translated")
	if npc._box:
		npc._box._close("")
	await wait(0.05)
	check(not get_tree().paused, "game unpaused after advice")
	get_tree().paused = false
	npc.queue_free()
	await wait(0.05)


func _check_icons() -> void:
	for kind in ["relics", "upgrades", "statuses"]:
		var missing := 0
		for f in DirAccess.get_files_at("res://data/%s" % kind):
			f = f.trim_suffix(".remap")
			if f.ends_with(".tres"):
				var r := load("res://data/%s/%s" % [kind, f])
				if not (r.get("icon") is Texture2D):
					missing += 1
		check(missing == 0, "%s all have icons (%d missing)" % [kind, missing])


func _check_route_map() -> void:
	# Longest region names as doors of every act.
	var ids: Array[String] = []
	for f in DirAccess.get_files_at("res://data/regions"):
		f = f.trim_suffix(".remap")
		if f.ends_with(".tres"):
			var rd := load("res://data/regions/" + f) as RegionData
			if rd and rd.id != "":
				ids.append(rd.id)
	ids.sort_custom(func(a: String, b: String) -> bool: return RouteMap.region_name(a).length() > RouteMap.region_name(b).length())
	var doors: Array[String] = []
	doors.assign(ids.slice(0, 3))
	var saved := GameState.route_log.duplicate(true)
	GameState.route_log.clear()
	for act in [1, 2, 3]:
		GameState.route_log.append({"loop": GameState.loop, "act": act, "level": 1, "region": ids[0], "hard": true, "doors": doors.duplicate()})
	var map: RouteMap = load("res://scenes/ui/route_map.tscn").instantiate()
	add_child(map)
	await wait(0.05)
	map.refresh()
	await wait(0.05)
	var ok := true
	var n := 0
	for col: Control in map.columns.get_children():
		var cr := _rect(col)
		for l in col.find_children("Door_*", "Label", true, false):
			var lr := _rect(l as Control)
			n += 1
			if lr.end.x > cr.end.x + 0.5 or (l as Label).tooltip_text == "" or (l as Label).text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING:
				ok = false
		var name_l := col.find_child("Name", true, false) as Label
		if name_l and (_rect(name_l).end.x > cr.end.x + 0.5 or name_l.tooltip_text == ""):
			ok = false
	check(n == 9 and ok, "route map: door names fit their act column, ellipsis + tooltip (%d doors)" % n)
	var first := map.columns.get_child(0).find_child("Door_" + doors[0], true, false) as Label
	var second := map.columns.get_child(0).find_child("Door_" + doors[1], true, false) as Label
	check(first and second and not _rect(first).intersects(_rect(second)), "door names don't overlap")
	map.queue_free()
	GameState.route_log.assign(saved)
	await wait(0.05)


func _check_power() -> void:
	var bal := Balance.get_default()
	var hammer := ItemDB.weapon_by_id("war_hammer")
	var great := ItemDB.weapon_by_id("greatsword")
	var rusty := ItemDB.weapon_by_id("rusty_sword")
	check(hammer.power_score(bal) >= 1.15, "war hammer power counts stun/AoE/knockback (%.2f)" % hammer.power_score(bal))
	check(hammer.power_score(bal) > great.power_score(bal), "war hammer > greatsword")
	check(absf(rusty.power_score(bal) - 1.0) < 0.15, "rusty sword still ~1.0 (%.2f)" % rusty.power_score(bal))
	# Off-hands and bows no longer use the hand-set price.
	for w: WeaponData in ItemDB.weapons:
		if not w.light_combo.is_empty() or w.heavy != null:
			continue
		var before := w.power_score(bal)
		var old_price := w.price
		w.price = old_price + 500
		var after := w.power_score(bal)
		w.price = old_price
		check(is_equal_approx(before, after) and before >= bal.weapon_power_min, "%s scored from its stats, not price (%.2f)" % [w.id, before])
	var wooden := ItemDB.weapon_by_id("wooden_shield")
	var iron := ItemDB.weapon_by_id("iron_shield")
	check(iron.power_score(bal) > wooden.power_score(bal), "rare shield scores higher than wooden")
	var knives := ItemDB.weapon_by_id("throwing_knives")
	var worn_knives := ItemDB.weapon_by_id("worn_throwing_knives")
	check(knives.power_score(bal) > worn_knives.power_score(bal), "knives > worn knives")
	check(ItemDB.weapon_by_id("serrated_bow").power_score(bal) > ItemDB.weapon_by_id("hunting_bow").power_score(bal), "bleed bow > hunting bow")
	check(ItemDB.weapon_by_id("venom_dagger").power_score(bal) > ItemDB.weapon_by_id("parry_dagger").power_score(bal) * 0.9, "venom dagger scored like a parry dagger + poison")


func _check_hitstop_setting() -> void:
	var old_path: String = MetaState.save_path
	var old_settings: Dictionary = MetaState.settings.duplicate(true)
	MetaState.save_path = "user://test_fix4_meta.json"
	MetaState.settings.erase("hitstop")
	check(SettingsMenu.hitstop_enabled(), "hit-stop on by default")
	var m: SettingsMenu = load("res://scenes/ui/settings_menu.tscn").instantiate()
	add_child(m)
	await wait(0.1)
	check(m.hitstop_check.button_pressed, "toggle shows default on")
	var lbl := m.find_child("HitstopLabel", true, false) as Label
	check(lbl != null and tr(lbl.text) != lbl.text, "hit-stop label translated (en)")
	m.hitstop_check.button_pressed = false
	check(MetaState.settings.get("hitstop") == false and not SettingsMenu.hitstop_enabled(), "toggle writes settings.hitstop = false")
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(MetaState.save_path))
	check(saved is Dictionary and (saved as Dictionary).get("settings", {}).get("hitstop", true) == false, "hit-stop setting saved to meta file")
	m.open()
	check(not m.hitstop_check.button_pressed, "reopened menu shows saved value")
	m.hitstop_check.button_pressed = true
	check(MetaState.settings.get("hitstop") == true, "toggle back on")
	var old_loc := TranslationServer.get_locale()
	TranslationServer.set_locale("de")
	check(tr("S_HITSTOP") == "Treffer-Stopp / Bildschirmwackeln", "German hit-stop text")
	TranslationServer.set_locale(old_loc)
	m.queue_free()
	DirAccess.remove_absolute(MetaState.save_path)
	MetaState.save_path = old_path
	MetaState.settings = old_settings
	await wait(0.05)
