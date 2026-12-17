class_name Enemy
extends CharacterBody2D
## Base class for every enemy. Dead-Cells-style behaviour:
##  - PATROL: walk back and forth around the spawn point, turn at walls and ledges, pause now and then
##  - AGGRO: only when the player is close, roughly on the same height and in line of sight
##  - lose interest when the player gets far away
## Also handles HP, getting hit, knockback, stun, dying, drops and the health bar.
## Subclasses override _ai(delta) (chasing/attacking) and optionally _patrol(delta) and _interrupt().

signal died(enemy: Enemy)
signal health_changed(hp: int, max_hp: int)

const GRAVITY := 900.0
const WORLD_MASK := 1 # layer 1: solid world
## Blocks line of sight: world + one-way platforms (7) + ledges (8). Hazards (see-through) don't.
const SIGHT_MASK := 1 | 64 | 128
const FLOOR_MASK := 1 | 64 | 128 # world + platforms + ledges: something to stand on
const HEALTH_ORB := preload("res://scenes/items/health_orb.tscn")

var _killed_by_player := false # last hit came from the player (juice on kill)
var _squash_tween: Tween
var _sprite_scale := Vector2.ONE

@export var max_hp := 30
@export var move_speed := 50.0
@export var attack_damage := 10
@export_group("Detection")
## Player must be closer than this to be noticed (and visible).
@export var aggro_range := 130.0
## Max height difference to notice the player.
@export var vertical_aggro := 64.0
## Enemy gives up when the player is further away than this.
@export var lose_aggro_range := 260.0
@export_group("Patrol")
@export var patrol_speed_mult := 0.4
## How far from its spawn point the enemy wanders.
@export var patrol_radius := 90.0
## Patrolling enemies turn around before a floor hazard (group "patrol_avoid") this close ahead,
## so they don't keep walking into their own spike traps / poison pools while idle.
@export var hazard_avoid_distance := 24.0
@export_group("Combat")
@export var attack_range := 22.0
@export var attack_cooldown := 1.4
## 0 = full knockback, 1 = immovable.
@export_range(0.0, 1.0) var knockback_resist := 0.0
## If false, getting hit does not cancel this enemy's attack (heavy enemies).
@export var interruptible := true
## If true, the player's HEAVY attack still interrupts this enemy, even when interruptible is false.
## (Bosses turn this off in boss_enemy.gd.)
@export var heavy_staggers := true
@export var uses_gravity := true
@export_range(0.0, 1.0) var health_orb_chance: float = Balance.get_default().health_orb_chance
@export var health_bar_offset := -26.0
@export_group("Loot")
## Coins dropped on death (random between x and y).
@export var coin_drop := Vector2i(2, 4)
## W11: rare weapon drop on death (chance in balance.tres, higher for elites). Bosses turn this off.
@export var can_drop_weapon := true
@export_range(0.0, 1.0) var key_drop_chance: float = Balance.get_default().enemy_key_chance

var hp := 0
var target: Node2D = null
## Set by the defense room: the relic this enemy should attack.
var relic: DefenseRelic = null
var aggroed := false
var home := Vector2.ZERO
var stun_time := 0.0
var attack_timer := 0.0
var facing := 1
var dead := false

var _patrol_pause := 0.0
var _patrol_walk := 0.0

@onready var sprite: AnimatedSprite2D = $Sprite # G2: animated by the "Animator" child (EnemyAnimator)
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var status: StatusComponent = get_node_or_null("StatusComponent")


## Call BEFORE add_child to scale the enemy with the level.
func setup(hp_mult: float, damage_mult: float, p_relic: DefenseRelic = null) -> void:
	max_hp = roundi(max_hp * hp_mult)
	attack_damage = roundi(attack_damage * damage_mult)
	relic = p_relic


func _ready() -> void:
	hp = max_hp
	home = global_position
	add_to_group("enemies")
	hurtbox.hurt.connect(_on_hurt)
	attack_timer = randf_range(0.3, attack_cooldown)
	facing = 1 if randf() < 0.5 else -1
	_patrol_walk = randf_range(1.0, 3.0)
	# Spawn fade-in
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.3)


## Playtest 3: legless (robed) enemies hover: sprite lifted by hover_height px and bobbing by
## hover_bob px (whole pixels). 0 = off. Purely visual (body and hurtbox stay put).
@export_group("Hover")
@export var hover_height := 0.0
@export var hover_bob := 0.0
@export var hover_speed := 2.6
var _hover_base_y := INF
var _hover_t := 0.0


func _update_hover(delta: float) -> void:
	if hover_bob <= 0.0 and hover_height <= 0.0:
		return
	if _hover_base_y == INF:
		_hover_base_y = sprite.position.y
		_hover_t = randf() * TAU
	_hover_t += delta * hover_speed
	sprite.position.y = _hover_base_y - hover_height + roundf(sin(_hover_t) * hover_bob)


func _physics_process(delta: float) -> void:
	_update_hover(delta)
	if dead:
		return
	_pick_target()
	if uses_gravity:
		velocity.y = minf(velocity.y + GRAVITY * delta, 500.0)
	attack_timer = maxf(attack_timer - delta, 0.0)
	if stun_time > 0.0 or (status and status.is_stunned()):
		stun_time = maxf(stun_time - delta, 0.0)
		velocity.x = move_toward(velocity.x, 0.0, 500.0 * delta)
		if not uses_gravity:
			velocity.y = move_toward(velocity.y, 0.0, 500.0 * delta)
	elif target == null:
		_patrol(delta)
	else:
		_ai(delta)
	if status:
		velocity.x *= status.speed_multiplier()
	move_and_slide()
	sprite.flip_h = facing < 0


## Override in subclasses: chase / attack the current target.
func _ai(_delta: float) -> void:
	pass


## Override: cancel a running attack.
func _interrupt() -> void:
	pass


## Override: may this hit interrupt the current attack? (archer: only heavy hits cancel its shot)
func _can_interrupt(_info: DamageInfo) -> bool:
	return true


# ---------------------------------------------------------------- target & detection

func _pick_target() -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	var player_ok := player != null and not player.dead
	if is_instance_valid(relic) and not relic.broken:
		# Defense room: go for the relic, but fight back if the player is right next to us.
		if player_ok and global_position.distance_to(player.global_position) < 45.0:
			target = player
		else:
			target = relic
		return
	if not player_ok:
		aggroed = false
		target = null
		return
	var dist := global_position.distance_to(player.global_position)
	if aggroed:
		if dist > lose_aggro_range:
			aggroed = false
			home = global_position # start patrolling where we lost them
	elif dist < aggro_range and absf(player.global_position.y - global_position.y) < vertical_aggro \
			and can_see(player.global_position):
		aggroed = true
	target = player if aggroed else null


func can_see(point: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(
			global_position + Vector2(0, -10), point + Vector2(0, -10), SIGHT_MASK)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func target_center() -> Vector2:
	return target.global_position + Vector2(0, -10)


# ---------------------------------------------------------------- patrol

## Default ground patrol: walk, turn at walls / ledges / edge of patrol area, pause sometimes.
func _patrol(delta: float) -> void:
	if _patrol_pause > 0.0:
		_patrol_pause -= delta
		velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
		if _patrol_pause <= 0.0 and randf() < 0.5:
			facing *= -1
		return
	_patrol_walk -= delta
	if _patrol_walk <= 0.0:
		_patrol_pause = randf_range(0.6, 1.8)
		_patrol_walk = randf_range(1.5, 3.5)
		return
	var too_far := (global_position.x - home.x) * facing > patrol_radius
	if is_on_wall() or too_far or (is_on_floor() and not has_floor_ahead()) or has_hazard_ahead():
		facing *= -1
	velocity.x = facing * move_speed * patrol_speed_mult


## Is a floor hazard (spike trap, poison pool) right in front of us at our height?
func has_hazard_ahead() -> bool:
	for h in get_tree().get_nodes_in_group("patrol_avoid"):
		var d: Vector2 = (h as Node2D).global_position - global_position
		if absf(d.y) < 12.0 and d.x * facing > 0.0 and d.x * facing < hazard_avoid_distance:
			return true
	return false


## Is there ground in front of our feet? (so we don't walk off ledges while patrolling)
func has_floor_ahead(distance := 10.0) -> bool:
	var from := global_position + Vector2(facing * distance, -4)
	var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(0, 24), FLOOR_MASK)
	return not get_world_2d().direct_space_state.intersect_ray(query).is_empty()


# ---------------------------------------------------------------- damage

func _on_hurt(info: DamageInfo) -> void:
	if dead:
		return
	# Hazards (spike traps etc.) hurt enemies but must not make them hunt the player.
	# Hazards and other enemies (explosions, friendly fire) hurt enemies but must not make them hunt the player.
	_killed_by_player = not _from_world_or_enemy(info)
	if _killed_by_player:
		aggroed = true
		if status and status.has_status(&"burn"):  # K5 "+dmg vs burning"
			info.amount = roundi(info.amount * (1.0 + GameState.get_stat("dmg_vs_burning")))
	hp -= info.amount
	if status:
		status.apply_all(info.statuses)
	GameState.spawn_damage_number(global_position + Vector2(0, health_bar_offset),
			info.amount, Color(1, 0.85, 0.2) if info.is_crit else Color.WHITE)
	Audio.sfx("crit" if info.is_crit else "hit", global_position)
	sprite.modulate = Color(4, 4, 4)
	create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.15)
	var fx_pos := hurtbox.global_position + Vector2(0, -10 if uses_gravity else 0)
	Effects.hit(fx_pos, info.origin, info.is_heavy or info.is_crit)
	if info.is_heavy or info.is_crit:
		Effects.spawn(Effects.CRIT_BURST, fx_pos)
	_hit_squash(1.5 if info.is_heavy or info.is_crit else 1.0)
	var dir := signf(global_position.x - info.origin.x)
	var push := 1.0 - knockback_resist
	velocity.x = dir * info.knockback * push
	if uses_gravity:
		velocity.y = -60.0 * push
	if interruptible and _can_interrupt(info):
		stun_time = 0.25 * push
		_interrupt()
	elif info.is_heavy and heavy_staggers:
		stun_time = 0.35
		_interrupt()
	queue_redraw()
	health_changed.emit(maxi(hp, 0), max_hp)
	if hp <= 0:
		_die()


## Juice: quick squash-and-stretch of the sprite on a hit (Balance.hit_squash). Keeps the
## sprite's own scale (elites are scaled up).
func _hit_squash(strength: float) -> void:
	var amt := Balance.get_default().hit_squash * strength
	if amt <= 0.0:
		return
	if _squash_tween:
		_squash_tween.kill()
		sprite.scale = _sprite_scale
	else:
		_sprite_scale = sprite.scale
	sprite.scale = _sprite_scale * Vector2(1.0 + amt, 1.0 - amt * 0.6)
	_squash_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_squash_tween.tween_property(sprite, "scale", _sprite_scale, 0.18)
	_squash_tween.tween_callback(func() -> void: _squash_tween = null)


## Damage over time (StatusComponent): no knockback, crits or hit flash.
func apply_status_damage(amount: int, tint: Color) -> void:
	if dead:
		return
	hp -= amount
	GameState.spawn_damage_number(global_position + Vector2(0, health_bar_offset), amount, tint)
	queue_redraw()
	health_changed.emit(maxi(hp, 0), max_hp)
	if hp <= 0:
		_die()


func _die() -> void:
	dead = true
	GameState.kills += 1
	hurtbox.set_deferred("monitoring", false)
	for child in find_children("*", "Area2D"):
		child.set_deferred("monitorable", false)
	collision_layer = 0
	if not GameState.no_health_orbs and randf() < health_orb_chance: # R11 curse
		var orb := HEALTH_ORB.instantiate()
		orb.position = position + Vector2(0, -8)
		get_parent().call_deferred("add_child", orb)
	var coins := randi_range(coin_drop.x, coin_drop.y)
	if coins > 0:
		LootPickup.spawn_coins(get_parent(), position + Vector2(0, -12), coins)
	if randf() < key_drop_chance:
		LootPickup.spawn_key(get_parent(), position + Vector2(0, -12))
	if can_drop_weapon: # W11
		EquipmentPickup.maybe_drop_weapon(get_parent(), position + Vector2(0, -12), has_node("EliteModifier"))
	died.emit(self)
	Audio.sfx("enemy_death", global_position)
	var center := global_position + Vector2(0, -10 if uses_gravity else 0)
	Effects.enemy_death(center, clampf(max_hp / 30.0, 0.6, 2.5))
	Effects.spawn(Effects.SOUL_WISP, center)
	if _killed_by_player:
		Audio.sfx("kill_pop", global_position)
		var b := Balance.get_default()
		GameState.hitstop(b.kill_hitstop)
		var player := get_tree().get_first_node_in_group("player") as Player
		if player:
			player.shake(b.kill_shake)
	var tw := create_tween()
	tw.tween_property(self, "modulate", Color(1, 1, 1, 0), 0.25)
	tw.tween_callback(queue_free)


func _draw() -> void:
	if dead or hp >= max_hp:
		return
	var w := 18.0
	var y := health_bar_offset + 4.0
	draw_rect(Rect2(-w / 2 - 1, y - 1, w + 2, 4), Color(0.1, 0.05, 0.1))
	draw_rect(Rect2(-w / 2, y, w * float(hp) / max_hp, 2), Color(0.9, 0.2, 0.25))


func _from_world_or_enemy(info: DamageInfo) -> bool:
	var src: Variant = info.source
	if not (src is Node) or not is_instance_valid(src):
		return false
	var n := src as Node
	while n:
		if n.is_in_group("hazards") or n is Enemy:
			return true
		if n.is_in_group("player"):
			return false
		n = n.get_parent()
	return false
