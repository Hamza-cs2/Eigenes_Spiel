extends Node
## Autoload "GameState": everything about the current run.
## Permadeath: when the run ends, all of this is thrown away. Only best_depth / runs_played are saved.

signal hp_changed(hp: int, max_hp: int)
signal items_changed
signal item_picked_up(item: ItemData)
signal coins_changed(coins: int)
signal upgrades_changed
signal keys_changed(keys: int)

const SAVE_PATH := "user://save.cfg"
const DAMAGE_NUMBER := preload("res://scenes/ui/damage_number.tscn")

const BASE_STATS := {
	"max_hp": 100.0,
	"damage": 10.0,
	"attack_speed": 1.0,
	"move_speed": 1.0,
	"dash_cooldown": 1.0, # multiplier, lower = faster
	"extra_jumps": 0.0,
	"lifesteal": 0.0, # fraction of damage dealt that heals you
	"crit_chance": 0.05,
	"armor": 0.0, # fraction of damage blocked (max 0.6)
	"heavy_damage": 1.0, # multiplier for the heavy attack (right mouse)
}

const ITEM_POOL: Array[ItemData] = [
	preload("res://resources/items/iron_ring.tres"),
	preload("res://resources/items/swift_boots.tres"),
	preload("res://resources/items/heart_charm.tres"),
	preload("res://resources/items/whetstone.tres"),
	preload("res://resources/items/light_gloves.tres"),
	preload("res://resources/items/leather_vest.tres"),
	preload("res://resources/items/feather_cape.tres"),
	preload("res://resources/items/vampire_fang.tres"),
	preload("res://resources/items/storm_sigil.tres"),
	preload("res://resources/items/berserker_brand.tres"),
	preload("res://resources/items/keepers_crown.tres"),
	preload("res://resources/items/blade_of_ages.tres"),
	preload("res://resources/items/hourglass_heart.tres"),
	preload("res://resources/items/wings_of_dawn.tres"),
	preload("res://resources/items/bloodstone.tres"),
]

var run_active := false
## Current level (region) number, starts at 1.
var depth := 0
var levels_since_defense := 0
var kills := 0
var defenses_won := 0
var defenses_lost := 0
var hp := 100
## Equipped relics (max MAX_RELICS). Only these give stats.
var items: Array[ItemData] = []
const MAX_RELICS := 3
## One spare relic (gives no stats).
var backpack: ItemData = null
## Permanent upgrades from scrolls this run: stat -> bonus.
var upgrades := {}
var upgrade_count := 0
## Lost when you die (permadeath).
var coins := 0
var keys := 0
var coins_collected := 0
var rng := RandomNumberGenerator.new()
var last_run := {}

var best_depth := 0
var runs_played := 0

## Node that floating effects (damage numbers, drops) get added to. Set by the Run to the current room.
var effects_root: Node = null

var _lifesteal_acc := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # so F11 also works in the pause menu
	_load_save()


## F11 switches between fullscreen and a big window.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen"):
		if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


# ---------------------------------------------------------------- run lifecycle

func start_new_run() -> void:
	run_active = true
	depth = 0
	levels_since_defense = 0
	kills = 0
	defenses_won = 0
	defenses_lost = 0
	items.clear()
	backpack = null
	upgrades.clear()
	upgrade_count = 0
	coins = 0
	keys = 0
	coins_collected = 0
	_lifesteal_acc = 0.0
	rng.randomize()
	hp = get_max_hp()
	items_changed.emit()
	hp_changed.emit(hp, get_max_hp())
	coins_changed.emit(coins)
	keys_changed.emit(keys)


func end_run() -> void:
	if not run_active:
		return
	run_active = false
	runs_played += 1
	var new_best := depth > best_depth
	best_depth = maxi(best_depth, depth)
	last_run = {
		"depth": depth,
		"kills": kills,
		"defenses_won": defenses_won,
		"defenses_lost": defenses_lost,
		"items": items.size(),
		"coins": coins_collected,
		"new_best": new_best,
	}
	_save()


# ---------------------------------------------------------------- stats & items

func get_stat(stat: String) -> float:
	var value: float = BASE_STATS.get(stat, 0.0)
	for item in items:
		value += float(item.stats.get(stat, 0.0))
	value += float(upgrades.get(stat, 0.0))
	match stat:
		"max_hp":
			value = maxf(value, 30.0)
		"attack_speed":
			value = maxf(value, 0.5)
		"move_speed":
			value = clampf(value, 0.5, 2.0)
		"dash_cooldown":
			value = maxf(value, 0.3)
		"armor":
			value = clampf(value, 0.0, 0.6)
		"crit_chance":
			value = clampf(value, 0.0, 1.0)
	return value


func get_max_hp() -> int:
	return roundi(get_stat("max_hp"))


func can_take_item() -> bool:
	return items.size() < MAX_RELICS or backpack == null


## Equips the relic, or puts it in the backpack. Returns false if both are full.
func add_item(item: ItemData) -> bool:
	if items.size() >= MAX_RELICS:
		if backpack != null:
			return false
		backpack = item
		items_changed.emit()
		item_picked_up.emit(item)
		return true
	items.append(item)
	var hp_bonus := int(item.stats.get("max_hp", 0))
	if hp_bonus > 0:
		hp += hp_bonus
	hp = clampi(hp + item.heal, 1, get_max_hp())
	items_changed.emit()
	item_picked_up.emit(item)
	hp_changed.emit(hp, get_max_hp())
	return true


## Removes an equipped relic (index) or the backpack relic (index -1) and returns it.
func remove_item(index: int) -> ItemData:
	var item: ItemData
	if index < 0:
		item = backpack
		backpack = null
	else:
		item = items[index]
		items.remove_at(index)
	hp = clampi(hp, 1, get_max_hp())
	items_changed.emit()
	hp_changed.emit(hp, get_max_hp())
	return item


## Puts `new_item` into an equipped slot (index) or the backpack (index -1) and returns the relic
## that was there. Used by the swap menu when you pick up a relic with full slots.
func replace_item(index: int, new_item: ItemData) -> ItemData:
	var old: ItemData
	if index < 0:
		old = backpack
		backpack = new_item
	else:
		old = items[index]
		items[index] = new_item
		var hp_bonus := int(new_item.stats.get("max_hp", 0)) - int(old.stats.get("max_hp", 0))
		if hp_bonus > 0:
			hp += hp_bonus
		hp = clampi(hp + new_item.heal, 1, get_max_hp())
	hp = clampi(hp, 1, get_max_hp())
	items_changed.emit()
	item_picked_up.emit(new_item)
	hp_changed.emit(hp, get_max_hp())
	return old


## Coins you get for selling (holding E on) a relic.
func sell_value(item: ItemData) -> int:
	return maxi(5, roundi(price_for(item.rarity) * SELL_SHARE / 5.0) * 5)


## Swaps the backpack relic with an equipped one (or just equips it if there's room).
func swap_backpack(index: int) -> void:
	if backpack == null:
		return
	var b := backpack
	backpack = null
	if index >= 0 and index < items.size():
		backpack = items[index]
		items[index] = b
	else:
		items.append(b)
	hp = clampi(hp, 1, get_max_hp())
	items_changed.emit()
	hp_changed.emit(hp, get_max_hp())


## Scroll upgrades. "rarity" uses ItemData.Rarity (0 common, 1 rare, 2 legendary): rarer ones are
## stronger and show up less often (see UPGRADE_WEIGHTS / roll_upgrade_options).
## To add one: add a line here. "stat" must be a key of BASE_STATS.
const UPGRADE_TYPES := [
	{"stat": "max_hp", "amount": 15.0, "text": "+15 max HP", "rarity": 0},
	{"stat": "damage", "amount": 2.0, "text": "+2 damage", "rarity": 0},
	{"stat": "attack_speed", "amount": 0.06, "text": "+6% attack speed", "rarity": 0},
	{"stat": "crit_chance", "amount": 0.03, "text": "+3% crit chance", "rarity": 0},
	{"stat": "armor", "amount": 0.03, "text": "+3% armor", "rarity": 0},
	{"stat": "move_speed", "amount": 0.05, "text": "+5% move speed", "rarity": 0},
	{"stat": "dash_cooldown", "amount": -0.08, "text": "-8% dash cooldown", "rarity": 0},
	{"stat": "heavy_damage", "amount": 0.25, "text": "+25% heavy attack damage", "rarity": 0},
	{"stat": "damage", "amount": 5.0, "text": "+5 damage", "rarity": 1},
	{"stat": "max_hp", "amount": 35.0, "text": "+35 max HP", "rarity": 1},
	{"stat": "crit_chance", "amount": 0.08, "text": "+8% crit chance", "rarity": 1},
	{"stat": "lifesteal", "amount": 0.02, "text": "+2% lifesteal", "rarity": 1},
	{"stat": "heavy_damage", "amount": 0.6, "text": "+60% heavy attack damage", "rarity": 1},
	{"stat": "extra_jumps", "amount": 1.0, "text": "+1 air jump", "rarity": 2},
	{"stat": "armor", "amount": 0.1, "text": "+10% armor", "rarity": 2},
	{"stat": "attack_speed", "amount": 0.2, "text": "+20% attack speed", "rarity": 2},
]
## Base chance weight per rarity. Rare and legendary get a bit more likely each level.
const UPGRADE_WEIGHTS := [10.0, 3.0, 0.8]
## Selling a relic gives this share of its shop price.
const SELL_SHARE := 0.4


## `count` DIFFERENT random upgrades, weighted by rarity (for the scroll choice menu).
func roll_upgrade_options(count: int) -> Array:
	var pool: Array = UPGRADE_TYPES.duplicate()
	var out := []
	var lvl := maxi(depth - 1, 0)
	while out.size() < count and not pool.is_empty():
		var weights: Array[float] = []
		var total := 0.0
		for up in pool:
			var w: float = UPGRADE_WEIGHTS[up.rarity] * (1.0 + 0.25 * lvl * up.rarity)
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


## Readable text for an upgrade total, e.g. "Crit Chance +11%" or "Damage +7".
static func format_stat(stat: String, value: float) -> String:
	var percent := stat in ["attack_speed", "move_speed", "dash_cooldown", "lifesteal", "crit_chance", "armor", "heavy_damage"]
	var num := "%d%%" % roundi(value * 100.0) if percent else str(snappedf(value, 0.01))
	return "%s %s%s" % [stat.capitalize(), "+" if value >= 0.0 else "", num]


## Scroll of power: permanent for this run.
func add_upgrade(upgrade: Dictionary) -> void:
	upgrades[upgrade.stat] = float(upgrades.get(upgrade.stat, 0.0)) + upgrade.amount
	upgrade_count += 1
	if upgrade.stat == "max_hp":
		hp += int(upgrade.amount)
	hp = clampi(hp, 1, get_max_hp())
	upgrades_changed.emit()
	hp_changed.emit(hp, get_max_hp())


func roll_item(rarity: ItemData.Rarity) -> ItemData:
	var options := ITEM_POOL.filter(func(i: ItemData) -> bool: return i.rarity == rarity)
	return options[rng.randi_range(0, options.size() - 1)]


## Normal room reward: mostly common, rare gets more likely on later levels.
func roll_room_reward() -> ItemData:
	var rare_chance := minf(0.2 + 0.08 * depth, 0.6)
	return roll_item(ItemData.Rarity.RARE if rng.randf() < rare_chance else ItemData.Rarity.COMMON)


## Relic rooms are rare: not on level 1, about every 2-3 levels.
func should_spawn_defense() -> bool:
	if depth < 2:
		return false
	return levels_since_defense >= 2 or rng.randf() < 0.4


# ---------------------------------------------------------------- coins & keys

func add_coins(amount: int) -> void:
	coins += amount
	coins_collected += amount
	coins_changed.emit(coins)


## Returns false (and spends nothing) if you can't afford it.
func spend_coins(amount: int) -> bool:
	if coins < amount:
		return false
	coins -= amount
	coins_changed.emit(coins)
	return true


func add_key() -> void:
	keys += 1
	keys_changed.emit(keys)


func use_key() -> bool:
	if keys <= 0:
		return false
	keys -= 1
	keys_changed.emit(keys)
	return true


## Prices scale with the level.
func price_for(rarity: ItemData.Rarity) -> int:
	var base: int = [60, 140, 300][rarity]
	return roundi(base * (1.0 + 0.15 * maxi(depth - 1, 0)) / 5.0) * 5


func vault_coin_cost() -> int:
	return 100 + 25 * maxi(depth - 1, 0)


# ---------------------------------------------------------------- health

func damage_player(amount: int) -> void:
	hp = maxi(hp - amount, 0)
	hp_changed.emit(hp, get_max_hp())


func heal_player(amount: int) -> void:
	if amount <= 0:
		return
	hp = mini(hp + amount, get_max_hp())
	hp_changed.emit(hp, get_max_hp())


func on_player_dealt_damage(amount: int) -> void:
	var ls := get_stat("lifesteal")
	if ls <= 0.0:
		return
	_lifesteal_acc += amount * ls
	if _lifesteal_acc >= 1.0:
		var heal := floori(_lifesteal_acc)
		_lifesteal_acc -= heal
		heal_player(heal)


# ---------------------------------------------------------------- difficulty

func enemy_hp_mult() -> float:
	return 1.0 + maxi(depth - 1, 0) * 0.3


func enemy_damage_mult() -> float:
	return 1.0 + maxi(depth - 1, 0) * 0.2


# ---------------------------------------------------------------- effects

func spawn_damage_number(pos: Vector2, amount: int, color := Color.WHITE) -> void:
	if not is_instance_valid(effects_root):
		return
	var dn := DAMAGE_NUMBER.instantiate()
	effects_root.add_child(dn)
	dn.setup(pos, str(amount), color)


## Tiny freeze-frame that makes hits feel heavy.
func hitstop(duration := 0.04) -> void:
	Engine.time_scale = 0.05
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0


# ---------------------------------------------------------------- save

func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "best_depth", best_depth)
	cfg.set_value("progress", "runs_played", runs_played)
	cfg.save(SAVE_PATH)


func _load_save() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		best_depth = cfg.get_value("progress", "best_depth", 0)
		runs_played = cfg.get_value("progress", "runs_played", 0)
