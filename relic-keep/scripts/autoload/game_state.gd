extends Node
## Autoload "GameState": everything about the current run.
## Permadeath: when the run ends, all of this is thrown away. Only best_depth / runs_played are saved.

signal hp_changed(hp: int, max_hp: int)
signal items_changed
signal item_picked_up(item: ItemData)
signal coins_changed(coins: int)
signal upgrades_changed
signal keys_changed(keys: int)
signal flask_changed(charges: int, max_charges: int)
signal skills_changed
signal shards_changed(run_shards: int)
## MP (mana for skills). Interface fixed here; regen/costs implemented in task K6.
signal mp_changed(mp: float, max_mp: float)
## Emitted when a skill could not be cast for lack of MP (HUD flashes).
signal mp_denied
## S1: a weapon was equipped through equip_weapon() (pickups, shop). Not fired for the start kit.
signal weapon_equipped(weapon: WeaponData)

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
	"skill_cooldown": 1.0, # multiplier, lower = faster skills
	"max_mp": 0.0, # bonus on top of Balance.max_mp
	"mp_regen": 1.0, # multiplier for MP regen
	# K5 synergy stats (all 0 = off)
	"status_damage": 0.0, # +fraction damage of status ticks (burn, poison, bleed) on enemies
	"block_power": 0.0, # fraction less damage on shield-blocked hits (max 0.9)
	"dmg_vs_burning": 0.0, # +fraction damage vs burning enemies
	"parry_heal": 0.0, # HP healed on a successful parry
	"flask_heal": 0.0, # + fraction of max HP per flask (see flask_heal_pct)
}

## K1 skills: 2 slots (null = empty), remaining cooldown per slot in seconds. Kept on loop.
const SKILL_SLOTS := 2
var skills: Array = [null, null]
var skill_cd: Array[float] = [0.0, 0.0]
var _skill_cd_total: Array[float] = [0.0, 0.0]

var run_active := false
## FIX3/Q0: != 0 -> start_new_run() uses this run seed instead of a random one (deterministic tests).
var fixed_seed := 0
## Current level (region) number, starts at 1.
var depth := 0
## Act 1..3 (3 levels each, last level of an act = boss), level inside the act (1..3), loop (0 = first playthrough).
var act := 1
var act_level := 0
var loop := 0
## B1 route: region of the current / next level, regions visited this act, hard region taken this act.
var region_id := ""
var next_region_id := ""
var visited_regions: Array[String] = []
var hard_taken := false
var region_hard := false
## U8: route of this run, one entry per level entered:
## {loop, act, level, region, hard, doors: Array[String] (exit doors offered there)}.
var route_log: Array[Dictionary] = []
## B8: force every room's elite roll to succeed (hard regions).
var force_elite := false
## R11: Cursed Cathedral twist; no enemy health orbs. Reset by enter_region()/start_new_run().
var no_health_orbs := false
var run_start_msec := 0
## B7: when the current loop started (fastest clear = time of one loop).
var loop_start_msec := 0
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
## C5 weapons: main hand (default Rusty Sword, kept on loop) and off hand (null = empty).
const DEFAULT_WEAPON_ID := "rusty_sword"
var main_hand: WeaponData = null
var off_hand: WeaponData = null
## S1: false = new runs keep the plain Rusty Sword start (the test runner turns kits off for older tests).
var start_kits_enabled := true
## S1: id of the StartKit rolled for this run ("" = none).
var start_kit_id := ""
## Permanent upgrades from scrolls this run: stat -> bonus.
var upgrades := {}
## Set at run start by perm upgrade shop_reroll (M4); the shop should consume it for one free reroll.
var shop_free_reroll := false
var upgrade_count := 0
## Lost when you die (permadeath).
var coins := 0
var keys := 0
var coins_collected := 0
## M1: shards found this run (kept partly on death, fully on loop). Hard regions pay more.
var run_shards := 0
## True while in a hard twist region (same as region_hard, kept for M1 code).
var in_hard_region: bool:
	get: return region_hard
var rng := RandomNumberGenerator.new()
var last_run := {}

var best_depth := 0
var runs_played := 0

## Node that floating effects (damage numbers, drops) get added to. Set by the Run to the current room.
var effects_root: Node = null

var _lifesteal_acc := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # so F11 also works in the pause menu
	item_picked_up.connect(CodexBook.mark_seen) # M6: codex "seen"
	_load_save()


## F11 switches between fullscreen and a big window.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen"):
		if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		MetaState.set_setting("fullscreen", DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN)


# ---------------------------------------------------------------- run lifecycle

## Current MP (see K6). Use set_mp()/spend_mp() so mp_changed fires.
var mp := 50.0


func get_max_mp() -> float:
	return Balance.get_default().max_mp + get_stat("max_mp") + 10.0 * MetaState.get_perm_level("max_mp")


func set_mp(value: float) -> void:
	mp = clampf(value, 0.0, get_max_mp())
	mp_changed.emit(mp, get_max_mp())


func spend_mp(amount: float) -> bool:
	if mp < amount:
		return false
	set_mp(mp - amount)
	return true


func start_new_run(hard := false) -> void:
	run_active = true
	region_id = ""
	visited_regions.clear()
	route_log.clear() # U8
	hard_taken = false
	region_hard = false
	force_elite = false
	no_health_orbs = false
	var route := RouteData.get_default()
	next_region_id = route.hard_region(1) if hard else route.first_region(1)
	depth = 0
	act = 1
	act_level = 0
	loop = 0
	run_start_msec = Time.get_ticks_msec()
	loop_start_msec = run_start_msec
	levels_since_defense = 0
	kills = 0
	defenses_won = 0
	defenses_lost = 0
	items.clear()
	backpack = null
	skills = [null, null]
	skill_cd = [0.0, 0.0]
	skills_changed.emit()
	main_hand = ItemDB.weapon_by_id(DEFAULT_WEAPON_ID)
	CodexBook.mark_seen(main_hand) # M6
	off_hand = null
	upgrades.clear()
	upgrade_count = 0
	set_mp(get_max_mp())
	coins = 0
	keys = 0
	coins_collected = 0
	run_shards = 0
	_lifesteal_acc = 0.0
	if fixed_seed != 0: # FIX3/Q0: tests pin the run seed (0 = random run)
		rng.seed = fixed_seed
	else:
		rng.randomize()
	PermEffects.apply_run_start() # M4 perm upgrades (max_hp, coins, relic)
	flask_disabled = false
	refill_flask()
	items_changed.emit()
	hp_changed.emit(hp, get_max_hp())
	coins_changed.emit(coins)
	keys_changed.emit(keys)
	shards_changed.emit(run_shards)


## Moves to the next level: depth counts endlessly, act/act_level derive from it.
func advance_level() -> void:
	if hard_taken and act_level == 1:
		depth += ACT_LENGTH - 2 # hard region is the act's only normal level: next is the boss
	depth += 1
	act = ((depth - 1) / ACT_LENGTH) % ACTS + 1
	act_level = (depth - 1) % ACT_LENGTH + 1
	refill_flask()
	set_mp(get_max_mp())


	if act_level == 1:
		visited_regions.clear()
		hard_taken = false
	if act_level == ACT_LENGTH and act == 1:
		MetaState.set_flag(&"hard_act1_unlocked", true)


## Marks `id` as the current region (visited this act; hard region skips to the boss).
func enter_region(id: String) -> void:
	force_elite = false # R11: twist flags last one level
	no_health_orbs = false
	flask_disabled = false
	region_id = id
	CodexBook.mark_region(id) # M6
	if not visited_regions.has(id):
		visited_regions.append(id)
	var rd := RegionData.by_id(id)
	region_hard = rd != null and rd.is_hard
	if region_hard:
		hard_taken = true
	route_log.append({"loop": loop, "act": act, "level": act_level, "region": id, "hard": region_hard,
			"doors": [] as Array[String]}) # U8


## U8: stores the exit doors offered in the current level (route map shows them).
func set_route_doors(ids: Array[String]) -> void:
	if not route_log.is_empty():
		var doors: Array[String] = []
		doors.assign(ids)
		route_log[-1]["doors"] = doors


func is_boss_level() -> bool:
	return act_level == ACT_LENGTH


## After the act-3 boss: Act 1 again, everything is kept, enemies get stronger.
func start_next_loop() -> void:
	loop += 1
	loop_start_msec = Time.get_ticks_msec()
	MetaState.record_loop(loop) # B7
	depth = ACTS * ACT_LENGTH * loop # next advance_level() gives act 1, level 1
	next_region_id = RouteData.get_default().first_region(1)


## B7: the act-3 boss of this loop is dead. Records the clear in MetaState, returns the clear time (s).
func clear_loop() -> float:
	var t := (Time.get_ticks_msec() - loop_start_msec) / 1000.0
	MetaState.record_clear(loop, t)
	return t


## Equips a weapon: OFF_HAND type goes to off_hand (refused while a 2H is held), others to main_hand
## (a two-handed weapon clears off_hand). Returns the replaced weapon.
func equip_weapon(w: WeaponData) -> WeaponData:
	CodexBook.mark_seen(w) # M6
	var old: WeaponData
	if w.type == WeaponData.Type.OFF_HAND:
		if main_hand != null and main_hand.is_two_handed():
			return w
		old = off_hand
		off_hand = w
	else:
		old = main_hand
		main_hand = w
		if w.is_two_handed():
			off_hand = null
	weapon_equipped.emit(w)
	return old


## S1: gives the random start kit (data/run/start_kits.tres). Called by Main after start_new_run(); the
## tutorial doesn't call it, so it keeps its fixed loadout.
func apply_start_kit() -> void:
	start_kit_id = ""
	if not start_kits_enabled:
		return
	var kits := StartKits.get_default()
	var r := kits.roll(rng) if kits else {}
	if r.is_empty():
		return
	start_kit_id = (r["kit"] as StartKit).id
	if r["main"] != null:
		main_hand = r["main"]
		CodexBook.mark_seen(main_hand)
	off_hand = r["off"]
	if off_hand != null:
		CodexBook.mark_seen(off_hand)
	items_changed.emit()


## M1: adds shards found this run (x hard region multiplier if `scaled`).
func add_shards(amount: int, scaled := true) -> void:
	if scaled and in_hard_region:
		var b := Balance.get_default()
		amount = roundi(amount * (b.curse_shard_mult if region_id == "cursed_cathedral" else b.hard_region_shard_mult))
	run_shards += amount
	shards_changed.emit(run_shards)


## M1: share of run_shards kept on death.
func shard_keep_pct() -> float:
	var b := Balance.get_default()
	return minf(b.shard_keep_base + b.shard_keep_per_level * MetaState.get_perm_level(&"shard_keep"), b.shard_keep_max)


## died = false (B7: returned to the hub after the ending): all run shards are kept.
func end_run(died := true) -> void:
	if not run_active:
		return
	run_active = false
	var kept := int(floor(run_shards * shard_keep_pct())) if died else run_shards
	MetaState.add_shards(kept)
	MetaState.record_run({"kills": kills, "coins": coins_collected, "level": depth, "loop": loop,
		"time": (Time.get_ticks_msec() - run_start_msec) / 1000.0, "died": died})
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
		"shards": run_shards,
		"shards_kept": kept,
	}
	_save()


# ---------------------------------------------------------------- healing flask (M7)

## Current flask charges; refilled on run start and every level advance, kept on loop.
var flask_charges := 0
## Set by e.g. the Cursed Cathedral: the flask can't be used.
var flask_disabled := false:
	set(v):
		flask_disabled = v
		flask_changed.emit(flask_charges, flask_charges_max())


func flask_charges_max() -> int:
	return Balance.get_default().flask_charges + MetaState.get_perm_level("flask_charges") + int(get_stat("flask_charges"))


## Fraction of max HP one flask heals.
func flask_heal_pct() -> float:
	return Balance.get_default().flask_heal + 0.1 * MetaState.get_perm_level("flask_heal") + get_stat("flask_heal")


func refill_flask() -> void:
	flask_charges = flask_charges_max()
	flask_changed.emit(flask_charges, flask_charges_max())


## Uses one charge; false if none left or disabled.
func use_flask_charge() -> bool:
	if flask_disabled or flask_charges <= 0:
		return false
	flask_charges -= 1
	flask_changed.emit(flask_charges, flask_charges_max())
	return true


# ---------------------------------------------------------------- skills (K1)

func _process(delta: float) -> void:
	if get_tree().paused:
		return
	for i in SKILL_SLOTS:
		if skill_cd[i] > 0.0:
			skill_cd[i] = maxf(skill_cd[i] - delta, 0.0)


## Puts a skill into slot 0/1 and returns the replaced one (null if empty). Resets that slot's cooldown.
func equip_skill(slot: int, data: SkillData) -> SkillData:
	var old := skills[slot] as SkillData
	CodexBook.mark_seen(data) # M6
	skills[slot] = data
	skill_cd[slot] = 0.0
	_skill_cd_total[slot] = 0.0
	skills_changed.emit()
	return old


func skill_ready(slot: int) -> bool:
	return skills[slot] != null and skill_cd[slot] <= 0.0


func start_skill_cooldown(slot: int) -> void:
	var d := skills[slot] as SkillData
	if d == null:
		return
	_skill_cd_total[slot] = d.cooldown * get_stat("skill_cooldown")
	skill_cd[slot] = _skill_cd_total[slot]


func skill_cooldown_total(slot: int) -> float:
	return _skill_cd_total[slot]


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
		"skill_cooldown":
			value = maxf(value, 0.2)
		"mp_regen":
			value = maxf(value, 0.0)
		"armor":
			value = clampf(value, 0.0, 0.6)
		"block_power":
			value = clampf(value, 0.0, 0.9)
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


## Selling a relic gives this share of its shop price.
static var SELL_SHARE: float = Balance.get_default().sell_share


## `count` DIFFERENT random upgrades, weighted by rarity (for the scroll choice menu).
func roll_upgrade_options(count: int) -> Array[UpgradeData]:
	return ItemDB.roll_upgrades(count, maxi(depth - 1, 0), rng)


## Readable text for an upgrade total, e.g. "Crit Chance +11%" or "Damage +7".
static func format_stat(stat: String, value: float) -> String:
	var percent := stat in ["attack_speed", "move_speed", "dash_cooldown", "skill_cooldown", "lifesteal", "crit_chance", "armor", "heavy_damage", "status_damage", "block_power", "dmg_vs_burning", "flask_heal"]
	var num := "%d%%" % roundi(value * 100.0) if percent else str(snappedf(value, 0.01))
	return "%s %s%s" % [stat.capitalize(), "+" if value >= 0.0 else "", num]


## Scroll of power: permanent for this run.
func add_upgrade(upgrade: UpgradeData) -> void:
	upgrades[upgrade.stat] = float(upgrades.get(upgrade.stat, 0.0)) + upgrade.amount
	upgrade_count += 1
	if upgrade.stat == "max_hp":
		hp += int(upgrade.amount)
	hp = clampi(hp, 1, get_max_hp())
	upgrades_changed.emit()
	hp_changed.emit(hp, get_max_hp())


## Max HP a Scroll of Power adds on top of its effect (Balance "Scrolls").
func scroll_hp_bonus() -> int:
	var b := Balance.get_default()
	return maxi(0, roundi(get_max_hp() * b.scroll_hp_percent) + b.scroll_hp_flat)


## Playtest 4: a scroll = its chosen upgrade + extra max HP (healed by the same amount).
func apply_scroll(upgrade: UpgradeData) -> void:
	var bonus := scroll_hp_bonus()
	if bonus > 0:
		upgrades["max_hp"] = float(upgrades.get("max_hp", 0.0)) + bonus
		hp += bonus
	add_upgrade(upgrade)


func roll_item(rarity: ItemData.Rarity) -> ItemData:
	return ItemDB.random_relic(rarity, rng)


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
	var base: int = Balance.get_default().price_base[rarity]
	return roundi(base * (1.0 + Balance.get_default().price_per_level * maxi(depth - 1, 0)) / 5.0) * 5


## W11: shop price of a weapon = base * power score * rarity multiplier * depth scaling (all in balance.tres).
func weapon_price(w: WeaponData) -> int:
	var bal := Balance.get_default()
	var rarity_mult: float = bal.weapon_price_rarity_mult[clampi(w.rarity, 0, bal.weapon_price_rarity_mult.size() - 1)]
	var depth_mult := 1.0 + bal.price_per_level * maxi(depth - 1, 0)
	return maxi(5, roundi(bal.weapon_price_base * w.power_score(bal) * rarity_mult * depth_mult / 5.0) * 5)


func vault_coin_cost() -> int:
	return Balance.get_default().vault_cost_base + Balance.get_default().vault_cost_per_level * maxi(depth - 1, 0)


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

const ACTS := 3
const ACT_LENGTH := 3 # levels per act, the last one is a boss stage
static var LOOP_HP_MULT: float = Balance.get_default().loop_hp_mult
static var LOOP_DMG_MULT: float = Balance.get_default().loop_dmg_mult


## Hard regions scale as if deeper.
func _scale_depth() -> int:
	return depth + (Balance.get_default().hard_region_scaling_levels if region_hard else 0)


func enemy_hp_mult() -> float:
	return (1.0 + maxi(_scale_depth() - 1, 0) * Balance.get_default().enemy_hp_per_depth) * pow(Balance.get_default().loop_hp_mult, loop)


func enemy_damage_mult() -> float:
	return (1.0 + maxi(_scale_depth() - 1, 0) * Balance.get_default().enemy_dmg_per_depth) * pow(Balance.get_default().loop_dmg_mult, loop)


# ---------------------------------------------------------------- effects

func spawn_damage_number(pos: Vector2, amount: int, color := Color.WHITE) -> void:
	if not is_instance_valid(effects_root) or not SettingsMenu.damage_numbers_enabled():
		return
	var dn := DAMAGE_NUMBER.instantiate()
	effects_root.add_child(dn)
	dn.setup(pos, str(amount), color)


## Tiny freeze-frame that makes hits feel heavy.
## G4: scaled/capped/disabled via Balance (hitstop_*) and the "hitstop" setting.
func hitstop(duration := 0.04) -> void:
	var b := Balance.get_default()
	if not b.hitstop_enabled or not bool(MetaState.settings.get("hitstop", true)):
		return
	duration = minf(duration * b.hitstop_scale, b.hitstop_max)
	if duration <= 0.0:
		return
	Engine.time_scale = 0.05
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = _slowmo_scale if _slowmo_until > Time.get_ticks_msec() else 1.0


var _slowmo_scale := 1.0
var _slowmo_until := 0
var _slowmo_id := 0


## Juice: short slow motion (parry). Same on/off rules as hitstop; real-time duration.
func slowmo(scale: float, duration: float) -> void:
	var b := Balance.get_default()
	if duration <= 0.0 or not b.hitstop_enabled or not bool(MetaState.settings.get("hitstop", true)):
		return
	_slowmo_id += 1
	var my_id := _slowmo_id
	_slowmo_scale = scale
	_slowmo_until = Time.get_ticks_msec() + int(duration * 1000.0)
	if Engine.time_scale > 0.06: # not inside a hit-stop freeze (that one restores to the slow-mo)
		Engine.time_scale = scale
	await get_tree().create_timer(duration, true, false, true).timeout
	if my_id != _slowmo_id:
		return # a newer slow-mo took over
	_slowmo_until = 0
	if is_equal_approx(Engine.time_scale, _slowmo_scale):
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
