class_name FireWave
extends Hitbox
## B6: low wall of fire sweeping along the floor (Ash King phase 3). Jump over it or dash through it.
## Origin = floor point. Call launch(dir) before add_child. Layer 5 (EnemyAttack), Mask 0, group "hazards".

@export var speed := 150.0
## Distance travelled before it burns out.
@export var travel := 340.0
@export var status: StatusData
@export var status_stacks := 1

var dir := 1
var _moved := 0.0


func launch(p_dir: int, p_speed := -1.0, p_travel := -1.0) -> void:
	dir = 1 if p_dir >= 0 else -1
	if p_speed > 0.0:
		speed = p_speed
	if p_travel > 0.0:
		travel = p_travel


func _ready() -> void:
	start_active = true
	super()
	add_to_group("hazards")
	add_to_group("fire_waves")
	if status:
		statuses = [{"status": status, "stacks": status_stacks}]
	$Visual.scale.x = dir


func _physics_process(delta: float) -> void:
	var step := speed * delta
	position.x += dir * step
	_moved += step
	if _moved >= travel:
		set_active(false)
		$Flames.emitting = false
		set_physics_process(false)
		get_tree().create_timer($Flames.lifetime, false).timeout.connect(queue_free)
