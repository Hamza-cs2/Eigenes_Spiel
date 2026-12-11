class_name SkillData
extends Resource
## One active skill (K1). Content = data/skills/<id>.tres, auto-loaded by ItemDB.

@export var id := ""
## Display name or a tr() text key (FIX3: K3 skills use keys from data/text/skills_k3.csv).
@export var skill_name := ""
@export_multiline var description := ""
@export var icon: Texture2D
@export var rarity: ItemData.Rarity = ItemData.Rarity.COMMON
## Base cooldown in seconds (multiplied by the stat "skill_cooldown").
@export var cooldown := 8.0
## Scene with a Skill script on the root; instanced on activation.
@export var scene: PackedScene
@export var price := 40
## false = never rolled by ItemDB.random_skill (debug/test skills).
@export var lootable := true
## MP spent on cast (K6).
@export var mp_cost := 10.0


## Blueprint/unlock system (M5): false = only rolls once MetaState.is_unlocked(id).
@export var unlocked_by_default := true
@export var unlock_cost := 0
