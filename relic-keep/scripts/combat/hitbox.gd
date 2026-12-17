class_name Hitbox
extends Area2D
## Deals damage to any Hurtbox that overlaps it while active.
## Put it on layer 4 (PlayerAttack) for the player, layer 5 (EnemyAttack) for enemies. Mask stays empty.

signal hit_landed(hurtbox: Hurtbox)

@export var damage := 10
@export var knockback := 100.0
@export var start_active := false
## true = each Hurtbox is hit only once per set_active(true) (melee swings).
## false = can hit again after the Hurtbox's rehit_delay (contact damage).
@export var once_per_activation := true

## Playtest 3: only hit hurtboxes the source can see (no hits through thin walls, floors, platforms
## or ledges). Ray from the source's chest to the hurtbox's shape. Set on the player's melee swings.
@export var needs_line_of_sight := false
@export_flags_2d_physics var sight_mask := 1 | 64 | 128
@export var sight_from_offset := Vector2(0, -10)

var active := false
var is_crit := false
## Heavy attack: bigger hit effect, and staggers enemies that normally can't be interrupted.
var heavy := false
## Who owns this hitbox. Used for knockback direction and so you can't hit yourself.
var source: Node2D = null

## Status ids applied on hit (see DamageInfo.statuses) and damage element.
var statuses: Array = []
var element: StringName = &""

var _already_hit := {}


func _ready() -> void:
	monitorable = true
	set_active(start_active)


func set_active(value: bool) -> void:
	if value and not active and once_per_activation and is_instance_valid(source) and source.is_in_group("enemies"):
		Audio.sfx("enemy_attack", global_position) # A1: enemy melee swing
	active = value
	_already_hit.clear()
	for child in get_children():
		if child is CollisionShape2D:
			child.set_deferred("disabled", not value)


func try_hit(hurtbox: Hurtbox) -> bool:
	if not active:
		return false
	var id := hurtbox.get_instance_id()
	if once_per_activation and _already_hit.has(id):
		return false
	if needs_line_of_sight and not can_see(hurtbox):
		return false # not marked: it can still be hit this swing if it comes into view
	_already_hit[id] = true
	return true


## True if nothing on sight_mask lies between the source's chest and the hurtbox.
func can_see(hurtbox: Hurtbox) -> bool:
	if not is_instance_valid(source) or not is_inside_tree():
		return true
	var target := hurtbox.global_position
	for c in hurtbox.get_children():
		if c is CollisionShape2D:
			target = (c as CollisionShape2D).global_position
			break
	var q := PhysicsRayQueryParameters2D.create(source.global_position + sight_from_offset, target, sight_mask)
	return get_world_2d().direct_space_state.intersect_ray(q).is_empty()


## Where the hit "comes from" (for knockback direction).
func origin() -> Vector2:
	return source.global_position if is_instance_valid(source) else global_position


## Snapshot of this hit for the receiving hurtbox's owner.
func make_info() -> DamageInfo:
	var info := DamageInfo.new()
	info.amount = damage
	info.is_crit = is_crit
	info.is_heavy = heavy
	info.knockback = knockback
	info.source = source if is_instance_valid(source) else null
	info.origin = origin()
	info.statuses = statuses.duplicate()
	info.element = element
	return info


func notify_hit(hurtbox: Hurtbox) -> void:
	hit_landed.emit(hurtbox)
