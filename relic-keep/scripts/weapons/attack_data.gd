class_name AttackData
extends Resource
## One attack of a weapon (a light combo hit or the heavy). Times are seconds at attack speed 1.

@export var windup := 0.05
@export var active := 0.1
@export var recovery := 0.14
## Multiplier on the damage stat.
@export var damage_mult := 1.0
## Hitbox rectangle size and its center offset from the attack pivot (facing right).
@export var hitbox_size := Vector2(26, 20)
@export var hitbox_offset := Vector2(14, -10)
## Forward push (px/s) when the hit comes out.
@export var lunge := 0.0
@export var knockback := 70.0
## Animation / slash effect id (looked up by the player later).
@export var anim := "slash"
## Status effect ids applied on hit (data/statuses once they exist).
@export var statuses: Array[String] = []
## W8: chance (0..1) that this attack's own `statuses` apply on a hit (weapon statuses always apply).
@export_range(0.0, 1.0) var status_chance := 1.0
## W8: added to the crit_chance stat for this attack.
@export var crit_bonus := 0.0
## W8: optional scene spawned at the hitbox when the hit comes out (e.g. hammer shockwave).
## Its root gets `setup(source, damage, statuses)` if it has that method.
@export var spawn_scene: PackedScene
