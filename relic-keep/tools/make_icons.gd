extends Node
## G3: generates placeholder icons for every content id and wires them into the data .tres.
## Run (from relic-keep/):  godot --headless --path . res://tools/make_icons.tscn [-- --force]
## then:                    godot --headless --import
## For each kind in Icons.DIRS and each data/<kind>/*.tres:
##  - icon file = Icons.icon_path(kind, id). Missing -> paint a 16x16 placeholder (IconArt silhouette).
##  - the .tres `icon` is pointed at that file (text patch, nothing else in the file changes).
## Existing icon files are never overwritten unless --force (redraws all DRAWN_KINDS PNGs).
## Art: shapes in tools/icon_art.gd, which shape/colours per id in SPEC below.
## Repaint an icon = overwrite its PNG (keep 16x16 or 32x32); no code or .tres change needed.

const SIZE := 16
const EXT_ID := "g3_icon"
## Kinds whose icons this tool paints (all of them).
const DRAWN_KINDS: Array[String] = [
	"weapons", "skills", "relics", "upgrades", "statuses", "pickups", "regions", "perm_upgrades",
]

## THE art table: id -> [shape (IconArt.SHAPES), primary colour, accent colour ("" = rarity colour)].
## Unknown ids fall back to KEYWORDS (substring of the id), then KIND_DEFAULT.
const SPEC := {
	# weapons
	"rusty_sword": ["sword", "a07a5a", "7a5a3a"], "broadsword": ["sword", "c8ccd8", ""],
	"ember_blade": ["sword", "ff7a30", "ffd040"], "greatsword": ["greatsword", "b8c0d0", ""],
	"hand_axe": ["axe", "b0b4bc", ""], "mace": ["mace", "9098a8", "e0c050"],
	"war_hammer": ["hammer", "8890a0", "ffb040"], "rapier": ["rapier", "e0e4f0", "e0b040"],
	"spear": ["spear", "c0c4cc", "c03030"], "frost_spear": ["spear", "a0e8ff", "4080ff"],
	"hunting_bow": ["bow", "9a6a3a", "d0d0d0"], "serrated_bow": ["bow", "702828", "e0e0e0"],
	"hand_crossbow": ["crossbow", "8a6a4a", "c0c4cc"], "throwing_knives": ["knives", "c8ccd8", "6a4a2a"],
	"parry_dagger": ["dagger", "d8dce8", "e0b040"], "venom_dagger": ["dagger", "80e060", "306020"],
	"wooden_shield": ["shield", "9a6a3a", "6a6a6a"], "iron_shield": ["shield", "a0a8b8", "505868"],
	"test_buckler": ["buckler", "8a8070", "c0c0c0"],
	# relics
	"iron_ring": ["ring", "a8acb4", "c03030"], "alchemist_vial": ["potion", "", "60e080"],
	"archmage_sigil": ["sigil", "8060e0", "e0d0ff"], "berserker_brand": ["sigil", "a02020", "ff8040"],
	"blade_of_ages": ["sword", "f0d060", "ffffff"], "bloodstone": ["gem", "c01830", "ff8080"],
	"cinder_idol": ["idol", "6a5a50", "ff7a20"], "duelists_mark": ["target", "d0d0d0", "e03030"],
	"feather_cape": ["feather", "e8e8f0", "8090c0"], "heart_charm": ["heart", "f05070", "ffffff"],
	"hourglass_heart": ["hourglass", "c0e8ff", "e04060"], "keepers_crown": ["crown", "f0c040", "40c0ff"],
	"leather_vest": ["vest", "8a5a30", "e0c060"], "light_gloves": ["glove", "d8c8a0", "8a6a40"],
	"plague_censer": ["censer", "707860", "a0e040"], "sage_beads": ["beads", "c09060", "60a0e0"],
	"storm_sigil": ["bolt", "f0f060", "60a0ff"], "swift_boots": ["boots", "7a5030", "60e0ff"],
	"tower_buckle": ["buckle", "c0c0c8", "e0b040"], "vampire_fang": ["fang", "f0ece0", "c01020"],
	"whetstone": ["whetstone", "8a8a90", "d0d8e0"], "wings_of_dawn": ["wings", "fff0c0", "ffa040"],
	# skills
	"fire_bomb": ["bomb", "303040", "ffb030"], "bear_trap": ["trap", "8a8a90", "6a4a2a"],
	"frost_nova": ["nova", "a0e8ff", "ffffff"], "crossbow_turret": ["turret", "a0a4ac", "e0b040"],
	"relic_barrier": ["barrier", "80c0ff", "f0d060"], "shadow_step": ["shadow", "4a3a6a", "a080e0"],
	"test_pulse": ["pulse", "c080ff", "ffffff"],
	# statuses (primary "" = the status tint)
	"burn": ["flame", "", "ffe060"], "poison": ["droplet", "", "e0ffa0"], "bleed": ["droplet", "", "ffa0a0"],
	"freeze": ["snowflake", "", "ffffff"], "stun": ["star", "", "fff0a0"], "root": ["vine", "", "a0e060"],
	# regions (door / map / codex)
	"prison_depths": ["key", "8a8a90", "c04040"], "toxic_sewers": ["droplet", "70c040", "d0ff80"],
	"ossuary": ["skull", "e8e0c8", "403830"], "frozen_ramparts": ["snowflake", "a0e8ff", "ffffff"],
	"clock_tower": ["hourglass", "d0b070", "f0e0a0"], "throne_of_ash": ["crown", "504048", "ff6020"],
	"sunken_catacombs": ["rune", "4a6a70", "60e0c0"], "collapsing_mine": ["shard", "a07050", "f0c040"],
	"cursed_cathedral": ["sigil", "6a3a8a", "e080ff"],
	# perm upgrades (hub blacksmith)
	"flask_charges": ["potion", "", "e04050"], "flask_heal": ["potion", "", "ff80c0"],
	"max_hp": ["heart", "e04050", "ffffff"], "max_mp": ["droplet", "4080ff", "c0e0ff"],
	"shard_keep": ["shard", "60e0f0", "f0c040"], "shop_reroll": ["beads", "f0c040", "c08030"],
	"start_coins": ["ring", "f0c040", "fff0a0"], "starting_relic": ["gem", "c060e0", "ffffff"],
	# pickups
	"shard": ["shard", "60e0f0", "ffffff"], "key": ["key", "f0c040", "fff0a0"],
}
## Upgrades: glyph by `stat` (+ green arrow overlay); primary colour per stat, accent = rarity.
const STAT_SPEC := {
	"max_hp": ["heart", "e04050"], "damage": ["sword", "c8ccd8"], "attack_speed": ["chevrons", "f0d060"],
	"armor": ["shield", "a0a8b8"], "block_power": ["buckler", "a0a8b8"], "crit_chance": ["target", "f06040"],
	"move_speed": ["boots", "8a5a30"], "dash_cooldown": ["shadow", "6a5a9a"], "extra_jumps": ["wings", "e8e8f0"],
	"flask_heal": ["potion", "e04050"], "heavy_damage": ["hammer", "9098a8"], "lifesteal": ["fang", "f0ece0"],
	"max_mp": ["droplet", "4080ff"], "mp_regen": ["pulse", "4080ff"], "parry_heal": ["dagger", "d8dce8"],
	"skill_cooldown": ["hourglass", "c0e8ff"], "status_damage": ["skull", "c0e080"],
	"dmg_vs_burning": ["flame", "ff7a30"],
}
const KEYWORDS := {
	"crossbow": "crossbow", "bow": "bow", "shield": "shield", "buckler": "buckler", "dagger": "dagger",
	"knife": "knives", "knives": "knives", "spear": "spear", "axe": "axe", "hammer": "hammer",
	"mace": "mace", "rapier": "rapier", "greatsword": "greatsword", "sword": "sword", "blade": "sword",
	"ring": "ring", "amulet": "amulet", "charm": "amulet", "pendant": "amulet", "stone": "gem",
	"gem": "gem", "crown": "crown", "boot": "boots", "cape": "feather", "feather": "feather",
	"wing": "wings", "skull": "skull", "bone": "skull", "rune": "rune", "sigil": "sigil", "vial": "potion",
	"potion": "potion", "scroll": "scroll", "glove": "glove", "fang": "fang", "idol": "idol",
	"heart": "heart", "bomb": "bomb", "trap": "trap", "fire": "flame", "frost": "snowflake",
}
const KIND_DEFAULT := {
	"weapons": "sword", "relics": "gem", "skills": "rune", "statuses": "star", "upgrades": "scroll",
	"pickups": "gem",
}

var _made := 0
var _patched := 0


func _ready() -> void:
	var force := "--force" in OS.get_cmdline_user_args()
	var err := run(force)
	print("make_icons: %d drawn, %d .tres patched%s" % [_made, _patched, "" if err == OK else " (errors)"])
	get_tree().quit(0 if err == OK else 1)


func run(force := false) -> Error:
	var result := OK
	if force or not _file_exists(Icons.FALLBACK):
		_save(_draw_missing(), Icons.FALLBACK)
	Icons.reload()
	for kind in Icons.kinds():
		if not kind in DRAWN_KINDS:
			continue
		for id in Icons.ids(kind):
			var res := Icons.get_data(kind, id)
			var target := Icons.icon_path(kind, id)
			if force or not _file_exists(target):
				if _save(draw_icon(kind, res, id), target) != OK:
					result = FAILED
				_made += 1
			if res == null or not "icon" in res:
				continue
			var cur := ""
			if res.get("icon") is Texture2D:
				cur = (res.get("icon") as Texture2D).resource_path
			if cur != target:
				if _patch_tres(res.resource_path, target) != OK:
					push_error("make_icons: could not patch %s" % res.resource_path)
					result = FAILED
				_patched += 1
	Icons.reload()
	return result


## [shape, primary, accent] for an id (SPEC > STAT_SPEC for upgrades > KEYWORDS > KIND_DEFAULT).
static func spec_for(kind: String, res: Resource, id: String) -> Array:
	var rar := Icons.rarity_color(res) if res else Color(0.85, 0.85, 0.85)
	var tint := (res as StatusData).tint if res is StatusData else Color(0.8, 0.8, 0.85)
	var shape := ""
	var primary := ""
	var accent := ""
	if SPEC.has(id):
		shape = SPEC[id][0]
		primary = SPEC[id][1]
		accent = SPEC[id][2]
	elif kind == "upgrades" and res and STAT_SPEC.has(str(res.get("stat"))):
		shape = STAT_SPEC[str(res.get("stat"))][0]
		primary = STAT_SPEC[str(res.get("stat"))][1]
	else:
		for k: String in KEYWORDS:
			if k in id:
				shape = KEYWORDS[k]
				break
		if shape == "":
			shape = KIND_DEFAULT.get(kind, "gem")
		primary = "%06x" % (id.hash() & 0xffffff)
	var p := Color.from_string(primary, tint) if primary != "" else tint
	if primary == "" and not res is StatusData:
		p = rar
	var a := Color.from_string(accent, rar) if accent != "" else rar
	return [shape, p, a]


static func draw_icon(kind: String, res: Resource, id: String) -> Image:
	var s := spec_for(kind, res, id)
	return IconArt.draw(s[0], s[1], s[2], kind == "upgrades")


static func _draw_missing() -> Image:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y in SIZE:
		for x in SIZE:
			img.set_pixel(x, y, Color(1, 0, 1) if (x / 4 + y / 4) % 2 == 0 else Color(0.1, 0.1, 0.1))
	return img


static func _save(img: Image, path: String) -> Error:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	return img.save_png(ProjectSettings.globalize_path(path))


static func _file_exists(path: String) -> bool:
	return FileAccess.file_exists(ProjectSettings.globalize_path(path)) or FileAccess.file_exists(path)


## Points `icon` of a .tres at `tex_path` (adds/replaces one ext_resource + the icon line).
static func _patch_tres(tres_path: String, tex_path: String) -> Error:
	var abs_path := ProjectSettings.globalize_path(tres_path)
	var text := FileAccess.get_file_as_string(abs_path)
	if text == "":
		return ERR_FILE_CANT_READ
	var lines := Array(text.split("\n"))
	var icon_re := RegEx.create_from_string("^icon = ExtResource\\(\"([^\"]+)\"\\)")
	var old_id := ""
	var icon_line := -1
	var script_line := -1
	var last_ext := -1
	var in_resource := false
	for i in lines.size():
		var l: String = lines[i]
		if l.begins_with("[ext_resource"):
			last_ext = i
		if l.begins_with("[resource]"):
			in_resource = true
		elif l.begins_with("["):
			in_resource = false
		if in_resource:
			var m := icon_re.search(l)
			if m:
				icon_line = i
				old_id = m.get_string(1)
			elif l.begins_with("script = ") and script_line < 0:
				script_line = i
	var ext_line := "[ext_resource type=\"Texture2D\" path=\"%s\" id=\"%s\"]" % [tex_path, EXT_ID]
	if icon_line >= 0:
		lines[icon_line] = "icon = ExtResource(\"%s\")" % EXT_ID
		# Drop the old ext_resource if nothing else uses it.
		if old_id != "" and old_id != EXT_ID and text.count("ExtResource(\"%s\")" % old_id) == 1:
			for i in lines.size():
				if (lines[i] as String).begins_with("[ext_resource") and ("id=\"%s\"" % old_id) in lines[i]:
					lines.remove_at(i)
					if last_ext >= i:
						last_ext -= 1
					break
	elif script_line >= 0:
		lines.insert(script_line + 1, "icon = ExtResource(\"%s\")" % EXT_ID)
	else:
		return ERR_PARSE_ERROR
	var existing := -1
	for i in lines.size():
		if (lines[i] as String).begins_with("[ext_resource") and ("id=\"%s\"" % EXT_ID) in lines[i]:
			existing = i
	if existing >= 0:
		lines[existing] = ext_line
	elif last_ext >= 0:
		lines.insert(last_ext + 1, ext_line)
	else:
		lines.insert(1, "")
		lines.insert(2, ext_line)
	var out := "\n".join(PackedStringArray(lines))
	var f := FileAccess.open(abs_path, FileAccess.WRITE)
	if f == null:
		return ERR_FILE_CANT_WRITE
	f.store_string(out)
	return OK
