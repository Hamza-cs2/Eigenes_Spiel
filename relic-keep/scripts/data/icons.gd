class_name Icons
extends RefCounted
## G3: single icon lookup for all content. `Icons.get_icon(kind, id)` / `Icons.of(resource)`.
## Order: the data resource's `icon` -> the predictable file `<DIRS[kind]>/<id>.png` -> FALLBACK.
## Kinds = folder names under data/: weapons, relics, skills, statuses, upgrades, regions, perm_upgrades,
## plus "pickups" (shard, key: no data, file only).
## Regenerate missing placeholder icons: tools/make_icons.tscn (see docs/ASSETS.md).

const DATA_ROOT := "res://data"
## Predictable icon folder per kind; the icon of id X is "<folder>/X.png".
const DIRS := {
	"weapons": "res://assets/sprites/icons/weapons",
	"skills": "res://assets/sprites/icons/skills",
	"regions": "res://assets/sprites/ui/regions",
	"perm_upgrades": "res://assets/sprites/ui/perm_upgrades",
	"relics": "res://assets/sprites/icons/relics",
	"upgrades": "res://assets/sprites/icons/upgrades",
	"statuses": "res://assets/sprites/icons/statuses",
	"pickups": "res://assets/sprites/icons/pickups",
}
## Ids of kind "pickups" (loot without a data .tres).
const PICKUP_IDS: Array[String] = ["shard", "key"]
const FALLBACK := "res://assets/sprites/icons/missing.png"

static var _index := {} # kind -> {id: Resource}


static func kinds() -> Array[String]:
	var out: Array[String] = []
	out.assign(DIRS.keys())
	return out


## Icon of content `id` of `kind`; never null (fallback icon) unless the fallback file is gone.
static func get_icon(kind: String, id: String) -> Texture2D:
	var res := get_data(kind, id)
	if res and "icon" in res and res.get("icon") is Texture2D:
		return res.get("icon")
	var p := icon_path(kind, id)
	if p != "" and ResourceLoader.exists(p):
		return load(p) as Texture2D
	return fallback()


## Rarity colour of a content resource (ItemData colours; white if it has no rarity).
static func rarity_color(res: Resource) -> Color:
	if res is ItemData:
		return (res as ItemData).rarity_color()
	if res != null and "rarity" in res:
		match int(res.get("rarity")):
			ItemData.Rarity.RARE:
				return Color(0.4, 0.65, 1.0)
			ItemData.Rarity.LEGENDARY:
				return Color(1.0, 0.65, 0.2)
		return Color(0.85, 0.85, 0.85)
	return Color.WHITE


## Icon of any content resource (WeaponData, ItemData, SkillData, StatusData, UpgradeData, ...).
static func of(res: Resource) -> Texture2D:
	if res == null:
		return fallback()
	if "icon" in res and res.get("icon") is Texture2D:
		return res.get("icon")
	return get_icon(kind_of(res), id_of(res))


static func fallback() -> Texture2D:
	return load(FALLBACK) as Texture2D if ResourceLoader.exists(FALLBACK) else null


## Predictable file path of the icon ("" for an unknown kind).
static func icon_path(kind: String, id: String) -> String:
	return "%s/%s.png" % [DIRS[kind], id] if DIRS.has(kind) else ""


## `id` property if set, else the .tres file name (relics have no id field).
static func id_of(res: Resource) -> String:
	var v: Variant = res.get("id") if "id" in res else null
	if v != null and str(v) != "":
		return str(v)
	return res.resource_path.get_file().get_basename()


## Kind = data folder the resource lives in (e.g. "relics").
static func kind_of(res: Resource) -> String:
	return res.resource_path.get_base_dir().get_file()


## Every id of a kind, sorted.
static func ids(kind: String) -> Array[String]:
	var out: Array[String] = []
	out.assign(_kind_index(kind).keys())
	if kind == "pickups":
		out.assign(PICKUP_IDS)
	out.sort()
	return out


static func get_data(kind: String, id: String) -> Resource:
	return _kind_index(kind).get(id)


## Forget the cache (after adding .tres files at runtime, e.g. in tools).
static func reload() -> void:
	_index.clear()


static func _kind_index(kind: String) -> Dictionary:
	if not _index.has(kind):
		var d := {}
		var dir := "%s/%s" % [DATA_ROOT, kind]
		if DIRS.has(kind) and DirAccess.dir_exists_absolute(dir):
			for f in DirAccess.get_files_at(dir):
				var n := f.trim_suffix(".remap")
				if n.ends_with(".tres"):
					var r := load("%s/%s" % [dir, n])
					if r:
						d[id_of(r)] = r
		_index[kind] = d
	return _index[kind]
