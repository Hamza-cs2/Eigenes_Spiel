class_name ItemData
extends Resource
## One item. Create new items as .tres files in res://data/relics/
## (right-click folder > New Resource > ItemData) and ItemDB loads them automatically.

enum Rarity { COMMON, RARE, LEGENDARY }

@export var item_name := "Item"
## G3: icon (16x16). Lookup with fallback: Icons.of(item).
@export var icon: Texture2D
@export_multiline var description := ""
@export var rarity: Rarity = Rarity.COMMON
## Stat bonuses added to GameState.BASE_STATS. Valid keys:
## max_hp, damage, attack_speed, move_speed, dash_cooldown, extra_jumps, lifesteal, crit_chance, armor,
## heavy_damage, skill_cooldown, max_mp, mp_regen,
## status_damage, block_power, dmg_vs_burning, parry_heal, flask_heal (K5)
@export var stats: Dictionary = {}
## Instant heal when picked up.
@export var heal := 0


func rarity_color() -> Color:
	match rarity:
		Rarity.RARE:
			return Color(0.4, 0.65, 1.0)
		Rarity.LEGENDARY:
			return Color(1.0, 0.65, 0.2)
	return Color(0.85, 0.85, 0.85)


func rarity_name() -> String:
	return ["Common", "Rare", "Legendary"][rarity]

## Blueprint/unlock system (M5): false = only rolls once MetaState.is_unlocked(id).
@export var unlocked_by_default := true
@export var unlock_cost := 0
