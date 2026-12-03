extends Node
## Autoload "ItemDB": loads every relic (data/relics/*.tres) and upgrade (data/upgrades/*.tres).
## Adding content = adding a .tres file. Works in exported builds (handles .remap files).

const RELIC_DIR := "res://data/relics"
const UPGRADE_DIR := "res://data/upgrades"

var relics: Array[ItemData] = []
var upgrades: Array[UpgradeData] = []


func _ready() -> void:
	reload()


func reload() -> void:
	relics.clear()
	upgrades.clear()
	for r in _load_folder(RELIC_DIR):
		if r is ItemData:
			relics.append(r)
	for u in _load_folder(UPGRADE_DIR):
		if u is UpgradeData:
			upgrades.append(u)


func _load_folder(dir_path: String) -> Array[Resource]:
	var out: Array[Resource] = []
	var names := DirAccess.get_files_at(dir_path)
	names.sort()
	for f in names:
		var n := f.trim_suffix(".remap")
		if n.ends_with(".tres"):
			var res := load("%s/%s" % [dir_path, n])
			if res:
				out.append(res)
	return out


func relics_of_rarity(rarity: ItemData.Rarity) -> Array[ItemData]:
	return relics.filter(func(i: ItemData) -> bool: return i.rarity == rarity)


func random_relic(rarity: ItemData.Rarity, rng: RandomNumberGenerator) -> ItemData:
	var options := relics_of_rarity(rarity)
	return options[rng.randi_range(0, options.size() - 1)]


## `count` DIFFERENT upgrades, weighted by rarity weight (rarer get likelier with `level`).
func roll_upgrades(count: int, level: int, rng: RandomNumberGenerator) -> Array[UpgradeData]:
	var pool: Array[UpgradeData] = upgrades.duplicate()
	var out: Array[UpgradeData] = []
	while out.size() < count and not pool.is_empty():
		var weights: Array[float] = []
		var total := 0.0
		for up in pool:
			var w: float = up.weight * (1.0 + 0.25 * level * up.rarity)
			weights.append(w)
			total += w
		var roll := rng.randf() * total
		var pick := pool.size() - 1
		for i in pool.size():
			roll -= weights[i]
			if roll <= 0.0:
				pick = i
				break
		out.append(pool[pick])
		pool.remove_at(pick)
	return out
