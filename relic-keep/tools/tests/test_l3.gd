extends TestCase
## L3: dialog content – every key in en + de, every NPC / boss has lines, conditions pick variants.

const DIALOG_DIR := "res://data/text/dialog/"
const HUB_NPCS := {"res://scenes/npc/old_keeper.tscn": "dialog", "res://scenes/hub/blacksmith.tscn": "bark",
	"res://scenes/hub/collector.tscn": "bark"}


## key -> [en, de] from every CSV in data/text.
func _all_csv_keys() -> Dictionary:
	var out := {}
	for f in DirAccess.get_files_at("res://data/text/"):
		if not f.ends_with(".csv"):
			continue
		var fa := FileAccess.open("res://data/text/" + f, FileAccess.READ)
		var head := fa.get_csv_line()
		var en := head.find("en")
		var de := head.find("de")
		while not fa.eof_reached():
			var row := fa.get_csv_line()
			if row.size() > maxi(en, de) and row[0] != "":
				out[row[0]] = [row[en], row[de]]
	return out


func _dialog_files() -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(DIALOG_DIR):
		if f.ends_with(".json"):
			out.append(f.get_basename())
	return out


func run() -> void:
	var saved_flags := MetaState.flags.duplicate(true)
	var saved_stats := MetaState.stats.duplicate(true)
	var saved_loop := GameState.loop
	var saved_locale := TranslationServer.get_locale()
	MetaState.stats = MetaState.stats.duplicate(true)

	# --- every key used by any dialog / bark file exists in en + de (and is translated in both locales)
	var csv := _all_csv_keys()
	var missing: Array = []
	var used := 0
	for id in _dialog_files():
		for key in DialogPicker.all_keys(DialogBox.load_dialog(id)):
			if key == "":
				continue
			used += 1
			var row: Array = csv.get(key, ["", ""])
			if str(row[0]).strip_edges() == "" or str(row[1]).strip_edges() == "":
				missing.append(id + ":" + key)
	check(used > 60, "dialog files use many keys (%d)" % used)
	check(missing.is_empty(), "every dialog key has en + de text %s" % [missing])
	var bad: Array = []
	var fa := FileAccess.open("res://data/text/l3_dialog.csv", FileAccess.READ)
	fa.get_csv_line()
	var l3_keys := PackedStringArray()
	while not fa.eof_reached():
		var r := fa.get_csv_line()
		if r.size() < 3 or r[0] == "":
			continue
		l3_keys.append(r[0])
		if r[1] == "" or r[2] == "" or r[1].count("%d") != r[2].count("%d") or r[1] == r[2]:
			bad.append(r[0])
	check(l3_keys.size() >= 70 and bad.is_empty(), "l3_dialog.csv: %d keys, en/de filled + same placeholders %s" % [l3_keys.size(), bad])
	var untranslated: Array = []
	for loc: String in ["en", "de"]:
		TranslationServer.set_locale(loc)
		for key in l3_keys:
			if TranslationServer.translate(key) == key:
				untranslated.append(loc + ":" + key)
	TranslationServer.set_locale(saved_locale)
	check(untranslated.is_empty(), "l3 keys resolve in en and de %s" % [untranslated.slice(0, 4)])

	# --- every hub NPC / the shopkeeper / every boss has lines
	MetaState.flags = {}
	for path: String in HUB_NPCS:
		var npc: Npc = load(path).instantiate()
		var has := false
		if HUB_NPCS[path] == "dialog":
			has = not DialogPicker.pick(DialogBox.load_dialog(npc.dialog_id), false).get("lines", []).is_empty()
		else:
			has = DialogPicker.pick_bark(npc.bark_id, false) != ""
		check(has, "%s has lines" % path.get_file())
		npc.free()
	var merchant: Node = load("res://scenes/items/merchant.tscn").instantiate()
	check(DialogPicker.pick_bark(str(merchant.get("bark_id")), false) != "", "shopkeeper has barks")
	merchant.free()
	var bosses := 0
	for f in DirAccess.get_files_at("res://scenes/enemies/"):
		if not f.ends_with(".tscn"):
			continue
		var e: Node = load("res://scenes/enemies/" + f).instantiate()
		if e is BossEnemy:
			bosses += 1
			var id := BossPresentation.intro_id(e)
			check(id != "" and DialogPicker.pick_bark(id, false) != "", "boss %s has an intro line (%s)" % [f, id])
		e.free()
	check(bosses >= 4, "all boss scenes checked (%d)" % bosses)

	# --- conditions: first visit -> sets flag, later visits differ; deaths / loops
	var ok := DialogBox.load_dialog("old_keeper_intro")
	var first := DialogPicker.pick(ok)
	check(first["lines"][0]["text"] == "L3_OK_FIRST_1" and first["lines"][0]["speaker"] == "DLG_OLD_KEEPER_NAME", "Old Keeper: first meeting lines")
	check(MetaState.get_flag(&"l3_met_old_keeper"), "first meeting sets its flag")
	MetaState.stats["deaths"] = 0
	MetaState.stats["clears"] = 0
	MetaState.stats["best_loop"] = 0
	var later := DialogPicker.pick(ok)
	check(later["lines"][0]["text"] == "L3_OK_AGAIN" and later["lines"].size() == 2, "later visit: greeting + random hint")
	MetaState.stats["clears"] = 1
	check(DialogPicker.pick(ok)["lines"][0]["text"] == "L3_OK_CLEAR_1", "after the first clear: Ash King lines once")
	check(DialogPicker.pick(ok)["lines"][0]["text"] != "L3_OK_CLEAR_1", "...and not again")
	check(DialogPicker.matches({"min_deaths": 0, "max_deaths": 0}) and not DialogPicker.matches({"min_deaths": 1}), "deaths conditions")
	GameState.loop = 2
	check(DialogPicker.matches({"min_loop": 2}) and not DialogPicker.matches({"max_loop": 1}), "loop conditions")
	check(not DialogPicker.matches({"chance": 0.0}) and DialogPicker.matches({"chance": 1.0}), "chance condition")

	# --- boss intro: first meeting line, then others
	var keeper: Node = load("res://scenes/enemies/keeper.tscn").instantiate()
	check(BossPresentation.intro_line_key(keeper) == "L3_KEEPER_FIRST", "Keeper: first intro line")
	check(BossPresentation.intro_line_key(keeper) != "L3_KEEPER_FIRST", "Keeper: later intro differs")
	keeper.free()
	var pres: BossPresentation = load("res://scenes/ui/boss_presentation.tscn").instantiate()
	check(pres.has_node("Card/Root/Band/Line"), "boss card has an intro Line label")
	pres.free()

	# --- hub NPC bark on approach
	var bs: Blacksmith = load("res://scenes/hub/blacksmith.tscn").instantiate()
	bs.position = Vector2(6000, 6000)
	add_child(bs)
	await get_tree().process_frame
	bs._set_inside(true)
	check(bs.bark_label.visible and bs.bark_label.text == tr("L3_BS_FIRST"), "Blacksmith greets on first approach")
	bs._set_inside(false)
	check(not bs.bark_label.visible, "bark hides when leaving")
	bs.queue_free()
	var shop: Node = load("res://scenes/items/merchant.tscn").instantiate()
	shop.position = Vector2(6200, 6000)
	add_child(shop)
	await get_tree().process_frame
	check(shop.call("greet") == "L3_SHOP_FIRST", "shopkeeper: first greeting")
	shop.queue_free()

	# --- ending + loop texts depend on the loop
	GameState.loop = 2
	var end: EndingScreen = load("res://scenes/ui/ending_screen.tscn").instantiate()
	add_child(end)
	await get_tree().process_frame
	check(end.line_keys[0] == "L3_END_L2_1" and end.text_label.text == tr("L3_END_L2_1"), "ending lines for loop 2")
	check(end.loop_label.text == tr("L3_LOOP_MID") % 3, "loop label: mid-loop text, loop 3")
	end.queue_free()
	GameState.loop = 0
	end = load("res://scenes/ui/ending_screen.tscn").instantiate()
	add_child(end)
	await get_tree().process_frame
	check(end.line_keys[0] == "LORE_ENDING_1" and end.loop_label.text == tr("LORE_LOOP") % 1, "first ending keeps the original lines")
	end.queue_free()
	await get_tree().process_frame

	GameState.loop = saved_loop
	MetaState.stats = saved_stats
	MetaState.flags = saved_flags
	MetaState.save()
