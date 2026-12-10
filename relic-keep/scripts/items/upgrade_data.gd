class_name UpgradeData
extends Resource
## One scroll upgrade. Add a .tres in res://data/upgrades/ and ItemDB picks it up (no code change).

@export var id := ""
@export var upgrade_name := ""
## G3: icon (16x16). Lookup with fallback: Icons.of(upgrade).
@export var icon: Texture2D
## Shown on the choice button, e.g. "+15 max HP".
@export var description := ""
@export var rarity: ItemData.Rarity = ItemData.Rarity.COMMON
## Must be a key of GameState.BASE_STATS.
@export var stat := "damage"
@export var amount := 0.0
## Base chance weight (common 10, rare 3, legendary 0.8). Rarer ones get likelier on later levels.
@export var weight := 10.0
