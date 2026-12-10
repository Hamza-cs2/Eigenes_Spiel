class_name WeaponData
extends Resource
## A weapon = a .tres in data/weapons/ (auto-loaded by ItemDB).

enum Type { ONE_HANDED, TWO_HANDED, OFF_HAND, RANGED }

@export var id := ""
@export var weapon_name := ""
@export var type: Type = Type.ONE_HANDED
@export var rarity: ItemData.Rarity = ItemData.Rarity.COMMON
@export var icon: Texture2D
@export var sprite: Texture2D
@export var light_combo: Array[AttackData] = []
@export var heavy: AttackData
## Status effect ids applied by all attacks.
@export var statuses: Array[String] = []
@export var price := 60
@export var attack_speed_mult := 1.0
@export_multiline var description := ""


func is_two_handed() -> bool:
	return type == Type.TWO_HANDED or type == Type.RANGED


## Off-hand behaviour scene (root script extends OffHand); only used by OFF_HAND weapons.
@export var offhand_scene: PackedScene

## false = never rolled as loot/shop item (test or quest weapons).
@export var lootable := true

## Blueprint/unlock system (M5): false = only rolls once MetaState.is_unlocked(id).
@export var unlocked_by_default := true
@export var unlock_cost := 0


## W11: how good this weapon is (Rusty Sword ≈ 1.0). Uses DPS, attack speed, reach, hitbox height,
## status effects and 1H/2H; weapons without melee attacks use their `price` as designer value.
## (`price` is per rarity: divided by the rarity multiplier.) All factors come from balance.tres. Shop price: GameState.weapon_price().
func power_score(bal: Balance = null) -> float:
	if bal == null:
		bal = Balance.get_default()
	var power := 1.0
	var attacks: Array[AttackData] = light_combo.filter(func(a: AttackData) -> bool: return a != null)
	if attacks.is_empty() and heavy == null:
		var r_mult: float = bal.weapon_price_rarity_mult[clampi(rarity, 0, bal.weapon_price_rarity_mult.size() - 1)]
		power = price / maxf(bal.weapon_fallback_ref_price * r_mult, 1.0) if price > 0 else 1.0
	else:
		var light_dps := _dps(attacks)
		var heavy_dps := _dps([heavy] as Array[AttackData]) if heavy != null else light_dps
		if attacks.is_empty():
			light_dps = heavy_dps
		var dps := lerpf(heavy_dps, light_dps, bal.weapon_light_share) * attack_speed_mult
		var all: Array[AttackData] = attacks.duplicate()
		if heavy != null:
			all.append(heavy)
		var reach := 0.0
		var height := 0.0
		var status_sum := 0.0
		for a in all:
			reach += a.hitbox_offset.x + a.hitbox_size.x * 0.5
			height += a.hitbox_size.y
			status_sum += a.statuses.size() * a.status_chance
		reach /= all.size()
		height /= all.size()
		power = dps / maxf(bal.weapon_ref_dps, 0.01)
		power *= 1.0 + bal.weapon_reach_weight * (reach / maxf(bal.weapon_ref_reach, 1.0) - 1.0)
		power *= 1.0 + bal.weapon_height_weight * (height / maxf(bal.weapon_ref_height, 1.0) - 1.0)
		power *= 1.0 + bal.weapon_speed_weight * (attack_speed_mult - 1.0)
		power += bal.weapon_status_value * status_sum / all.size()
	power += bal.weapon_status_value * statuses.size()
	if type == Type.TWO_HANDED or (type == Type.RANGED and not light_combo.is_empty()):
		power *= bal.weapon_two_handed_mult
	return clampf(power, bal.weapon_power_min, bal.weapon_power_max)


static func _dps(attacks: Array[AttackData]) -> float:
	var dmg := 0.0
	var time := 0.0
	for a in attacks:
		dmg += a.damage_mult
		time += a.windup + a.active + a.recovery
	return dmg / time if time > 0.0 else 0.0
