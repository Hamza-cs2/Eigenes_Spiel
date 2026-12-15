class_name HandCrossbow
extends OffHandLauncher
## W6 off-hand: tap = fire a heavy bolt (big knockback, staggers), then a long reload.
## Playtest 2: carried on the back; on a shot it snaps into the hand (aimed), then goes back.

@export var reload_time := 1.6
@export var reload_sfx := "crossbow_reload"
## Short pause after the shot in which the player can't start other actions.
@export var recoil_time := 0.12
@export var loaded_color := Color.WHITE
@export var empty_color := Color(0.5, 0.5, 0.5, 0.8)
@export_group("Carry (pivot space, facing right)")
## Where the crossbow sits while not in use (behind the body, diagonal).
@export var back_position := Vector2(-3, -14)
@export var back_rotation := -2.3
## In the hand while shooting.
@export var hand_position := Vector2(8, -10)
## Seconds it stays in the hand after a shot, and how fast it moves between back and hand (1/s).
@export var hand_time := 0.35
@export var swap_speed := 40.0

var _in_hand := 0.0
var _aim_rot := 0.0

var reload := 0.0
var _recoil := 0.0

@onready var pivot: Node2D = $Pivot
@onready var sprite: Sprite2D = $Pivot/Sprite


func on_press(player: Node2D) -> void:
	fire(player)


func is_loaded() -> bool:
	return reload <= 0.0


## Fires if loaded. Returns the bolt or null.
func fire(player: Node2D = null) -> Projectile:
	if player == null:
		player = get_player()
	if not is_loaded() or not can_act(player):
		return null
	reload = reload_time
	_recoil = recoil_time
	sprite.modulate = empty_color
	var dir := aim_dir(player)
	var f = player.get("facing")
	_aim_rot = Vector2(absf(dir.x) if (f is int and f != 0) else dir.x, dir.y).angle()
	_in_hand = hand_time
	_place(1.0) # snap into the hand instantly so the shot reads
	return launch(player, dir)


func is_busy() -> bool:
	return _recoil > 0.0


func _ready() -> void:
	_place(1.0)


## Moves the sprite toward the hand (while `_in_hand` > 0) or the back. k = 1 jumps straight there.
func _place(k: float) -> void:
	if sprite == null:
		return
	var held := _in_hand > 0.0
	sprite.position = sprite.position.lerp(hand_position if held else back_position, k)
	sprite.rotation = lerp_angle(sprite.rotation, _aim_rot if held else back_rotation, k)
	sprite.z_index = 1 if held else -1


func _physics_process(delta: float) -> void:
	_recoil = maxf(_recoil - delta, 0.0)
	_in_hand = maxf(_in_hand - delta, 0.0)
	_place(1.0 - exp(-swap_speed * delta))
	var player := get_player()
	if player:
		var f = player.get("facing")
		if f is int and f != 0:
			pivot.scale.x = f
	if reload <= 0.0:
		return
	reload = maxf(reload - delta, 0.0)
	if reload <= 0.0:
		sprite.modulate = loaded_color
		if reload_sfx != "":
			Audio.sfx(reload_sfx)


func sustained_shots_per_second() -> float:
	return 1.0 / maxf(reload_time + recoil_time, 0.05)
