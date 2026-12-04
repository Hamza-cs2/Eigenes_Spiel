extends Node
## Autoload "ItemDB": loads every relic (data/relics/*.tres) and upgrade (data/upgrades/*.tres).
## Adding content = adding a .tres file. Works in exported builds (handles .remap files).

const RELIC_DIR := "res://data/relics"
const UPGRADE_DIR := "res://data/upgrades"
const WEAPON_DIR := "res://data/weapons"
const SKILL_DIR := "res://data/skills"

var relics: Array[ItemData] = []
var upgrades: Array[UpgradeData] = []
var weapons: Array[WeaponData] = []
var skills: Array[SkillData] = []


func _ready() -> void:
	reload()


func reload() -> void:
	relics.clear()
	upgrades.clear()
	weapons.clear()
	skills.clear()
	for k in _load_folder(SKILL_DIR):
		if k is SkillData:
			skills.append(k)
	for w in _load_folder(WEAPON_DIR):
		if w is WeaponData:
			weapons.append(w)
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


func weapon_by_id(id: String) -> WeaponData:
	for w in weapons:
		if w.id == id:
			return w
	return null


## Random weapon of that rarity (null if none exist).
func random_weapon(rarity: ItemData.Rarity, rng: RandomNumberGenerator = null) -> WeaponData:
	var options := weapons.filter(func(w: WeaponData) -> bool: return w.lootable and w.rarity == rarity)
	if options.is_empty():
		return null
	var i := rng.randi_range(0, options.size() - 1) if rng else randi_range(0, options.size() - 1)
	return options[i]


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
			var w: float = up.weight * (1.0 + Balance.get_default().upgrade_weight_per_level * level * up.rarity)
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


func skill_by_id(id: String) -> SkillData:
	for k in skills:
		if k.id == id:
			return k
	return null


## Random skill of that rarity (null if none exist).
func random_skill(rarity: ItemData.Rarity, rng: RandomNumberGenerator = null) -> SkillData:
	var options := skills.filter(func(k: SkillData) -> bool: return k.rarity == rarity and k.lootable)
	if options.is_empty():
		return null
	var i := rng.randi_range(0, options.size() - 1) if rng else randi_range(0, options.size() - 1)
	return options[i]
