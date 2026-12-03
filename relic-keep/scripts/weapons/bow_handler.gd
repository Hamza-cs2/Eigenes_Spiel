class_name BowHandler
extends Node2D
## Player child. While GameState.main_hand is RANGED: hold `attack` to charge, release to fire an arrow
## toward the held direction (8 dirs, default = facing); `heavy_attack` = 3-arrow spread.

@export var projectile_scene: PackedScene = preload("res://scenes/combat/projectile.tscn")
@export_flags_2d_physics var attack_layer := 8
## Seconds to reach charge level 1/2/3 and damage multiplier per level. Below level 1 = cancelled.
@export var charge_times: Array[float] = [0.25, 0.5, 0.8]
@export var charge_mults: Array[float] = [0.6, 1.0, 1.6]
@export var full_charge_max_hits := 3
@export var arrow_speed := 260.0
@export var arrow_knockback := 80.0
@export var spread_degrees := 14.0
@export var spread_count := 3
@export var spread_mult := 0.8
@export var shot_cooldown := 0.25
@export var heavy_cooldown := 0.7
@export var muzzle_offset := Vector2(0, -10)

@onready var bar: ChargeBar = $ChargeBar

var charging := false
var charge_time := 0.0
var cooldown := 0.0
var player: Player


func _ready() -> void:
	player = get_parent() as Player
	bar.set_charge(0.0, 0)


## True while the equipped main-hand is a ranged weapon (player.gd skips melee then).
func is_active() -> bool:
	var w: WeaponData = GameState.main_hand
	return w != null and w.type == WeaponData.Type.RANGED


func charge_level() -> int:
	var lvl := 0
	for i in charge_times.size():
		if charge_time >= charge_times[i]:
			lvl = i + 1
	return lvl


func aim_dir() -> Vector2:
	var d := Vector2(Input.get_axis("move_left", "move_right"), Input.get_action_strength("move_down") - Input.get_action_strength("jump"))
	if d == Vector2.ZERO:
		return Vector2(player.facing, 0)
	return d.normalized()


func _physics_process(delta: float) -> void:
	cooldown = maxf(0.0, cooldown - delta)
	if not is_active() or player.input_locked or (player.status != null and player.status.is_stunned()) or player.dead:
		_cancel()
		return
	if charging:
		charge_time += delta
		var d := aim_dir()
		if absf(d.x) > 0.1:
			player.facing = 1 if d.x > 0.0 else -1
		bar.set_charge(charge_time / charge_times[-1], charge_level())
		if Input.is_action_just_released("attack"):
			var lvl := charge_level()
			if lvl > 0:
				fire(lvl)
			_cancel()
	elif cooldown <= 0.0:
		if Input.is_action_just_pressed("heavy_attack"):
			fire_spread()
		elif Input.is_action_just_pressed("attack"):
			charging = true
			charge_time = 0.0


func _cancel() -> void:
	charging = false
	charge_time = 0.0
	bar.set_charge(0.0, 0)


func fire(level: int, dir: Vector2 = Vector2.ZERO) -> Projectile:
	if dir == Vector2.ZERO:
		dir = aim_dir()
	var mult := charge_mults[clampi(level - 1, 0, charge_mults.size() - 1)]
	var p := _spawn(dir, mult)
	if level >= charge_times.size():
		p.max_hits = full_charge_max_hits
	cooldown = shot_cooldown
	return p


func fire_spread(dir: Vector2 = Vector2.ZERO) -> Array[Projectile]:
	if dir == Vector2.ZERO:
		dir = aim_dir()
	var out: Array[Projectile] = []
	for i in spread_count:
		var off := (i - (spread_count - 1) / 2.0) * deg_to_rad(spread_degrees)
		out.append(_spawn(dir.rotated(off), spread_mult))
	cooldown = heavy_cooldown
	return out


func _spawn(dir: Vector2, mult: float) -> Projectile:
	var p: Projectile = projectile_scene.instantiate()
	p.collision_layer = attack_layer
	var parent := player.get_parent()
	p.position = parent.to_local(player.global_position + muzzle_offset + dir * 8.0)
	p.launch(dir, arrow_speed, roundi(GameState.get_stat("damage") * mult), player)
	p.knockback = arrow_knockback
	var list: Array = []
	var w: WeaponData = GameState.main_hand
	for id in w.statuses:
		var path := "res://data/statuses/%s.tres" % id
		if ResourceLoader.exists(path):
			list.append(load(path))
	p.statuses = list
	p.hit_landed.connect(func(_h: Hurtbox) -> void: GameState.on_player_dealt_damage(p.damage))
	parent.add_child(p)
	return p
