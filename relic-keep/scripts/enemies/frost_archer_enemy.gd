class_name FrostArcherEnemy
extends ArcherEnemy
## R4: archer whose arrows apply `arrow_status` (freeze). Every `volley_every`-th shot is a fan of
## `volley_count` arrows spread over `volley_spread_deg`.

@export var arrow_status: StatusData
@export var arrow_status_stacks := 1
@export var arrow_tint := Color(0.6, 0.85, 1.0)
@export var volley_every := 3
@export var volley_count := 3
@export var volley_spread_deg := 10.0

var shots_fired := 0


func _release(dir: Vector2) -> void:
	shots_fired += 1
	if volley_every > 0 and shots_fired % volley_every == 0 and volley_count > 1:
		var spread := deg_to_rad(volley_spread_deg)
		for i in volley_count:
			var t := float(i) / float(volley_count - 1) - 0.5 # -0.5 .. 0.5
			_spawn_arrow(clamp_shot(dir.rotated(t * spread)))
	else:
		_spawn_arrow(dir)


func _spawn_arrow(dir: Vector2) -> Projectile:
	var arrow := super(dir)
	if arrow_status:
		arrow.statuses = [{"status": arrow_status, "stacks": arrow_status_stacks}]
	arrow.modulate = arrow_tint
	return arrow
