class_name DropFall
extends Node
## W11: makes its parent Node2D (a dropped pickup) fall onto the floor with a small bounce.
## Add as child "DropFall" of a pickup scene. Uses ray casts (no physics body), so the pickup's own
## Area2D logic stays untouched. Lands on World (1), one-way Platforms (7) only from above, Ledges (8).
## Spawned inside a wall -> pushed up out of it first. No floor below -> stays where it spawned.

signal landed

## Distance from the parent's origin down to its "feet" (0 = origin is at the bottom).
@export var foot_offset := 0.0
@export_flags_2d_physics var collision_mask := 1 | 64 | 128

const PLATFORM_MASK := 64 | 128
const LIFT := 4.0
const UNSTUCK_STEP := 4.0
const UNSTUCK_MAX := 64.0

var velocity := Vector2.ZERO
var on_ground := false
var _active := false
var _checked := false

@onready var target := get_parent() as Node2D


func _ready() -> void:
	set_physics_process(target != null)


func _physics_process(delta: float) -> void:
	if not target.is_inside_tree():
		return
	var space := target.get_world_2d().direct_space_state
	var bal := Balance.get_default()
	if not _checked:
		_checked = true
		_unstuck(space)
		_active = _cast(space, _feet(), _feet() + Vector2(0, bal.drop_max_fall_distance)).size() > 0
		if not _active:
			set_physics_process(false)
			return
	velocity.y = minf(velocity.y + bal.drop_gravity * delta, bal.drop_max_fall_speed)
	var dy := velocity.y * delta
	if dy <= 0.0:
		target.global_position.y += dy
		return
	var from := _feet() - Vector2(0, LIFT)
	var hit := _cast(space, from, _feet() + Vector2(0, dy))
	if hit.is_empty():
		target.global_position.y += dy
		return
	target.global_position.y = hit.position.y - foot_offset
	if velocity.y > bal.drop_min_bounce_speed:
		velocity.y = -velocity.y * bal.drop_bounce
		return
	velocity = Vector2.ZERO
	on_ground = true
	set_physics_process(false)
	landed.emit()


func _feet() -> Vector2:
	return target.global_position + Vector2(0, foot_offset)


## Ray down. Solid world (layer 1) always counts; platforms/ledges only when their surface faces up
## (one-way, landing from above). Two casts because one TileMapLayer holds all physics layers.
func _cast(space: PhysicsDirectSpaceState2D, from: Vector2, to: Vector2) -> Dictionary:
	var best := {}
	for mask in [collision_mask & ~PLATFORM_MASK, collision_mask & PLATFORM_MASK]:
		if mask == 0:
			continue
		var q := PhysicsRayQueryParameters2D.create(from, to, mask)
		var hit := space.intersect_ray(q)
		if hit.is_empty() or (mask & PLATFORM_MASK and hit.normal.y > -0.5):
			continue
		if best.is_empty() or hit.position.y < best.position.y:
			best = hit
	return best


## If spawned inside solid world tiles, move up until free (max UNSTUCK_MAX px).
func _unstuck(space: PhysicsDirectSpaceState2D) -> void:
	var q := PhysicsPointQueryParameters2D.new()
	q.collision_mask = 1
	var off := 0.0
	while off <= UNSTUCK_MAX:
		q.position = _feet() - Vector2(0, LIFT + off)
		if space.intersect_point(q, 1).is_empty():
			target.global_position.y -= off
			return
		off += UNSTUCK_STEP
