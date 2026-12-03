class_name DamageInfo
extends RefCounted
## One hit's worth of damage data. Built by Hitbox.make_info(), consumed by `_on_hurt(info)` handlers.

var amount := 0
var is_crit := false
var is_heavy := false
var knockback := 0.0
var source: Node2D = null
## World position the hit comes from (knockback direction, hit effects).
var origin := Vector2.ZERO
## Status ids to apply (used by the status system later).
var statuses: Array = []
var element: StringName = &""
