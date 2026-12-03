class_name PermUpgradeData
extends Resource
## Permanent (meta) upgrade sold by the Blacksmith. Content = data/perm_upgrades/*.tres (auto-loaded).
## Level stored in MetaState.perm_upgrades[id]. `costs[i]` = shard price of level i+1.

const DIR := "res://data/perm_upgrades"

@export var id: StringName
@export var name_key := ""
@export var desc_key := ""
@export var icon: Texture2D
@export var max_level := 1
@export var costs: PackedInt32Array = PackedInt32Array()
## Text shown per level, e.g. "+10 max HP" (a translation key or plain text; passed through tr()).
@export var effect_per_level := ""
## Numeric amount per level (used by run-start application, e.g. 10 HP, 50 coins).
@export var amount_per_level := 0.0

static var _cache: Array[PermUpgradeData] = []


static func load_all() -> Array[PermUpgradeData]:
	if _cache.is_empty():
		var files := DirAccess.get_files_at(DIR)
		files.sort()
		for f in files:
			var n := f.trim_suffix(".remap")
			if n.ends_with(".tres"):
				var r := load(DIR + "/" + n) as PermUpgradeData
				if r:
					_cache.append(r)
	return _cache


static func by_id(upgrade_id: StringName) -> PermUpgradeData:
	for u in load_all():
		if u.id == upgrade_id:
			return u
	return null


func level() -> int:
	return MetaState.get_perm_level(id)


func is_maxed() -> bool:
	return level() >= max_level


## Price of the next level, or -1 if maxed.
func next_cost() -> int:
	var l := level()
	if l >= max_level or costs.is_empty():
		return -1
	return costs[mini(l, costs.size() - 1)]


func can_buy() -> bool:
	var c := next_cost()
	return c >= 0 and MetaState.shards >= c


func buy() -> bool:
	var c := next_cost()
	if c < 0 or not MetaState.spend_shards(c):
		return false
	MetaState.set_perm_level(id, level() + 1)
	MetaState.save()
	return true
