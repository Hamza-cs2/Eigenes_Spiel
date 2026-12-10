class_name ClockworkSentryEnemy
extends Enemy
## R5 Clock Tower: stationary floor turret. While the player is aggroed AND in sight, the Head turns
## toward them (`turn_speed`); every `attack_cooldown` (2.5 s) it glows for `telegraph_time`, then fires a
## burst of `burst_count` bolts (shared projectile.tscn) `burst_interval` apart along the barrel.
## Only heavy hits interrupt it, and they stun it for `heavy_stun_time` (1.5 s).

signal burst_started

enum State { IDLE, TELEGRAPH, FIRING }

@export var projectile_scene: PackedScene
@export var projectile_speed := 200.0
@export var bolt_tint := Color(1.0, 0.75, 0.35)
@export var burst_count := 3
@export var burst_interval := 0.15
@export var telegraph_time := 0.6
## rad/s
@export var turn_speed := 3.0
@export var heavy_stun_time := 1.5
@export var telegraph_color := Color(2.2, 1.4, 0.5)

var state := State.IDLE
var shots_left := 0
var _t := 0.0
var _glow: Tween

@onready var head: Node2D = $Head
@onready var barrel: Sprite2D = $Head/Barrel
@onready var muzzle: Marker2D = $Head/Muzzle


func _ready() -> void:
	super()
	head.rotation = 0.0 if facing > 0 else PI


func _patrol(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
	if state != State.IDLE:
		_reset()


func _ai(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
	var sees := can_see(target_center())
	if sees and state != State.FIRING:
		var want := (target_center() - head.global_position).angle()
		head.rotation = rotate_toward(head.rotation, want, turn_speed * delta)
		facing = 1 if cos(head.rotation) >= 0.0 else -1
	match state:
		State.IDLE:
			if sees and attack_timer <= 0.0:
				start_burst()
		State.TELEGRAPH:
			_t -= delta
			if _t <= 0.0:
				state = State.FIRING
				shots_left = burst_count
				_t = 0.0
		State.FIRING:
			_t -= delta
			if _t <= 0.0:
				fire_bolt()
				shots_left -= 1
				_t = burst_interval
				if shots_left <= 0:
					_reset()


func start_burst() -> void:
	state = State.TELEGRAPH
	_t = telegraph_time
	attack_timer = attack_cooldown
	burst_started.emit()
	if _glow:
		_glow.kill()
	_glow = create_tween().set_parallel()
	_glow.tween_property(sprite, "self_modulate", telegraph_color, telegraph_time)
	_glow.tween_property(barrel, "self_modulate", telegraph_color, telegraph_time)


func aim_dir() -> Vector2:
	return Vector2.from_angle(head.rotation)


func fire_bolt() -> Projectile:
	var bolt: Projectile = projectile_scene.instantiate()
	bolt.position = get_parent().to_local(muzzle.global_position) # before add_child
	bolt.launch(aim_dir(), projectile_speed, attack_damage, self)
	bolt.modulate = bolt_tint
	get_parent().add_child(bolt)
	return bolt


func _reset() -> void:
	state = State.IDLE
	shots_left = 0
	if _glow:
		_glow.kill()
	sprite.self_modulate = Color.WHITE
	barrel.self_modulate = Color.WHITE


## Light hits do nothing; heavy hits cancel the burst and stun.
func _can_interrupt(info: DamageInfo) -> bool:
	return info.is_heavy


func _interrupt() -> void:
	_reset()
	stun_time = heavy_stun_time
	attack_timer = maxf(attack_timer, heavy_stun_time)
