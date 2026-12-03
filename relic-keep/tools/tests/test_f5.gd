extends TestCase
## F5: every tr() key used in UI scenes/scripts exists in the CSVs; locale switching works.


func _csv_keys() -> Dictionary:
	var keys := {}
	var dir := DirAccess.open("res://data/text")
	for f in dir.get_files():
		if f.ends_with(".csv"):
			var fa := FileAccess.open("res://data/text/" + f, FileAccess.READ)
			fa.get_csv_line() # header
			while not fa.eof_reached():
				var row := fa.get_csv_line()
				if row.size() >= 3 and row[0] != "":
					keys[row[0]] = row
	return keys


func run() -> void:
	var keys := _csv_keys()
	check(keys.size() > 40, "ui.csv loaded (%d keys)" % keys.size())
	var re := RegEx.create_from_string("\\b(?:tr\\(|text = )\"([A-Z][A-Z0-9_]+_[A-Z0-9_]+)\"")
	var re2 := RegEx.create_from_string("\"((?:HUD|INV|MAP|UPG|GO|MENU|PAUSE)_[A-Z0-9_]+)\"")
	var used := {}
	for d in ["res://scenes/ui", "res://scripts/ui"]:
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".tscn") or f.ends_with(".gd"):
				var src := FileAccess.get_file_as_string(d + "/" + f)
				for m in re.search_all(src) + re2.search_all(src):
					used[m.get_string(1)] = f
	check(used.size() > 30, "found used keys (%d)" % used.size())
	for k in used:
		check(keys.has(k), "key %s (in %s) exists in CSV" % [k, used[k]])
	for k in keys:
		check(keys[k][2] != "", "key %s has a German text" % k)
	var old := TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	check(tr("MENU_START") == "Start Run", "en: Start Run")
	check(tr("GO_STATS").contains("\n"), "newline in GO_STATS preserved")
	TranslationServer.set_locale("de")
	check(tr("MENU_START") == "Durchlauf starten", "de translation applies")
	check(tr("HUD_COINS") % 5 == "Münzen: 5", "de format() works")
	TranslationServer.set_locale("en")
	check(tr("MENU_START") == "Start Run", "back to en")
	TranslationServer.set_locale(old)
