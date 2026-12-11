extends TestCase
## Q1: content validation. Scans data/, assets/, scripts/, scenes/ and checks that content is
## complete: icons exist, text keys resolve in en + de, sound ids are registered and have files,
## PNGs are pow2, room templates are valid, region/route data is consistent.
## Each problem is reported as its own failing check; a clean run adds one passing check per area.

const DATA_DIR := "res://data"
const ASSETS_DIR := "res://assets"
const TEMPLATE_DIR := "res://scenes/rooms/templates"
const SOUND_BANK := "res://data/audio/sound_bank.json"
const AUDIO_SCRIPT := "res://scripts/autoload/audio.gd"
const LOCALES: Array[String] = ["en", "de"]

## Content kinds (data/<kind>/) whose resource script has an `icon` field: it must be set.
## FIX4: relics/upgrades/statuses have an icon field since G3 -> required too.
const ICON_REQUIRED: Array[String] = ["weapons", "skills", "regions", "perm_upgrades", "relics", "upgrades", "statuses"]
## ALLOWLIST – kinds whose resource script has NO icon field (none left since G3).
const ICON_FIELD_MISSING: Array[String] = []
## Properties that hold a translation key (must resolve in en + de).
const KEY_PROPS: Array[String] = ["name_key", "desc_key", "effect_per_level"]
## Properties that hold a plain display name (must not be empty).
const NAME_PROPS: Array[String] = ["weapon_name", "skill_name", "item_name", "upgrade_name", "display_name"]

var _texts := {} # key -> {"en": String, "de": String}
var _bank := {} # "sfx"/"music" -> Dictionary
var _problems := 0


func run() -> void:
	_load_texts()
	_load_bank()
	_area("content .tres (icons, text keys)", _check_content)
	_area("text keys in dialogs + tr() literals", _check_text_usage)
	_area("translation CSVs registered", _check_translation_registration)
	_area("sound bank files", _check_bank_files)
	_area("sound ids used in code are registered", _check_sound_usage)
	_area("PNGs under assets/ are pow2", _check_pngs)
	_area("room templates", _check_templates)
	_area("region + route data", _check_regions_and_route)


func _area(label: String, fn: Callable) -> void:
	var before := _problems
	fn.call()
	check(_problems == before, "Q1: %s OK (%d problems)" % [label, _problems - before])


func _fail(msg: String) -> void:
	_problems += 1
	check(false, "Q1: " + msg)


# ---------------------------------------------------------------- helpers

static func _files(dir: String, ext: String, recursive := true) -> Array[String]:
	var out: Array[String] = []
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for f in d.get_files():
		var n := f.trim_suffix(".remap")
		if n.ends_with("." + ext):
			out.append(dir.path_join(n))
	if recursive:
		for sub in d.get_directories():
			if not sub.begins_with("."):
				out.append_array(_files(dir.path_join(sub), ext, true))
	out.sort()
	return out


func _load_texts() -> void:
	for path in _files("res://data/text", "csv", false):
		var f := FileAccess.open(path, FileAccess.READ)
		var header := f.get_csv_line()
		var cols := {}
		for i in header.size():
			cols[header[i]] = i
		while not f.eof_reached():
			var row := f.get_csv_line()
			if row.size() < 2 or row[0] == "":
				continue
			var entry := {}
			for loc in LOCALES:
				var i: int = cols.get(loc, -1)
				entry[loc] = row[i] if i >= 0 and i < row.size() else ""
			_texts[row[0]] = entry


func _load_bank() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SOUND_BANK))
	if data is Dictionary:
		_bank = data
	else:
		_fail("sound bank %s does not parse" % SOUND_BANK)


func _check_key(key: String, where: String) -> void:
	if key == "":
		_fail("%s: empty text key" % where)
		return
	if not _texts.has(key):
		_fail("%s: text key %s not in any data/text/*.csv" % [where, key])
		return
	for loc in LOCALES:
		if str(_texts[key][loc]).strip_edges() == "":
			_fail("%s: text key %s has no '%s' text" % [where, key, loc])


func _has_prop(o: Object, prop: String) -> bool:
	for p in o.get_property_list():
		if p.name == prop:
			return true
	return false


# ---------------------------------------------------------------- content

func _check_content() -> void:
	var paths := _files(DATA_DIR, "tres")
	check(paths.size() > 50, "Q1: found content .tres files (%d)" % paths.size())
	for path in paths:
		var kind := path.trim_prefix(DATA_DIR + "/").get_slice("/", 0)
		var res := load(path)
		if res == null:
			_fail("%s does not load" % path)
			continue
		if kind in ICON_REQUIRED:
			var icon: Variant = res.get("icon") if _has_prop(res, "icon") else null
			if not icon is Texture2D:
				_fail("%s: icon missing" % path)
			elif not ResourceLoader.exists((icon as Texture2D).resource_path):
				_fail("%s: icon file %s missing" % [path, (icon as Texture2D).resource_path])
		elif kind not in ICON_FIELD_MISSING and _has_prop(res, "icon") and res.get("icon") == null:
			_fail("%s: icon missing" % path)
		for prop in ["sprite", "texture"]:
			if _has_prop(res, prop) and res.get(prop) is Texture2D \
					and not ResourceLoader.exists((res.get(prop) as Texture2D).resource_path):
				_fail("%s: %s file missing" % [path, prop])
		for prop in KEY_PROPS:
			if _has_prop(res, prop):
				_check_key(str(res.get(prop)), path)
		for prop in NAME_PROPS:
			if _has_prop(res, prop) and str(res.get(prop)).strip_edges() == "":
				_fail("%s: %s is empty" % [path, prop])
		var base := path.get_file().get_basename()
		var ordered := RegEx.create_from_string("^\\d+_").sub(base, "") # allow "NN_" ordering prefix (lore notes)
		if _has_prop(res, "id") and kind != "upgrades" and str(res.get("id")) != base and str(res.get("id")) != ordered:
			_fail("%s: id '%s' != file name" % [path, res.get("id")])


func _check_text_usage() -> void:
	for path in _files("res://data/text/dialog", "json"):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not data is Dictionary:
			_fail("%s does not parse" % path)
			continue
		for section in ["lines", "choices"]:
			for entry in (data as Dictionary).get(section, []):
				for field in ["speaker", "text"]:
					if (entry as Dictionary).has(field):
						_check_key(str(entry[field]), path)
	# tr("UPPER_KEY") literals in code and scenes.
	var re := RegEx.create_from_string("\\btr\\(\\s*\"([A-Z][A-Z0-9_]+)\"\\s*\\)")
	for path in _files("res://scripts", "gd") + _files("res://scenes", "gd") + _files("res://scenes", "tscn"):
		for m in re.search_all(FileAccess.get_file_as_string(path)):
			_check_key(m.get_string(1), path)


func _check_translation_registration() -> void:
	var registered: PackedStringArray = ProjectSettings.get_setting("internationalization/locale/translations", PackedStringArray())
	for t in registered:
		if not ResourceLoader.exists(t):
			_fail("registered translation %s missing" % t)
	var d := DirAccess.open("res://data/text")
	for f in d.get_files():
		if f.ends_with(".translation") and not FileAccess.file_exists("res://data/text/%s.csv" % f.get_slice(".", 0)):
			_fail("data/text/%s has no source CSV (stale import output)" % f)
	for csv in _files("res://data/text", "csv", false):
		for loc in LOCALES:
			var t := "%s.%s.translation" % [csv.get_basename(), loc]
			if not registered.has(t):
				_fail("%s not in project.godot locale/translations" % t)


# ---------------------------------------------------------------- audio

func _check_bank_files() -> void:
	for cat in ["sfx", "music"]:
		var entries: Dictionary = _bank.get(cat, {})
		if entries.is_empty():
			_fail("sound bank has no '%s' entries" % cat)
		for id in entries:
			var file := str((entries[id] as Dictionary).get("file", ""))
			if file == "" or not FileAccess.file_exists(file):
				_fail("sound bank %s '%s': file '%s' missing" % [cat, id, file])


## Sound ids from Audio.sfx("x") / Audio.music("x") literals, plus string literals on lines that
## set a `*_sfx` / `music_id` value (exports in scripts, overrides in .tscn/.tres).
func _check_sound_usage() -> void:
	var call_re := RegEx.create_from_string("Audio\\.(sfx|music)\\(\\s*\"([^\"]+)\"")
	var var_re := RegEx.create_from_string("^\\s*(?:@export\\s+)?(?:var\\s+)?(\\w*_sfx|music_id)\\s*:?=")
	var str_re := RegEx.create_from_string("\"([a-z0-9_]+)\"")
	var paths := _files("res://scripts", "gd") + _files("res://scenes", "gd") + _files("res://scenes", "tscn") + _files(DATA_DIR, "tres")
	var used := 0
	for path in paths:
		if path == AUDIO_SCRIPT:
			continue # the autoload itself (doc examples, its own dictionaries)
		for line in FileAccess.get_file_as_string(path).split("\n"):
			for m in call_re.search_all(line):
				used += 1
				_check_sound(m.get_string(1), m.get_string(2), path)
			var vm := var_re.search(line)
			if vm:
				var cat := "music" if vm.get_string(1) == "music_id" else "sfx"
				for s in str_re.search_all(line.substr(vm.get_end())):
					used += 1
					_check_sound(cat, s.get_string(1), path)
	check(used > 15, "Q1: found sound id uses (%d)" % used)


func _check_sound(cat: String, id: String, where: String) -> void:
	if not (_bank.get(cat, {}) as Dictionary).has(id):
		_fail("%s: %s id '%s' not in sound_bank.json" % [where, cat, id])


# ---------------------------------------------------------------- textures

func _check_pngs() -> void:
	var paths := _files(ASSETS_DIR, "png")
	check(paths.size() > 20, "Q1: found PNGs (%d)" % paths.size())
	for path in paths:
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if img == null:
			_fail("%s does not load" % path)
		elif not PlaceholderMaker.is_pow2(img.get_width()) or not PlaceholderMaker.is_pow2(img.get_height()):
			_fail("%s is %dx%d (not pow2)" % [path, img.get_width(), img.get_height()])


# ---------------------------------------------------------------- rooms

func _check_templates() -> void:
	var count := 0
	for path in _files(TEMPLATE_DIR, "tscn", false):
		if path.get_file().begins_with("_"):
			continue
		count += 1
		var ps := load(path) as PackedScene
		if ps == null:
			_fail("%s does not load" % path)
			continue
		var room := ps.instantiate() as RoomTemplate
		if room == null:
			_fail("%s root is not a RoomTemplate" % path)
			continue
		_check_room(room, path.get_file())
		room.free()
	check(count > 10, "Q1: found room templates (%d)" % count)


func _check_room(room: RoomTemplate, n: String) -> void:
	var T := RoomTemplate.RoomType
	var tiles := room.get_node_or_null("Tiles") as TileMapLayer
	if tiles == null or tiles.tile_set == null:
		_fail("%s: no Tiles TileMapLayer with a tile set" % n)
	elif tiles.get_used_cells().is_empty():
		_fail("%s: Tiles are empty" % n)
	if room.size_tiles.x < 8 or room.size_tiles.y < 8:
		_fail("%s: size_tiles %s too small" % [n, room.size_tiles])
	var exits := room.get_exits()
	if exits.is_empty() and room.room_type != T.BOSS:
		_fail("%s: no RoomExit markers" % n)
	var rect := Rect2(Vector2.ZERO, Vector2(room.size_tiles * 16)).grow(1.0)
	for e in exits:
		if not rect.has_point(e.position):
			_fail("%s: exit %s outside the room" % [n, e.name])
	var need: Array[String] = []
	var needs := {
		T.START: ["PlayerSpawn"], T.END: ["LevelExit"], T.DEFENSE: ["RelicSpawn"],
		T.SHOP: ["ShopSlots", "Merchant"], T.MINIBOSS: ["BossSpawn"], T.BOSS: ["BossSpawn", "LevelExit"],
	}
	need.assign(needs.get(room.room_type, []))
	for m in need:
		if room.get_node_or_null(m) == null:
			_fail("%s (%s): marker %s missing" % [n, T.keys()[room.room_type], m])
	if room.room_type == T.SHOP and room.get_node_or_null("ShopSlots") and room.get_node("ShopSlots").get_child_count() == 0:
		_fail("%s: ShopSlots is empty" % n)
	if room.room_type == T.DEFENSE and not room is DefenseRoom:
		_fail("%s: DEFENSE room without defense_room.gd" % n)
	if room.room_type in [T.MINIBOSS, T.BOSS] and not room is BossArena:
		_fail("%s: boss room without boss_arena.gd" % n)
	if room.room_type == T.NORMAL and room.get_markers("EnemySpawns").is_empty():
		_fail("%s: NORMAL room without EnemySpawns markers" % n)


# ---------------------------------------------------------------- regions + route

func _check_regions_and_route() -> void:
	var regions := RegionData.load_all()
	check(regions.size() >= 9, "Q1: regions loaded (%d)" % regions.size())
	var ids := {}
	for rd in regions:
		var where := "region %s" % rd.id
		if ids.has(rd.id):
			_fail("%s: duplicate id" % where)
		ids[rd.id] = rd
		var music := rd.music_id if rd.music_id != "" else rd.id
		_check_sound("music", music, where)
		for kind in rd.enemy_weights:
			if not RoomTemplate.ENEMY_SCENES.has(kind):
				_fail("%s: unknown enemy kind '%s'" % [where, kind])
			elif float(rd.enemy_weights[kind]) <= 0.0:
				_fail("%s: enemy weight for '%s' <= 0" % [where, kind])
		for h in rd.hazards:
			if h == null:
				_fail("%s: null hazard scene" % where)
	var route := load("res://data/run/route.tres") as RouteData
	if route == null:
		_fail("data/run/route.tres does not load")
		return
	if route.acts.size() != GameState.ACTS:
		_fail("route has %d acts, GameState.ACTS = %d" % [route.acts.size(), GameState.ACTS])
	var routed := {}
	for i in route.acts.size():
		var act := route.acts[i]
		var where := "route act %d" % (i + 1)
		if i == 0 and act.first_region == "":
			_fail("%s: no first_region" % where)
		var normal: Array[String] = act.normal_pool.duplicate()
		if act.first_region != "":
			normal.append(act.first_region)
		if act.normal_pool.size() < 2:
			_fail("%s: normal_pool needs >= 2 regions (2 exit doors)" % where)
		for id in normal:
			routed[id] = true
			if not ids.has(id):
				_fail("%s: unknown region '%s'" % [where, id])
			elif (ids[id] as RegionData).is_hard:
				_fail("%s: hard region '%s' in the normal pool" % [where, id])
		routed[act.hard_region] = true
		if not ids.has(act.hard_region):
			_fail("%s: unknown hard region '%s'" % [where, act.hard_region])
		elif not (ids[act.hard_region] as RegionData).is_hard:
			_fail("%s: hard_region '%s' is not is_hard" % [where, act.hard_region])
		if act.boss_scene == "" or not ResourceLoader.exists(act.boss_scene):
			_fail("%s: boss scene '%s' missing" % [where, act.boss_scene])
	for id in ids:
		if not routed.has(id):
			_fail("region %s is never reached by the route" % id)
