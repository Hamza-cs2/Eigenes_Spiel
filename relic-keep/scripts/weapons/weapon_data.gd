class_name WeaponData
extends Resource
## A weapon = a .tres in data/weapons/ (auto-loaded by ItemDB).

enum Type { ONE_HANDED, TWO_HANDED, OFF_HAND, RANGED }
## Playtest 2: how the weapon moves when attacking. AUTO = picked from the id (see motion_of()).
## SWING = side arc (swords), THRUST = straight stab forward (spears, rapiers, daggers),
## SMASH = big overhead chop (axes, maces, hammers).
enum Motion { AUTO, SWING, THRUST, SMASH }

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
@export var motion: Motion = Motion.AUTO
## Optional own dash strike (attack during a dash). Empty = the default for its motion (data/attacks/dash_*.tres).
@export var dash_attack: AttackData
## Pause (s, at attack speed 1) after the last hit of the light combo before you can swing again.
## Half of it applies when the combo ends early. Stops mashing from chaining swings forever.
@export var combo_cooldown := 0.35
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
## status effects and 1H/2H. FIX4: + knockback, control statuses (stun/freeze/root) and AoE
## (attacks with a spawn_scene, e.g. the hammer shockwave), weighted by how often each attack is used.
## Bows: weapon_bow_power; off-hands: their scene root's `power_score(bal, weapon)` (OffHand);
## only if that returns < 0 the hand-set `price` is used (divided by the rarity multiplier).
## All factors come from balance.tres. Shop price: GameState.weapon_price().
func power_score(bal: Balance = null) -> float:
	if bal == null:
		bal = Balance.get_default()
	var power := 1.0
	var attacks: Array[AttackData] = light_combo.filter(func(a: AttackData) -> bool: return a != null)
	if attacks.is_empty() and heavy == null:
		power = _non_melee_power(bal)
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
		power += _impact_bonus(attacks, bal)
	power += bal.weapon_status_value * statuses.size()
	for st in statuses:
		if st in bal.weapon_control_statuses:
			power += bal.weapon_control_value
	if type == Type.TWO_HANDED or type == Type.RANGED:
		power *= bal.weapon_two_handed_mult
	return clampf(power, bal.weapon_power_min, bal.weapon_power_max)


## FIX4: knockback, control statuses and AoE of the melee attacks, each attack weighted by its share
## (light combo shares weapon_light_share evenly, the heavy gets the rest).
func _impact_bonus(attacks: Array[AttackData], bal: Balance) -> float:
	var weighted: Array = [] # [AttackData, weight]
	var light_w := bal.weapon_light_share if heavy != null else 1.0
	for a in attacks:
		weighted.append([a, light_w / attacks.size()])
	if heavy != null:
		weighted.append([heavy, 1.0 - light_w if not attacks.is_empty() else 1.0])
	var kb := 0.0
	var control := 0.0
	var aoe := 0.0
	for pair: Array in weighted:
		var a: AttackData = pair[0]
		var w: float = pair[1]
		kb += a.knockback * w
		for st in a.statuses:
			if st in bal.weapon_control_statuses:
				control += a.status_chance * w
		if a.spawn_scene != null:
			aoe += w
	var kb_ratio := clampf(kb / maxf(bal.weapon_ref_knockback, 1.0) - 1.0, -bal.weapon_knockback_cap, bal.weapon_knockback_cap)
	return bal.weapon_knockback_weight * kb_ratio + bal.weapon_control_value * control + bal.weapon_aoe_value * aoe


## FIX4: bows and off-hands (no melee attack data).
func _non_melee_power(bal: Balance) -> float:
	if type == Type.RANGED and offhand_scene == null:
		return bal.weapon_bow_power * (1.0 + bal.weapon_speed_weight * (attack_speed_mult - 1.0)) * attack_speed_mult
	var score := -1.0
	if offhand_scene != null:
		var node := offhand_scene.instantiate()
		if node.has_method("power_score"):
			score = float(node.call("power_score", bal, self))
		node.free()
	if score >= 0.0:
		return score
	var r_mult: float = bal.weapon_price_rarity_mult[clampi(rarity, 0, bal.weapon_price_rarity_mult.size() - 1)]
	return price / maxf(bal.weapon_fallback_ref_price * r_mult, 1.0) if price > 0 else 1.0


static func _dps(attacks: Array[AttackData]) -> float:
	var dmg := 0.0
	var time := 0.0
	for a in attacks:
		dmg += a.damage_mult
		time += a.windup + a.active + a.recovery
	return dmg / time if time > 0.0 else 0.0


## Attack motion of this weapon (resolves AUTO by id keywords; swords and unknown ids swing).
func get_motion() -> Motion:
	if motion != Motion.AUTO:
		return motion
	for k in ["spear", "rapier", "dagger", "pike", "lance"]:
		if k in id:
			return Motion.THRUST
	for k in ["axe", "mace", "hammer", "club", "maul"]:
		if k in id:
			return Motion.SMASH
	return Motion.SWING
