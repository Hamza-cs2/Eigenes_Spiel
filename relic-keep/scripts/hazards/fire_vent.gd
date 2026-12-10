class_name FireVent
extends Node2D
## R6 Throne of Ash floor hazard (HazardPlacer floor mode; origin = floor surface, top centre of the tile).
## Cycles IDLE (`idle_time`) -> WARNING smoke (`warning_time`) -> FLAME column (`flame_time`,
## `column_height` px tall). The flame hurts the player AND enemies and applies `status` (burn).

enum State { IDLE, WARNING, FLAME }

@export var idle_time := 2.5
@export var warning_time := 0.6
@export var flame_time := 1.0
## 2 tiles.
@export var column_height := 32.0
@export var damage := 10
@export var status: StatusData
@export var status_stacks := 1
## Start at a random point of the idle phase so neighbouring vents don't fire in sync.
@export var random_start := true

var state: State = State.IDLE
var _t := 0.0

@onready var column: Sprite2D = $Column
@onready var smoke: CPUParticles2D = $Smoke
@onready var flames: CPUParticles2D = $Flames
@onready var player_hitbox: Hitbox = $PlayerHitbox
@onready var enemy_hitbox: Hitbox = $EnemyHitbox


func _ready() -> void:
	add_to_group("hazards")
	var entries: Array = [{"status": status, "stacks": status_stacks}] if status else []
	for hb: Hitbox in [player_hitbox, enemy_hitbox]:
		hb.source = self
		hb.damage = damage
		hb.statuses = entries.duplicate()
		var cs := hb.get_node("CollisionShape2D") as CollisionShape2D
		var shape := (cs.shape as RectangleShape2D).duplicate() as RectangleShape2D
		shape.size.y = column_height
		cs.shape = shape
		cs.position.y = -column_height / 2.0
	if column.texture:
		column.scale.y = column_height / column.texture.get_height()
	column.position.y = -column_height / 2.0
	_set_state(State.IDLE)
	if random_start:
		_t = randf() * idle_time


func _physics_process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	match state:
		State.IDLE: _set_state(State.WARNING)
		State.WARNING: _set_state(State.FLAME)
		State.FLAME: _set_state(State.IDLE)


func _set_state(s: State) -> void:
	state = s
	_t = [idle_time, warning_time, flame_time][s]
	var on := s == State.FLAME
	smoke.emitting = s == State.WARNING
	flames.emitting = on
	column.visible = on
	player_hitbox.set_active(on)
	enemy_hitbox.set_active(on)


func is_burning() -> bool:
	return state == State.FLAME
