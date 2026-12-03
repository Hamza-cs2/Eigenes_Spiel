extends TestCase
## C2: MetaState save/load/migrate (uses temp paths only).

const TMP := "user://test_c2_meta.json"
const TMP_LEGACY := "user://test_c2_legacy.cfg"


func _clean() -> void:
	for p in [TMP, TMP + ".tmp", TMP_LEGACY]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func _fresh() -> Node:
	var m: Node = load("res://scripts/autoload/meta_state.gd").new()
	m.save_path = TMP
	m.legacy_path = TMP_LEGACY
	return m


func run() -> void:
	_clean()
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "best_depth", 7)
	cfg.save(TMP_LEGACY)
	var m := _fresh()
	m.load_data()
	check(m.stats["best_level"] == 7, "legacy best level imported")
	check(FileAccess.file_exists(TMP), "meta.json written on first load")

	var n := [0]
	m.changed.connect(func(): n[0] += 1)
	m.add_shards(10)
	check(m.shards == 10 and n[0] == 1, "add_shards + changed")
	check(not m.spend_shards(11) and m.shards == 10, "overspend refused")
	check(m.spend_shards(4) and m.shards == 6, "spend ok")
	m.unlock(&"sword")
	m.unlock(&"sword")
	check(m.is_unlocked(&"sword") and m.unlocked.size() == 1, "unlock idempotent")
	m.set_perm_level(&"hp", 2)
	m.set_flag(&"hard_portal")
	m.set_setting("screen_shake", false)
	m.record_run({"kills": 5, "coins": 20, "level": 9, "loop": 1, "time": 30.0, "died": true})
	check(m.stats["runs"] == 1 and m.stats["best_level"] == 9 and m.stats["deaths"] == 1, "record_run")

	var m2 := _fresh()
	m2.load_data()
	check(m2.shards == 6, "shards persisted")
	check(m2.is_unlocked(&"sword"), "unlocks persisted")
	check(m2.get_perm_level(&"hp") == 2 and m2.get_perm_level(&"x") == 0, "perm levels")
	check(m2.get_flag(&"hard_portal") == true and m2.get_flag(&"nope") == false, "flags")
	check(m2.settings["screen_shake"] == false and m2.settings["volumes"]["Master"] == 1.0, "settings merged with defaults")
	check(m2.stats["kills"] == 5 and m2.stats["total_coins"] == 20, "stats persisted")
	check(not FileAccess.file_exists(TMP + ".tmp"), "no tmp file left")

	var f := FileAccess.open(TMP, FileAccess.WRITE)
	f.store_string("{ not json")
	f.close()
	m2.load_data()
	check(m2.shards == 0, "corrupt file falls back to defaults")
	f = FileAccess.open(TMP, FileAccess.WRITE)
	f.store_string('{"shards": 3}')
	f.close()
	m2.load_data()
	check(m2.shards == 3 and m2.version == 1, "old/versionless file migrated")
	for x in [m, m2]:
		x.free()
	_clean()
