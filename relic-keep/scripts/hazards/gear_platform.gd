class_name GearPlatform
extends AnimatableBody2D
## R5 Clock Tower: moving one-way platform (layer 7) that travels back and forth by `travel` px
## from its start position (origin = top centre of the first/home tile row) and carries the player.
## `width_tiles` sizes the collision + sprite strip. Built by GearDecorator from platform tile runs.

@export var width_tiles := 2:
	set(v):
		width_tiles = maxi(v, 1)
		if is_node_ready():
			_apply_width()
## Offset of the far end from the home position (px). Horizontal or vertical.
@export var travel := Vector2(48, 0)
@export var speed := 32.0
## Pause at each end (s).
@export var end_pause := 0.6
@export var cog_spin := 4.0

var home := Vector2.ZERO
## 0 = at home, 1 = at the far end.
var progress := 0.0
var _dir := 1.0
var _pause := 0.0

@onready var strip: Sprite2D = $Strip
@onready var cog: Sprite2D = $Cog
@onready var shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	add_to_group("hazards")
	add_to_group("gear_platforms")
	sync_to_physics = true
	home = position
	_apply_width()


func _apply_width() -> void:
	var w := width_tiles * 16.0
	var r := (shape.shape as RectangleShape2D).duplicate() as RectangleShape2D
	r.size.x = w
	shape.shape = r
	strip.region_rect = Rect2(0, 0, w, strip.texture.get_height())


func _physics_process(delta: float) -> void:
	var length := travel.length()
	if length < 1.0:
		return
	if _pause > 0.0:
		_pause -= delta
		return
	progress += _dir * speed * delta / length
	if progress >= 1.0 or progress <= 0.0:
		progress = clampf(progress, 0.0, 1.0)
		_dir = -_dir
		_pause = end_pause
	position = home + travel * progress
	cog.rotation += _dir * cog_spin * delta
