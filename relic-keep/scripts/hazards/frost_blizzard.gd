class_name FrostBlizzard
extends Node2D
## B4: Frost Colossus phase-2 arena hazard. Origin = arena floor center (world x = middle of `span`).
## Every `interval` s drops `count` telegraphed Icicles (B3, freeze) between span.x..span.y (world x),
## the first one on the player. Snow (CPUParticles2D) is only visual. Group "hazards"; the boss frees it on death.
## Set span / floor_y / tunables BEFORE add_child.

@export var icicle_scene: PackedScene
@export var interval := 4.0
@export var count := 2
@export var damage := 10
@export var telegraph := 0.9
@export var fall_height := 200.0

## World x range of the arena floor.
var span := Vector2(-150, 150)
var _t := 0.0
var drops := 0


func _ready() -> void:
	add_to_group("hazards")
	add_to_group("blizzards")
	_t = interval * 0.5


func _physics_process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = interval
	drop_wave()


## Drops one wave of icicles (one on the player). Returns the icicles.
func drop_wave() -> Array[Icicle]:
	var res: Array[Icicle] = []
	if icicle_scene == null or get_parent() == null:
		return res
	var player := get_tree().get_first_node_in_group("player") as Node2D
	for i in count:
		var x := randf_range(span.x + 8.0, span.y - 8.0)
		if i == 0 and player:
			x = clampf(player.global_position.x, span.x + 8.0, span.y - 8.0)
		var ic: Icicle = icicle_scene.instantiate()
		ic.setup_at(get_parent().to_local(Vector2(x, global_position.y)), fall_height, damage, self)
		ic.telegraph = telegraph
		get_parent().add_child(ic)
		res.append(ic)
	drops += 1
	return res
