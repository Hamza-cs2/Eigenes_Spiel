class_name EquipmentPickup
extends Area2D
## A weapon (WeaponData) or skill (SkillData) lying in the world. Same controls as ItemPickup:
##  - TAP "interact" (E): take it. It swaps with what you hold; the old one stays here as a new pickup.
##    Weapons: main hand vs off-hand by type (a 2H weapon also drops the off-hand).
##    Skills: first empty slot, else slot 1 (Q) is replaced.
##  - HOLD "interact": sell for coins.
## Area2D: layer 6 (Pickups), mask 2 (Player).

const SCENE := preload("res://scenes/items/equipment_pickup.tscn")
const SELL_HOLD_TIME := 0.7
const TAP_TIME := 0.25
const RING_RADIUS := 13.0
const DROP_OFFSET := 16.0

@export var equipment: Resource

var _player_inside := false
var _time := 0.0
var _hold := -1.0
var _taken := false
var _was_pressed := false

@onready var icon: Sprite2D = $Icon
@onready var glow: Sprite2D = $Glow
@onready var prompt: Label = $Prompt
@onready var sell_ring: Node2D = $SellRing


# ---------------------------------------------------------------- static helpers (also used by shop + inventory)

static func is_equipment(res: Resource) -> bool:
	return res is WeaponData or res is SkillData


static func equip_name(res: Resource) -> String:
	if res is WeaponData:
		return res.weapon_name
	if res is SkillData:
		return res.skill_name
	return "???"


static func equip_rarity(res: Resource) -> ItemData.Rarity:
	return res.rarity if (res is WeaponData or res is SkillData) else ItemData.Rarity.COMMON


static func rarity_color(res: Resource) -> Color:
	match equip_rarity(res):
		ItemData.Rarity.RARE:
			return Color(0.4, 0.65, 1.0)
		ItemData.Rarity.LEGENDARY:
			return Color(1.0, 0.65, 0.2)
	return Color(0.85, 0.85, 0.85)


static func rarity_label(res: Resource) -> String:
	return ["Common", "Rare", "Legendary"][equip_rarity(res)]


## Short stat line, e.g. "Main hand | dmg x1.0 | speed x1.0" or "Skill | cooldown 8s".
static func stats_text(res: Resource) -> String:
	if res is WeaponData:
		var w: WeaponData = res
		var slot := "Off-hand"
		match w.type:
			WeaponData.Type.ONE_HANDED:
				slot = "1H"
			WeaponData.Type.TWO_HANDED:
				slot = "2H"
			WeaponData.Type.RANGED:
				slot = "2H ranged"
		var dmg := 1.0
		if not w.light_combo.is_empty():
			dmg = w.light_combo[0].damage_mult
		elif w.heavy != null:
			dmg = w.heavy.damage_mult
		return "%s | dmg x%.1f | speed x%.1f" % [slot, dmg, w.attack_speed_mult]
	if res is SkillData:
		return "Skill | cooldown %ds" % roundi(res.cooldown)
	return ""


static func icon_of(res: Resource) -> Texture2D:
	if res is WeaponData or res is SkillData:
		return res.icon
	return null


static func shop_price(res: Resource) -> int:
	if res is WeaponData:
		return GameState.weapon_price(res)
	return GameState.price_for(equip_rarity(res))


static func sell_price(res: Resource) -> int:
	return maxi(5, roundi(shop_price(res) * GameState.SELL_SHARE / 5.0) * 5)


## W11: random lootable+unlocked weapon, preferring `rarity`, else the nearest other rarity. null if none.
static func roll_weapon(rarity: ItemData.Rarity, rng: RandomNumberGenerator = null) -> WeaponData:
	for r in [rarity, rarity - 1, rarity + 1, rarity - 2, rarity + 2]:
		if r < ItemData.Rarity.COMMON or r > ItemData.Rarity.LEGENDARY:
			continue
		var w := ItemDB.random_weapon(r, rng)
		if w != null:
			return w
	return null


## W11: rare weapon drop from a dying (non-boss) enemy. Returns the pickup or null.
static func maybe_drop_weapon(parent: Node, local_pos: Vector2, elite: bool) -> EquipmentPickup:
	var bal := Balance.get_default()
	if parent == null or randf() >= (bal.elite_weapon_drop_chance if elite else bal.enemy_weapon_drop_chance):
		return null
	var roll := randf()
	var rarity := ItemData.Rarity.COMMON
	if roll < (bal.elite_weapon_drop_legendary_chance if elite else bal.weapon_drop_legendary_chance):
		rarity = ItemData.Rarity.LEGENDARY
	elif roll < (bal.elite_weapon_drop_rare_chance if elite else bal.weapon_drop_rare_chance):
		rarity = ItemData.Rarity.RARE
	var w := roll_weapon(rarity)
	return spawn(parent, w, local_pos) if w != null else null


## Random weapon or skill of that rarity, null if neither exists. kind: "weapon", "skill" or "" (random).
static func roll(rarity: ItemData.Rarity, rng: RandomNumberGenerator, kind := "") -> Resource:
	if kind == "":
		kind = "weapon" if rng.randf() < 0.5 else "skill"
	var res: Resource = ItemDB.random_weapon(rarity, rng) if kind == "weapon" else ItemDB.random_skill(rarity, rng)
	if res == null:
		res = ItemDB.random_skill(rarity, rng) if kind == "weapon" else ItemDB.random_weapon(rarity, rng)
	return res


## Creates a pickup under `parent` at local position `local_pos`.
static func spawn(parent: Node, res: Resource, local_pos: Vector2) -> EquipmentPickup:
	var p: EquipmentPickup = SCENE.instantiate()
	p.equipment = res
	p.position = local_pos
	parent.add_child.call_deferred(p)
	return p


# ---------------------------------------------------------------- node

func _ready() -> void:
	body_entered.connect(func(b: Node2D) -> void: if b is Player: _set_inside(true))
	body_exited.connect(func(b: Node2D) -> void: if b is Player: _set_inside(false))
	set_equipment(equipment)
	sell_ring.draw.connect(_draw_ring)
	prompt.visible = false
	scale = Vector2.ZERO
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func set_equipment(res: Resource) -> void:
	equipment = res
	if equipment == null or not is_node_ready():
		return
	var tex := icon_of(equipment)
	if tex:
		icon.texture = tex
	icon.modulate = rarity_color(equipment)
	glow.modulate = Color(rarity_color(equipment), 0.35)
	_update_prompt()


func _update_prompt() -> void:
	if equipment == null:
		return
	prompt.text = "%s (%s)\n%s\n[E] Take   [Hold E] Sell +%d" % [
			equip_name(equipment), rarity_label(equipment), stats_text(equipment), sell_price(equipment)]


func _set_inside(value: bool) -> void:
	_player_inside = value
	prompt.visible = value
	if not value:
		_hold = -1.0
		sell_ring.queue_redraw()
	else:
		_update_prompt()


func _process(delta: float) -> void:
	_time += delta
	icon.position.y = -12.0 + sin(_time * 3.0) * 2.0
	glow.rotation += delta
	var pressed := Input.is_action_pressed("interact")
	var just_pressed := pressed and not _was_pressed
	_was_pressed = pressed
	if not _player_inside or _taken or equipment == null:
		return
	if just_pressed:
		_hold = 0.0
	elif _hold >= 0.0 and pressed:
		_hold += delta
		if _hold >= SELL_HOLD_TIME:
			_hold = -1.0
			sell()
		sell_ring.queue_redraw()
	elif _hold >= 0.0:
		var tapped := _hold < TAP_TIME
		_hold = -1.0
		sell_ring.queue_redraw()
		if tapped:
			take()


## Equips it; whatever it replaces is dropped here as new pickups. Returns true if taken.
func take() -> bool:
	if _taken or equipment == null:
		return false
	if not equip(equipment, get_parent(), position):
		prompt.text = "Can't equip an off-hand with a two-handed weapon!"
		return false
	_taken = true
	Effects.spawn(Effects.PICKUP_SPARKLE, global_position + Vector2(0, -12), false, rarity_color(equipment))
	Audio.sfx("pickup", global_position)
	queue_free()
	return true


## Equips `res` (weapon: by type; skill: first empty slot else slot 1) and drops replaced gear as pickups
## under `parent` around `local_pos`. Returns false if refused.
static func equip(res: Resource, parent: Node, local_pos: Vector2) -> bool:
	var dropped: Array[Resource] = []
	if res is WeaponData:
		var old_off := GameState.off_hand
		var old := GameState.equip_weapon(res)
		if old == res:
			return false
		if old != null:
			dropped.append(old)
		if res.is_two_handed() and old_off != null and old_off != old:
			dropped.append(old_off)
	elif res is SkillData:
		var slot := 0
		if GameState.skills[0] != null and GameState.skills[1] == null:
			slot = 1
		var old_skill := GameState.equip_skill(slot, res)
		if old_skill != null:
			dropped.append(old_skill)
	else:
		return false
	for i in dropped.size():
		spawn(parent, dropped[i], local_pos + Vector2(-DROP_OFFSET + DROP_OFFSET * 2.0 * i, 0))
	return true


func sell() -> int:
	if _taken:
		return 0
	_taken = true
	var value := sell_price(equipment)
	Audio.sfx("sell", global_position)
	Effects.spawn(Effects.GOLD_BURST, global_position + Vector2(0, -12))
	LootPickup.spawn_coins(get_parent(), position + Vector2(0, -14), value)
	GameState.spawn_damage_number(global_position + Vector2(0, -30), value, Color(1, 0.85, 0.3))
	queue_free()
	return value


func _draw_ring() -> void:
	if _hold < TAP_TIME:
		return
	var t := clampf((_hold - TAP_TIME) / (SELL_HOLD_TIME - TAP_TIME), 0.0, 1.0)
	sell_ring.draw_arc(Vector2.ZERO, RING_RADIUS, 0.0, TAU, 24, Color(0, 0, 0, 0.6), 3.0)
	sell_ring.draw_arc(Vector2.ZERO, RING_RADIUS, -PI / 2.0, -PI / 2.0 + TAU * t, 24, Color(1, 0.85, 0.3), 2.0)
