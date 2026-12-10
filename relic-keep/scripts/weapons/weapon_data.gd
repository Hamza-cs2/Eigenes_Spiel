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
