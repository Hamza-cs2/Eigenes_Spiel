class_name CollapseZone
extends Node2D
## Collapsed room: falling rock + dust overlay and a damage zone that hurts the player every tick.

var damage := Balance.get_default().collapse_damage
var tick := Balance.get_default().collapse_tick
var size := Vector2(640, 320)

var _t := 0.0

@onready var hitbox: Hitbox = $Hitbox
@onready var rocks: CPUParticles2D = $Rocks
@onready var dust: CPUParticles2D = $Dust


## Call before add_child. `room_size` in px; the zone sits at the room origin.
func configure(room_size: Vector2, p_damage: int, p_tick: float) -> void:
	size = room_size
	damage = p_damage
	tick = p_tick


func _ready() -> void:
	add_to_group("hazards")
	hitbox.source = self
	hitbox.damage = damage
	hitbox.knockback = 60.0
	var shape := RectangleShape2D.new()
	shape.size = size
	var cs := hitbox.get_node("CollisionShape2D") as CollisionShape2D
	cs.shape = shape
	cs.position = size / 2.0
	hitbox.set_active(true)
	for p: CPUParticles2D in [rocks, dust]:
		p.position = Vector2(size.x / 2.0, 20.0)
		p.emission_rect_extents = Vector2(size.x / 2.0, 2.0)


func _physics_process(delta: float) -> void:
	_t += delta
	if _t >= tick:
		_t = 0.0
		hitbox.set_active(false)
		hitbox.set_active(true)
