extends Area2D
## Dropped by enemies. Touch it to heal. Falls onto the floor (child DropFall, W11), then bobs gently.

@export var heal_amount := 10
## Bob height above the floor (px) and speed once landed.
@export var bob_height := 2.0
@export var bob_speed := 3.0

var _time := 0.0

@onready var sprite: Sprite2D = $Sprite
@onready var drop_fall: DropFall = $DropFall


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	if not drop_fall.on_ground and drop_fall.is_physics_processing():
		return
	_time += delta
	sprite.position.y = -bob_height * (0.5 + 0.5 * sin(_time * bob_speed))


func _on_body_entered(body: Node2D) -> void:
	if body is Player and GameState.hp < GameState.get_max_hp():
		GameState.heal_player(heal_amount)
		Audio.sfx("health_orb", global_position)
		GameState.spawn_damage_number(global_position, heal_amount, Color(0.4, 1, 0.4))
		queue_free()
