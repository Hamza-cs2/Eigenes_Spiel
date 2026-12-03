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
