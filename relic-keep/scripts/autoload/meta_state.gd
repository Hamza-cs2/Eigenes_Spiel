extends Node
## Persistent meta progression (survives permadeath). Saved to user://meta.json.
## Not wired into gameplay yet; see README "C2" for hook points.

signal changed

const VERSION := 1
const LEGACY_SAVE := "user://save.cfg"

## Override (e.g. in tests) to avoid touching the real save.
var save_path := "user://meta.json"
var legacy_path := LEGACY_SAVE

var version := VERSION
var shards := 0
var unlocked: Array[StringName] = []
var perm_upgrades: Dictionary = {}
var stats: Dictionary = {}
var settings: Dictionary = {}
var flags: Dictionary = {}


func _ready() -> void:
	load_data()


static func default_stats() -> Dictionary:
	return {"runs": 0, "deaths": 0, "kills": 0, "best_level": 0, "best_loop": 0, "total_coins": 0, "play_time": 0.0,
		"clears": 0, "fastest_clear": 0.0}


static func default_settings() -> Dictionary:
	return {
		"volumes": {"Master": 1.0, "Music": 1.0, "SFX": 1.0},
		"fullscreen": false, "screen_shake": true, "damage_numbers": true,
		"locale": "", "keybinds": {},
	}


func reset_defaults() -> void:
	version = VERSION
	shards = 0
	unlocked = []
	perm_upgrades = {}
	stats = default_stats()
	settings = default_settings()
	flags = {}


## Loads from save_path; creates defaults (and imports legacy best level) if missing/corrupt.
func load_data() -> void:
	reset_defaults()
	var loaded := false
	if FileAccess.file_exists(save_path):
		var f := FileAccess.open(save_path, FileAccess.READ)
		if f:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			f.close()
			if parsed is Dictionary:
				_apply(migrate(parsed))
				loaded = true
	if not loaded:
		_import_legacy()
		save()
	changed.emit()


## Upgrade an older data dict to VERSION. Add per-version steps here.
func migrate(data: Dictionary) -> Dictionary:
	var v := int(data.get("version", 0))
	# if v < 2: ... transform data ...
	v = VERSION
	data["version"] = v
	return data


func _apply(d: Dictionary) -> void:
	version = int(d.get("version", VERSION))
	shards = maxi(0, int(d.get("shards", 0)))
	unlocked = []
	for u in d.get("unlocked", []):
		if not unlocked.has(StringName(u)):
			unlocked.append(StringName(u))
	perm_upgrades = {}
	for k in d.get("perm_upgrades", {}):
		perm_upgrades[str(k)] = int(d["perm_upgrades"][k])
	stats = default_stats()
	stats.merge(d.get("stats", {}), true)
	settings = default_settings()
	_merge_deep(settings, d.get("settings", {}))
	flags = d.get("flags", {}).duplicate()


func _merge_deep(base: Dictionary, over: Dictionary) -> void:
	for k in over:
		if base.get(k) is Dictionary and over[k] is Dictionary:
			_merge_deep(base[k], over[k])
		else:
			base[k] = over[k]


func _import_legacy() -> void:
	if not FileAccess.file_exists(legacy_path):
		return
	var cfg := ConfigFile.new()
	if cfg.load(legacy_path) == OK:
		stats["best_level"] = maxi(stats["best_level"], int(cfg.get_value("progress", "best_depth", 0)))
		stats["runs"] = maxi(stats["runs"], int(cfg.get_value("progress", "runs_played", 0)))


func to_dict() -> Dictionary:
	var u: Array = []
	for s in unlocked:
		u.append(String(s))
	return {
		"version": VERSION, "shards": shards, "unlocked": u, "perm_upgrades": perm_upgrades,
		"stats": stats, "settings": settings, "flags": flags,
	}


## Writes to a tmp file then renames over the real one.
func save() -> bool:
	var tmp := save_path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("MetaState: cannot write %s" % tmp)
		return false
	f.store_string(JSON.stringify(to_dict(), "\t"))
	f.close()
	var da := DirAccess.open(tmp.get_base_dir())
	if da == null:
		return false
	if da.file_exists(save_path.get_file()):
		da.remove(save_path.get_file())
	return da.rename(tmp.get_file(), save_path.get_file()) == OK


func _changed(do_save := true) -> void:
	if do_save:
		save()
	changed.emit()


func add_shards(n: int) -> void:
	if n <= 0:
		return
	shards += n
	_changed()


func spend_shards(n: int) -> bool:
	if n < 0 or n > shards:
		return false
	shards -= n
	_changed()
	return true


func is_unlocked(id: StringName) -> bool:
	return unlocked.has(id)


func unlock(id: StringName) -> void:
	if unlocked.has(id):
		return
	unlocked.append(id)
	_changed()


func get_perm_level(id: StringName) -> int:
	return int(perm_upgrades.get(String(id), 0))


func set_perm_level(id: StringName, level: int) -> void:
	perm_upgrades[String(id)] = maxi(0, level)
	_changed()


func set_flag(id: StringName, value: Variant = true) -> void:
	flags[String(id)] = value
	_changed()


func get_flag(id: StringName, default: Variant = false) -> Variant:
	return flags.get(String(id), default)


func set_setting(key: String, value: Variant) -> void:
	settings[key] = value
	_changed()


## run: {kills, coins, level, loop, time, died}. Increments lifetime stats and saves.
func record_run(run: Dictionary) -> void:
	stats["runs"] += 1
	if run.get("died", true):
		stats["deaths"] += 1
	stats["kills"] += int(run.get("kills", 0))
	stats["total_coins"] += int(run.get("coins", 0))
	stats["play_time"] += float(run.get("time", 0.0))
	stats["best_level"] = maxi(int(stats["best_level"]), int(run.get("level", 0)))
	stats["best_loop"] = maxi(int(stats["best_loop"]), int(run.get("loop", 0)))
	_changed()


## B7: reached loop n (after the ending). Updates best_loop and saves.
func record_loop(n: int) -> void:
	if n <= int(stats.get("best_loop", 0)):
		return
	stats["best_loop"] = n
	_changed()


## B7: act-3 boss beaten in `loop` after `time` s (time of that loop). Counts clears, keeps the fastest.
func record_clear(_loop: int, time: float) -> void:
	stats["clears"] = int(stats.get("clears", 0)) + 1
	var best := float(stats.get("fastest_clear", 0.0))
	if time > 0.0 and (best <= 0.0 or time < best):
		stats["fastest_clear"] = time
	_changed()
