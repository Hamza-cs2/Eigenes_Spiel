class_name Pendulum
extends Node2D
## R5 Clock Tower: blade swinging from a ceiling tile (origin = ceiling surface). Hurts the player
## (PlayerHitbox, layer 5) and enemies (EnemyHitbox, layer 4) while it swings. Telegraph: at each end of
## the swing it plays the "clock_tick" sfx and flashes before swinging back through the middle.
## The amplitude shrinks on the first physics frame until the blade clears nearby walls.

signal ticked

## Read by HazardPlacer (ceiling mode).
var placement := "ceiling"

@export var damage := 12
## Pivot -> blade centre (px). Ceiling cells have 3 free tiles below (48 px).
@export var length := 34.0
@export var amplitude_deg := 60.0
@export var period := 2.4
@export var min_amplitude_deg := 20.0
@export var tick_flash := Color(2.0, 1.6, 0.8)

var angle := 0.0
var _t := 0.0
var _last_side := 0
var _flash: Tween

@onready var arm: Node2D = $Arm
@onready var blade: Sprite2D = $Arm/Blade
@onready var player_hitbox: Hitbox = $Arm/PlayerHitbox
@onready var enemy_hitbox: Hitbox = $Arm/EnemyHitbox


func _ready() -> void:
	add_to_group("hazards")
	for hb: Hitbox in [player_hitbox, enemy_hitbox]:
		hb.damage = damage
		hb.source = self
		hb.set_active(true)
	_t = randf() * period
	_layout()


func _layout() -> void:
	($Arm/Rod as Sprite2D).position.y = length * 0.5
	($Arm/Rod as Sprite2D).scale.y = length / 32.0
	blade.position.y = length
	player_hitbox.position.y = length
	enemy_hitbox.position.y = length


var _fitted := false


func _physics_process(delta: float) -> void:
	if not _fitted:
		_fitted = true
		_fit_amplitude()
	_t += delta
	var phase := sin(TAU * _t / period)
	angle = deg_to_rad(amplitude_deg) * phase
	arm.rotation = angle
	# Telegraph at the ends of the swing (phase near +-1, once per side).
	var side := 1 if phase > 0.97 else (-1 if phase < -0.97 else 0)
	if side != 0 and side != _last_side:
		_last_side = side
		_tick()


func _tick() -> void:
	ticked.emit()
	Audio.sfx("clock_tick", global_position)
	if _flash:
		_flash.kill()
	blade.modulate = tick_flash
	_flash = create_tween()
	_flash.tween_property(blade, "modulate", Color.WHITE, 0.25)


## Reduce the swing until the blade (circle) at both ends doesn't overlap world tiles.
func _fit_amplitude() -> void:
	var space := get_world_2d().direct_space_state
	var q := PhysicsShapeQueryParameters2D.new()
	var c := CircleShape2D.new()
	c.radius = 6.0
	q.shape = c
	q.collision_mask = 1
	var a := amplitude_deg
	while a > min_amplitude_deg:
		var ok := true
		for s in [-1.0, 1.0]:
			q.transform = Transform2D(0.0, global_position + Vector2(0, length).rotated(deg_to_rad(a * s)))
			if not space.intersect_shape(q, 1).is_empty():
				ok = false
		if ok:
			break
		a -= 5.0
	amplitude_deg = maxf(a, min_amplitude_deg)
