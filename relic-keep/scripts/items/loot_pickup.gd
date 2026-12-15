class_name LootPickup
extends RigidBody2D
## A coin or a key that bounces out of enemies / chests. Flies to the player when close (magnet).
## Physics: collision_layer 0, mask 1+7+8 (lands on ground, platforms, ledges).
## Child "PickupArea" (Area2D, mask 2) collects it on touch.

enum Kind { COIN, KEY, SHARD }

## Loaded on first use (not preloaded: these scenes use this script themselves).
const COIN_SCENE_PATH := "res://scenes/items/coin.tscn"
const KEY_SCENE_PATH := "res://scenes/items/key_pickup.tscn"
const SHARD_SCENE_PATH := "res://scenes/items/shard.tscn"
const PICKUP_DELAY := 0.35

@export var kind: Kind = Kind.COIN
@export var value := 1
@export var magnet_range := 56.0
## Sprite sheets with hframes > 1 (coin) spin at this rate; random start frame.
@export var spin_fps := 9.0
@export var magnet_speed := 280.0
## FIX6: the magnet lets go when the target gets this many times magnet_range away (teleport, door).
@export var magnet_release_mult := 3.0
## FIX6: physics mask of solid tiles a pickup must never rest inside (1 = World).
@export_flags_2d_physics var solid_mask := 1
## FIX6: how many 8 px steps the unstick search tries in each direction.
@export var unstick_steps := 6

var _age := 0.0
var _spin_t := 0.0
var _magnet := false
var _collected := false
## FIX6: last position that was not inside a solid tile (unstick target).
var _last_free_pos := Vector2.INF

@onready var area: Area2D = $PickupArea
@onready var sprite: Sprite2D = $Sprite


## Spawns `amount` coins as a few bouncing pieces (big coins are worth 10).
static func spawn_coins(parent: Node, pos: Vector2, amount: int) -> void:
	var pieces: Array[int] = []
	while amount >= 10 and pieces.size() < 10:
		pieces.append(10)
		amount -= 10
	while amount > 0 and pieces.size() < 14:
		pieces.append(1)
		amount -= 1
	if amount > 0:
		pieces[0] += amount
	for v in pieces:
		var c: LootPickup = (load(COIN_SCENE_PATH) as PackedScene).instantiate()
		c.value = v
		c.position = pos
		c.linear_velocity = Vector2(randf_range(-90, 90), randf_range(-220, -120))
		parent.add_child.call_deferred(c)


## Spawns `amount` shard pickups (1 each, max 12 pieces; the rest is added to the first).
static func spawn_shards(parent: Node, pos: Vector2, amount: int) -> void:
	var n := mini(amount, 12)
	for i in n:
		var s: LootPickup = (load(SHARD_SCENE_PATH) as PackedScene).instantiate()
		s.value = 1 + (amount - n if i == 0 else 0)
		s.position = pos
		s.linear_velocity = Vector2(randf_range(-90, 90), randf_range(-220, -120))
		parent.add_child.call_deferred(s)


static func spawn_key(parent: Node, pos: Vector2) -> LootPickup:
	var k: LootPickup = (load(KEY_SCENE_PATH) as PackedScene).instantiate()
	k.position = pos
	k.linear_velocity = Vector2(randf_range(-40, 40), -180)
	parent.add_child.call_deferred(k)
	return k


func _ready() -> void:
	lock_rotation = true
	area.body_entered.connect(_on_body_entered)
	if kind == Kind.COIN and value >= 10:
		sprite.scale = Vector2(2, 2) # whole-number scale keeps the pixels even
		sprite.modulate = Color(1.2, 0.9, 0.6)
	_spin_t = randf() * 4.0


func _physics_process(delta: float) -> void:
	_age += delta
	var spr := sprite as Sprite2D
	if spr and spr.hframes > 1 and spin_fps > 0.0:
		_spin_t += delta * spin_fps
		spr.frame = int(_spin_t) % spr.hframes
	if _collected:
		return
	if not _magnet:
		_guard_solid()
	if _age < PICKUP_DELAY:
		return
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null or player.dead:
		_release_magnet()
		return
	var target := player.global_position + Vector2(0, -10)
	if _magnet and global_position.distance_to(target) > magnet_range * magnet_release_mult:
		_release_magnet() # FIX6: player teleported away -> don't fly through walls after him
	if not _magnet and global_position.distance_to(target) < magnet_range and _has_line_of_sight(target):
		_magnet = true
		set_deferred("freeze", true)
	if _magnet:
		global_position = global_position.move_toward(target, magnet_speed * delta)
		if global_position.distance_to(target) < 8.0:
			_collect()


## FIX6: only pull pickups the player can "see" (no magnet through walls).
func _has_line_of_sight(target: Vector2) -> bool:
	var q := PhysicsRayQueryParameters2D.create(global_position, target, solid_mask)
	return get_world_2d().direct_space_state.intersect_ray(q).is_empty()


func _release_magnet() -> void:
	if not _magnet:
		return
	_magnet = false
	set_deferred("freeze", false)
	_guard_solid()


func is_inside_solid(pos := global_position) -> bool:
	var q := PhysicsPointQueryParameters2D.new()
	q.position = pos
	q.collision_mask = solid_mask
	q.collide_with_areas = false
	return not get_world_2d().direct_space_state.intersect_point(q, 1).is_empty()


## FIX6: keys/coins must never end inside solid tiles. Remembers the last free spot; if the pickup
## is inside a wall it goes back there (or to the nearest free spot found around it).
func _guard_solid() -> void:
	if not is_inside_tree():
		return
	if not is_inside_solid():
		_last_free_pos = global_position
		return
	var to := _last_free_pos
	if to == Vector2.INF or is_inside_solid(to):
		to = _find_free_spot()
	if to != Vector2.INF:
		global_position = to
		linear_velocity = Vector2.ZERO
		_last_free_pos = to


func _find_free_spot() -> Vector2:
	for i in range(1, unstick_steps + 1):
		for dir: Vector2 in [Vector2.UP, Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN]:
			var p := global_position + dir * 8.0 * i
			if not is_inside_solid(p):
				return p
	return Vector2.INF


func _on_body_entered(body: Node2D) -> void:
	if body is Player and _age >= PICKUP_DELAY:
		_collect()


static var _streak := 0
static var _streak_ms := 0


## Juice: coins/shards picked up in quick succession ring higher and higher (Balance "Juice").
static func _streak_pitch() -> float:
	var b := Balance.get_default()
	var now := Time.get_ticks_msec()
	_streak = _streak + 1 if now - _streak_ms <= int(b.coin_streak_window * 1000.0) else 0
	_streak_ms = now
	return minf(1.0 + _streak * b.coin_streak_step, b.coin_streak_max)


func _collect() -> void:
	if _collected:
		return
	_collected = true
	Audio.sfx(["coin", "key", "shard"][kind], global_position, _streak_pitch() if kind != Kind.KEY else 1.0)
	if kind == Kind.COIN:
		GameState.add_coins(value)
		GameState.spawn_damage_number(global_position + Vector2(0, -8), value, Color(1, 0.85, 0.3))
	elif kind == Kind.SHARD:
		GameState.add_shards(value)
		GameState.spawn_damage_number(global_position + Vector2(0, -8), value, Color(0.4, 0.9, 1))
	else:
		GameState.add_key()
		GameState.spawn_damage_number(global_position + Vector2(0, -8), 1, Color(0.8, 0.9, 1))
	queue_free()
