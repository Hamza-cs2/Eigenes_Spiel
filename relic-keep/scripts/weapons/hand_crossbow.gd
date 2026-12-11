class_name HandCrossbow
extends OffHandLauncher
## W6 off-hand: tap = fire a heavy bolt (big knockback, staggers), then a long reload.

@export var reload_time := 1.6
@export var reload_sfx := "crossbow_reload"
## Short pause after the shot in which the player can't start other actions.
@export var recoil_time := 0.12
@export var loaded_color := Color.WHITE
@export var empty_color := Color(0.5, 0.5, 0.5, 0.8)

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
	return launch(player)


func is_busy() -> bool:
	return _recoil > 0.0


func _physics_process(delta: float) -> void:
	_recoil = maxf(_recoil - delta, 0.0)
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
