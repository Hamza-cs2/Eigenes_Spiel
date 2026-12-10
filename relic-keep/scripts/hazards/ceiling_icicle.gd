class_name CeilingIcicle
extends Node2D
## R4: icicle hanging from a ceiling tile (origin = ceiling surface). When the player passes underneath
## (Trigger area) it shakes for `shake_time`, then drops a falling `icicle_scene` (B3 Icicle: freeze on hit)
## onto the floor below. Regrows after `regrow_time` (0 = never). HazardPlacer reads `placement`.

enum State { IDLE, SHAKING, FALLEN }

## Read by HazardPlacer (floor hazards have no such property).
var placement := "ceiling"

@export var icicle_scene: PackedScene
@export var damage := 10
@export var shake_time := 0.45
@export var shake_px := 1.5
@export var fall_speed := 320.0
## Used when no floor is found below.
@export var max_fall := 160.0
@export var regrow_time := 6.0

var state := State.IDLE

@onready var sprite: Sprite2D = $Sprite
@onready var trigger: Area2D = $Trigger
@onready var flakes: CPUParticles2D = $Flakes
var _sprite_home: Vector2


func _ready() -> void:
	add_to_group("hazards")
	_sprite_home = sprite.position
	trigger.body_entered.connect(_on_body_entered)


## First physics frame: shrink the trigger to the floor below (so players on lower floors don't trip it).
func _physics_process(_delta: float) -> void:
	set_physics_process(false)
	var cs := trigger.get_node("CollisionShape2D") as CollisionShape2D
	var from := global_position + Vector2(0, 2)
	var hit := get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(from, from + Vector2(0, max_fall), 1))
	var depth := max_fall
	if hit:
		depth = (hit.position as Vector2).y - global_position.y
	var r := (cs.shape as RectangleShape2D).duplicate() as RectangleShape2D
	r.size.y = depth
	cs.shape = r
	cs.position.y = depth * 0.5


func _on_body_entered(b: Node2D) -> void:
	if b is Player and state == State.IDLE:
		trigger_fall()


func trigger_fall() -> void:
	if state != State.IDLE:
		return
	state = State.SHAKING
	flakes.restart()
	var tw := create_tween()
	var steps := maxi(int(shake_time / 0.05), 1)
	for i in steps:
		tw.tween_property(sprite, "position:x", _sprite_home.x + (shake_px if i % 2 == 0 else -shake_px), 0.05)
	tw.tween_property(sprite, "position:x", _sprite_home.x, 0.0)
	tw.tween_callback(_drop)


func _drop() -> void:
	state = State.FALLEN
	sprite.visible = false
	var start := sprite.global_position
	var floor_y := start.y + max_fall
	var q := PhysicsRayQueryParameters2D.create(start, start + Vector2(0, max_fall), 1)
	var hit := get_world_2d().direct_space_state.intersect_ray(q)
	if hit:
		floor_y = (hit.position as Vector2).y
	if icicle_scene and get_parent():
		var ic: Icicle = icicle_scene.instantiate()
		ic.setup_at(get_parent().to_local(Vector2(start.x, floor_y)), floor_y - start.y, damage, self)
		ic.telegraph = 0.0 # the shake was the telegraph
		ic.speed = fall_speed
		get_parent().add_child(ic)
	if regrow_time > 0.0:
		get_tree().create_timer(regrow_time, false).timeout.connect(_regrow)


func _regrow() -> void:
	if not is_inside_tree():
		return
	sprite.visible = true
	sprite.scale = Vector2(1, 0.1)
	var tw := create_tween()
	tw.tween_property(sprite, "scale", Vector2.ONE, 0.6)
	tw.tween_callback(func() -> void: state = State.IDLE)
