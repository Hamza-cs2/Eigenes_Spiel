class_name FallingRock
extends Node2D
## Rock that falls straight down and hurts the player on contact; disappears on the floor.

@export var damage := 15
@export var fall_speed := 240.0
@export var lifetime := 4.0
@export_flags_2d_physics var world_mask := 1

var landed := false
var _age := 0.0

@onready var hitbox: Hitbox = $Hitbox


func _ready() -> void:
	add_to_group("hazards")
	hitbox.damage = damage
	hitbox.source = self
	hitbox.once_per_activation = true
	hitbox.set_active(true)


func _physics_process(delta: float) -> void:
	if landed:
		return
	_age += delta
	var from := global_position
	var to := from + Vector2(0, fall_speed * delta)
	var q := PhysicsRayQueryParameters2D.create(from, to, world_mask)
	var hit := get_world_2d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() or _age > lifetime:
		landed = true
		if not hit.is_empty():
			Effects.dust(hit["position"]) # G4: impact dust
		hitbox.set_active(false)
		queue_free()
		return
	global_position = to
	rotation += 6.0 * delta
