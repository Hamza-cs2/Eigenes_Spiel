class_name CrossbowTurretSkill
extends Skill
## Deployable turret placed at the player's feet. Shoots the nearest visible enemy every `fire_interval`
## for `lifetime` seconds, then disappears.

@export var lifetime := 8.0
@export var fire_interval := 0.8
@export var shot_range := 160.0
@export var bolt_damage := 6
@export var bolt_speed := 260.0
@export var bolt_knockback := 40.0
## Layer the bolts are put on: PlayerAttack (4).
@export_flags_2d_physics var bolt_layer := 8
## Line of sight is blocked by World (1).
@export_flags_2d_physics var sight_mask := 1
@export var bolt_scene: PackedScene
@export var bolt_texture: Texture2D
@export var place_fx: PackedScene

@onready var sprite: Sprite2D = $Sprite2D
@onready var muzzle: Marker2D = $Muzzle

var shots := 0
var _player: Node2D
var _age := 0.0
var _cd := 0.0
var _done := false


func activate(player: Node2D) -> void:
	_player = player
	snap_to_ground()
	_cd = 0.3
	if place_fx:
		Effects.spawn(place_fx, global_position + Vector2(0, -6))


func _physics_process(delta: float) -> void:
	if _player == null or _done:
		return
	_age += delta
	if _age >= lifetime:
		_done = true
		var tw := create_tween()
		tw.tween_property(sprite, "modulate:a", 0.0, 0.25)
		tw.tween_callback(finished.emit)
		return
	_cd -= delta
	var target := nearest_target()
	if target:
		sprite.flip_h = target.global_position.x < global_position.x
	if _cd > 0.0 or target == null:
		return
	_cd = fire_interval
	_fire_at(target)


## Nearest living enemy in range with a clear line of sight from the muzzle, or null.
func nearest_target() -> Node2D:
	var best: Node2D = null
	var best_d := shot_range
	for n in get_tree().get_nodes_in_group("enemies"):
		var e := n as Node2D
		if e == null or not e.is_inside_tree() or ("dead" in e and e.dead):
			continue
		var d := muzzle.global_position.distance_to(_aim_point(e))
		if d > best_d or not _can_see(e):
			continue
		best = e
		best_d = d
	return best


func _aim_point(e: Node2D) -> Vector2:
	var hb := e.get_node_or_null("Hurtbox") as Node2D
	return hb.global_position if hb else e.global_position + Vector2(0, -8)


func _can_see(e: Node2D) -> bool:
	var q := PhysicsRayQueryParameters2D.create(muzzle.global_position, _aim_point(e), sight_mask)
	return get_world_2d().direct_space_state.intersect_ray(q).is_empty()


func _fire_at(e: Node2D) -> void:
	if bolt_scene == null:
		return
	var dir := (_aim_point(e) - muzzle.global_position).normalized()
	var p: Projectile = bolt_scene.instantiate()
	p.collision_layer = bolt_layer
	var parent := get_parent()
	p.position = parent.to_local(muzzle.global_position + dir * 6.0)
	p.launch(dir, bolt_speed, bolt_damage, _player)
	p.knockback = bolt_knockback
	parent.add_child(p)
	if bolt_texture:
		var s := p.get_node_or_null("Sprite") as Sprite2D
		if s:
			s.texture = bolt_texture
	shots += 1
	Audio.sfx("skill_turret_shot", global_position)
