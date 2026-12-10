class_name PenitentEnemy
extends Enemy
## R11 Penitent: slow walker, no attack. On death it leaves a PenitentBlast (0.6 s telegraph, r=48).

const BLAST := preload("res://scripts/enemies/penitent_blast.gd")

@export_group("Explosion")
@export var blast_radius := 48.0
@export var blast_fuse := 0.6
@export var blast_damage := 25


func _ai(delta: float) -> void:
	var to := target.global_position - global_position
	facing = 1 if to.x > 0.0 else -1
	if is_on_floor() and not has_floor_ahead() and to.y < 16.0:
		velocity.x = move_toward(velocity.x, 0.0, 700.0 * delta)
	else:
		velocity.x = facing * move_speed


func _die() -> void:
	if dead:
		return
	var blast: PenitentBlast = BLAST.new()
	blast.radius = blast_radius
	blast.fuse = blast_fuse
	blast.damage = blast_damage
	blast.position = position + Vector2(0, -9)
	get_parent().call_deferred("add_child", blast)
	super()
