class_name FireBombSkill
extends Skill
## Thrown bomb: flies in an arc in the player's facing direction, explodes on contact or after `fuse`.

@export var damage := 20
@export var knockback := 120.0
@export var radius := 40.0
@export var fuse := 1.2
@export var throw_speed := Vector2(170.0, -150.0)
@export var gravity := 600.0
## Physics mask for contact: World (1) + Enemies (3).
@export_flags_2d_physics var contact_mask := 5
@export var statuses: Array[StatusData] = []
@export var explosion_fx: PackedScene

@onready var hitbox: Hitbox = $Hitbox
@onready var shape: CollisionShape2D = $Hitbox/CollisionShape2D
@onready var sprite: Sprite2D = $Sprite2D

var velocity := Vector2.ZERO
var exploded := false
var _player: Node2D
var _age := 0.0


func activate(player: Node2D) -> void:
	_player = player
	var dir := float(player.get("facing") if "facing" in player else 1)
	velocity = Vector2(throw_speed.x * dir, throw_speed.y)
	position += Vector2(0, -12)
	(shape.shape as CircleShape2D).radius = radius


func _physics_process(delta: float) -> void:
	if exploded or _player == null:
		return
	_age += delta
	velocity.y += gravity * delta
	var from := global_position
	var to := from + velocity * delta
	var q := PhysicsRayQueryParameters2D.create(from, to, contact_mask)
	if _player is CollisionObject2D:
		q.exclude = [(_player as CollisionObject2D).get_rid()]
	var hit := get_world_2d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		global_position = hit["position"]
		_explode()
		return
	global_position = to
	sprite.rotation += 10.0 * delta
	if _age >= fuse:
		_explode()


func _explode() -> void:
	if exploded:
		return
	exploded = true
	sprite.visible = false
	hitbox.source = _player
	hitbox.damage = damage
	hitbox.knockback = knockback
	hitbox.statuses = statuses.duplicate()
	hitbox.set_active(true)
	if explosion_fx:
		Effects.spawn(explosion_fx, global_position)
	await get_tree().create_timer(0.2).timeout
	finished.emit()
