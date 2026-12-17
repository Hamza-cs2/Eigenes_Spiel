class_name Player
extends CharacterBody2D
## Player: run, variable jump, coyote time, jump buffer, air jumps (items), dash with i-frames,
## 3-hit combo attack (each swing goes where you're holding, with a bit of aim assist up/down),
## ground slam (tap down when you're at least SLAM_MIN_HEIGHT above the ground below you - higher than a
## normal jump, so it works when jumping/falling off ledges but not when hopping on flat ground;
## hits enemies on the way down, falls through platforms but lands on
## ledges/ground, shockwave on impact), drop through platforms AND ledges (down + jump),
## knockback + i-frames when hit.
## Heavy attack (right mouse / K / RB): slow windup, big hitbox, lots of damage + knockback, a
## small lunge forward and it staggers enemies that normal hits don't interrupt (not bosses).
## Particles: run dust, jump/land dust, dash trail, heavy-attack charge (nodes in player.tscn),
## plus one-shot effects from res://scenes/effects/ via Effects.spawn().

signal died
## Emitted when a ground slam hits the floor (useful for effects / sound).
signal slam_landed

const GRAVITY := 900.0
const MAX_FALL_SPEED := 480.0
const RUN_SPEED := 140.0
const GROUND_ACCEL := 1200.0
const GROUND_FRICTION := 1600.0
## B3: IcePatch overlaps; accel/friction multiplier while > 0 and on the floor.
const ICE_MULT := 0.2
var ice_contacts := 0
const AIR_ACCEL := 900.0
## Horizontal speed in the air relative to RUN_SPEED (longer jumps without more height).
const AIR_SPEED_MULT := 1.3
## Floaty apex: while jump is held and |velocity.y| < APEX_WINDOW, gravity is scaled down.
const APEX_WINDOW := 60.0
const APEX_GRAVITY_MULT := 0.5
const JUMP_VELOCITY := -330.0
const AIR_JUMP_VELOCITY := -300.0
const JUMP_CUT := 0.45
const DASH_SPEED := 340.0
const DASH_TIME := 0.15
## Playtest 2: dash strike (attack during a dash). One AttackData per weapon motion; a weapon can
## override it with WeaponData.dash_attack. Timing window: see Balance "Dash strike".
const DASH_ATTACKS := {
	WeaponData.Motion.SWING: preload("res://data/attacks/dash_swing.tres"),
	WeaponData.Motion.THRUST: preload("res://data/attacks/dash_thrust.tres"),
	WeaponData.Motion.SMASH: preload("res://data/attacks/dash_smash.tres"),
}
const SLASH_TEX := preload("res://assets/sprites/slash.png")
const THRUST_TEX := preload("res://assets/sprites/thrust.png")
const BASE_DASH_COOLDOWN := 0.6
const HURT_INVINCIBILITY := 0.8
const KNOCKBACK_TIME := 0.18

## Legacy reference values of the Rusty Sword (tests compare data/weapons/rusty_sword.tres to them).
## Attacks now read WeaponData; these are no longer used by the logic.
const COMBO_DAMAGE := [1.0, 1.0, 1.6]
const COMBO_KNOCKBACK := [70.0, 70.0, 180.0]
const SWING_WINDUP := 0.05
const SWING_ACTIVE := 0.1
const SWING_RECOVER := 0.14
const HEAVY_WINDUP := 0.3
const HEAVY_ACTIVE := 0.12
const HEAVY_RECOVER := 0.3
const HEAVY_DAMAGE_MULT := 2.5
const HEAVY_KNOCKBACK := 260.0
const HEAVY_LUNGE := 150.0


## Heavy attack timings (seconds, divided by attack speed) and power.
## Time after a heavy attack before the next one can start.
const HEAVY_COOLDOWN := 0.35
## Damage = damage stat * HEAVY_DAMAGE_MULT * heavy_damage stat (upgrades raise heavy_damage).
## Forward push when the heavy hit comes out (only on the ground).
## Running slower than this (px/s) makes no run dust.
const RUN_DUST_SPEED := 60.0
## Collision layer 7 "Platforms" (one-way, the slam falls through them) and
## layer 8 "Ledges" (one-way, between stacked rooms: the slam lands on them).
## Works with ANY tileset that puts its tiles on those layers.
const PLATFORM_LAYER_BIT := 64
const LEDGE_LAYER_BIT := 128
const DROP_THROUGH_TIME := 0.25

const SLAM_SPEED := 620.0
## Playtest 3: own pixel-snapped camera follow (Camera2D smoothing at sub-pixel positions made the
## world/player jitter and the catch-up step unevenly). Camera sits at the player + offset, rounded.
const CAMERA_OFFSET := Vector2(0, -24)
const CAMERA_SMOOTH := 9.0
const SLAM_DAMAGE_MULT := 2.0
const SLAM_KNOCKBACK := 220.0
const SLAM_ACTIVE_TIME := 0.12
## The slam only works when the ground (or ledge) below you is at least this far down (pixels).
## A normal jump reaches ~60 px, so 72 px = 4.5 tiles means: no slam from a jump on flat ground.
const SLAM_MIN_HEIGHT := 72.0
## What counts as "ground" for the slam height: World (1) + Ledges (8). Platforms don't count,
## because the slam falls through them anyway.
const SLAM_GROUND_MASK := 1 | 128
## Damage multiplier for enemies you hit while still falling (the landing shockwave is SLAM_DAMAGE_MULT).
const SLAM_FALL_DAMAGE_MULT := 1.0
const SLAM_FALL_KNOCKBACK := 150.0

## Aim assist: enemies inside this box (relative to your chest, in front of you) pull the swing
## up/down toward them. x = how far in front, y = how far above (negative) / below (positive).
const AIM_ASSIST_RANGE_X := 48.0
const AIM_ASSIST_UP := 48.0
const AIM_ASSIST_DOWN := 20.0
## Max the swing gets shifted up / down (pixels).
const AIM_MAX_UP := 30.0
const AIM_MAX_DOWN := 14.0
## Without direction keys, the swing may also turn around to an enemy this close behind you.
const AIM_TURN_RANGE := 28.0

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var status: StatusComponent = get_node_or_null("StatusComponent")
@onready var flask: Flask = get_node_or_null("Flask")
@onready var attack_pivot: Node2D = $AttackPivot
@onready var hitbox: Hitbox = $AttackPivot/Hitbox
@onready var slash: Sprite2D = $AttackPivot/Slash
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var camera: Camera2D = $Camera2D
@onready var coyote_timer: Timer = $CoyoteTimer
@onready var jump_buffer_timer: Timer = $JumpBufferTimer
@onready var dash_timer: Timer = $DashTimer
@onready var dash_cooldown_timer: Timer = $DashCooldownTimer
@onready var invincible_timer: Timer = $InvincibleTimer
@onready var slam_hitbox: Hitbox = $SlamHitbox
@onready var slam_fall_hitbox: Hitbox = $SlamFallHitbox
@onready var slam_dust: CPUParticles2D = $SlamDust
@onready var heavy_hitbox: Hitbox = $AttackPivot/HeavyHitbox
@onready var heavy_slash: Sprite2D = $AttackPivot/HeavySlash
@onready var heavy_charge: CPUParticles2D = $HeavyCharge
@onready var bow: BowHandler = $BowHandler
@onready var run_dust: CPUParticles2D = $RunDust
@onready var dash_trail: CPUParticles2D = $DashTrail
@onready var _sprite_base: Vector2 = sprite.position
var _afterimage_t := 0.0
@onready var _held: Node2D = get_node_or_null("AttackPivot/HeldWeapons")

var facing := 1
var is_dashing := false
var is_slamming := false
var air_jumps_left := 0
var attacking := false
var heavy_attacking := false
var combo_index := 0
var combo_queued := false
## Light-attack cooldown left after a combo (WeaponData.combo_cooldown). Presses meanwhile are buffered.
var attack_cooldown := 0.0
var _attack_buffered := false
## Dash strike: true while it runs; _dash_strike_used = this dash already tried (too early = wasted).
var dash_striking := false
var _dash_strike_used := false
var _post_dash := 0.0
## Weapon points down while slamming and shortly after landing (HeldWeapons reads it).
var slam_pose_active: bool:
	get:
		return is_slamming or _slam_pose_t > 0.0
var _slam_pose_t := 0.0
var knockback_time := 0.0
var input_locked := false
var dead := false

var _was_on_floor := true
var _cam_pos := Vector2.INF
var _shake := 0.0
var _swing_id := 0
var _time := 0.0
var _drop_timer := 0.0
var _heavy_cooldown := 0.0


func _ready() -> void:
	add_to_group("player")
	snap_camera.call_deferred()
	hitbox.source = self
	hitbox.hit_landed.connect(_on_hit_landed)
	slam_hitbox.source = self
	slam_hitbox.hit_landed.connect(_on_slam_hit_landed)
	slam_fall_hitbox.source = self
	slam_fall_hitbox.hit_landed.connect(_on_slam_fall_hit)
	heavy_hitbox.source = self
	heavy_hitbox.heavy = true
	hitbox.needs_line_of_sight = true # playtest 3: no hits through walls/floors
	heavy_hitbox.needs_line_of_sight = true
	heavy_hitbox.hit_landed.connect(_on_heavy_hit_landed)
	_own_attack_shape(hitbox)
	_own_attack_shape(heavy_hitbox)
	hurtbox.hurt.connect(_on_hurt)
	dash_timer.timeout.connect(_end_dash)
	slash.visible = false
	heavy_slash.visible = false


func _physics_process(delta: float) -> void:
	if dead:
		return
	_time += delta
	_heavy_cooldown = maxf(_heavy_cooldown - delta, 0.0)
	_slam_pose_t = maxf(_slam_pose_t - delta, 0.0)
	_post_dash = maxf(_post_dash - delta, 0.0)
	if attack_cooldown > 0.0:
		attack_cooldown = maxf(attack_cooldown - delta, 0.0)
		if attack_cooldown <= 0.0 and _attack_buffered and not attacking and not heavy_attacking:
			_attack_buffered = false
			if not input_locked and not is_dashing and not is_slamming:
				_request_attack()
	if _drop_timer > 0.0:
		_drop_timer -= delta
		if _drop_timer <= 0.0:
			set_collision_mask_value(8, true)
			if not is_slamming:
				set_collision_mask_value(7, true)
	var on_floor := is_on_floor()
	if on_floor:
		coyote_timer.start()
		air_jumps_left = int(GameState.get_stat("extra_jumps"))

	var stunned := status != null and status.is_stunned()
	var dir := 0.0 if input_locked or stunned else Input.get_axis("move_left", "move_right")
	if not input_locked and Input.is_action_just_pressed("jump"):
		jump_buffer_timer.start()

	_check_slam_input(on_floor)

	if is_slamming:
		velocity = Vector2(0.0, SLAM_SPEED)
	elif is_dashing:
		velocity = Vector2(facing * DASH_SPEED, 0.0)
	else:
		var g := GRAVITY
		if not is_on_floor() and absf(velocity.y) < APEX_WINDOW and Input.is_action_pressed("jump"):
			g *= APEX_GRAVITY_MULT
		velocity.y = minf(velocity.y + g * delta, MAX_FALL_SPEED)
		if knockback_time > 0.0:
			knockback_time -= delta
			velocity.x = move_toward(velocity.x, 0.0, 400.0 * delta)
		else:
			var speed := RUN_SPEED * GameState.get_stat("move_speed")
			if status:
				speed *= status.speed_multiplier()
			speed *= flask.speed_mult() if flask else 1.0
			if has_node("OffHandUser"):
				speed *= $OffHandUser.speed_mult()
			if attacking and on_floor:
				speed *= 0.3
			elif heavy_attacking and on_floor:
				speed *= 0.15
			if not on_floor:
				speed *= AIR_SPEED_MULT
			var accel := GROUND_ACCEL if on_floor else AIR_ACCEL
			if on_floor and ice_contacts > 0:
				accel *= ICE_MULT
			if dir != 0.0:
				velocity.x = move_toward(velocity.x, dir * speed, accel * delta)
				# Turning is always allowed, also mid-combo: the attack follows your direction keys.
				facing = 1 if dir > 0.0 else -1
			else:
				velocity.x = move_toward(velocity.x, 0.0, (GROUND_FRICTION * (ICE_MULT * 0.4 if ice_contacts > 0 else 1.0) if on_floor else AIR_ACCEL) * delta)
		_handle_jump()
		if Input.is_action_just_released("jump") and velocity.y < 0.0:
			velocity.y *= JUMP_CUT
		if not input_locked and Input.is_action_just_pressed("dash") and dash_cooldown_timer.is_stopped():
			_start_dash(dir)

	if not input_locked and not stunned and not is_slamming and not bow.is_active() \
			and (is_dashing or _post_dash > 0.0) and Input.is_action_just_pressed("attack"):
		_try_dash_strike()
	elif not input_locked and not stunned and not is_dashing and not is_slamming and not bow.is_active():
		if Input.is_action_just_pressed("heavy_attack"):
			_request_heavy()
		elif Input.is_action_just_pressed("attack") and not heavy_attacking:
			_request_attack()

	var fall_speed := velocity.y
	move_and_slide()
	if is_on_floor() and not on_floor and not is_slamming:
		Audio.sfx("land", global_position)
		if fall_speed > Balance.get_default().hard_land_speed: # juice: heavy landing
			shake(Balance.get_default().hard_land_shake)
			Effects.dust(global_position + Vector2(-6, 0))
			Effects.dust(global_position + Vector2(6, 0))
	if is_dashing:
		_afterimage_t -= delta
		if _afterimage_t <= 0.0 and Balance.get_default().afterimage_interval > 0.0:
			_afterimage_t = Balance.get_default().afterimage_interval
			Effects.afterimage(sprite, Color(0.45, 0.85, 1.0, 0.55))
	if is_on_floor() and is_slamming:
		_land_slam()
	_update_visuals(delta)


# ---------------------------------------------------------------- movement

func _handle_jump() -> void:
	if jump_buffer_timer.is_stopped():
		return
	if Input.is_action_pressed("move_down") and is_on_floor() and _standing_on_one_way():
		# Fall through: ignore platforms and ledges for a moment.
		set_collision_mask_value(7, false)
		set_collision_mask_value(8, false)
		_drop_timer = DROP_THROUGH_TIME
		jump_buffer_timer.stop()
		return
	if not coyote_timer.is_stopped():
		velocity.y = JUMP_VELOCITY
		coyote_timer.stop()
		jump_buffer_timer.stop()
		_squash(Vector2(0.75, 1.25))
		Effects.dust(global_position)
		Audio.sfx("jump", global_position)
	elif air_jumps_left > 0 and Input.is_action_just_pressed("jump"):
		air_jumps_left -= 1
		velocity.y = AIR_JUMP_VELOCITY
		jump_buffer_timer.stop()
		_squash(Vector2(0.8, 1.2))
		Effects.dust(global_position, Color(0.8, 0.9, 1.2))
		Audio.sfx("air_jump", global_position)


func _standing_on_one_way() -> bool:
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		if col.get_normal().y < -0.5:
			var layer := PhysicsServer2D.body_get_collision_layer(col.get_collider_rid())
			if layer & (PLATFORM_LAYER_BIT | LEDGE_LAYER_BIT):
				return true
	return false


func _start_dash(dir: float) -> void:
	if dir != 0.0:
		facing = 1 if dir > 0.0 else -1
	is_dashing = true
	_dash_strike_used = false
	dash_timer.start(DASH_TIME)
	dash_cooldown_timer.start(BASE_DASH_COOLDOWN * GameState.get_stat("dash_cooldown"))
	sprite.modulate = Color(0.6, 0.9, 1.5)
	dash_trail.emitting = true
	Audio.sfx("dash", global_position)


func _end_dash() -> void:
	if is_dashing:
		_post_dash = Balance.get_default().dash_strike_late
	is_dashing = false
	dash_trail.emitting = false
	velocity.x = facing * RUN_SPEED
	sprite.modulate = Color.WHITE


# ---------------------------------------------------------------- ground slam

## Tap "move_down" while falling -> slam straight down (through one-way platforms).
func _check_slam_input(on_floor: bool) -> void:
	if input_locked or on_floor or is_dashing or is_slamming:
		return
	if Input.is_action_just_pressed("move_down") and can_slam():
		_start_slam()


## Height based: you must be high enough above the ground below you.
func can_slam() -> bool:
	return height_above_ground() >= SLAM_MIN_HEIGHT


## Distance from your feet down to the next solid ground or ledge (INF if there is none).
func height_above_ground() -> float:
	var best := INF
	for x in [-4.0, 4.0]:
		var from := global_position + Vector2(x, -1)
		var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(0, 1000), SLAM_GROUND_MASK)
		var hit := get_world_2d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			best = minf(best, hit.position.y - global_position.y)
	return best


func _start_slam() -> void:
	is_slamming = true
	set_collision_mask_value(7, false) # fall through platforms, land on ledges or solid ground
	# Cancel any running swing.
	_swing_id += 1
	attacking = false
	combo_index = 0
	hitbox.set_active(false)
	slash.visible = false
	_cancel_heavy()
	_reset_aim()
	sprite.modulate = Color(1.5, 1.2, 0.7)
	_squash(Vector2(0.7, 1.3))
	# Hit everything we fall through.
	var fall_dmg := GameState.get_stat("damage") * SLAM_FALL_DAMAGE_MULT
	slam_fall_hitbox.is_crit = _roll_crit()
	if slam_fall_hitbox.is_crit:
		fall_dmg *= 2.0
	slam_fall_hitbox.damage = roundi(fall_dmg)
	slam_fall_hitbox.knockback = SLAM_FALL_KNOCKBACK
	slam_fall_hitbox.set_active(true)
	Audio.sfx("slam_start", global_position)


func _land_slam() -> void:
	is_slamming = false
	_slam_pose_t = 0.2
	slam_fall_hitbox.set_active(false)
	set_collision_mask_value(7, true)
	sprite.modulate = Color.WHITE
	var dmg := GameState.get_stat("damage") * SLAM_DAMAGE_MULT
	slam_hitbox.is_crit = _roll_crit()
	if slam_hitbox.is_crit:
		dmg *= 2.0
	slam_hitbox.damage = roundi(dmg)
	slam_hitbox.knockback = SLAM_KNOCKBACK
	slam_hitbox.set_active(true)
	slam_dust.restart()
	slam_landed.emit()
	Audio.sfx("slam_land", global_position)
	shake(6.0)
	_squash(Vector2(1.5, 0.6))
	await get_tree().create_timer(SLAM_ACTIVE_TIME, false).timeout
	slam_hitbox.set_active(false)


func _on_slam_hit_landed(_hurtbox: Hurtbox) -> void:
	GameState.on_player_dealt_damage(slam_hitbox.damage)
	Effects.impact_frame()
	GameState.hitstop(0.06)


func _on_slam_fall_hit(_hurtbox: Hurtbox) -> void:
	GameState.on_player_dealt_damage(slam_fall_hitbox.damage)
	shake(2.0)
	GameState.hitstop(0.03)


# ---------------------------------------------------------------- weapon data

## Shapes come from the scene (shared sub-resources): duplicate once so resizing is local.
func _own_attack_shape(hb: Hitbox) -> void:
	var cs := hb.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if cs != null and cs.shape != null:
		cs.shape = cs.shape.duplicate()


func _weapon() -> WeaponData:
	var w: WeaponData = GameState.main_hand
	if w == null or w.light_combo.is_empty() or w.heavy == null:
		w = ItemDB.weapon_by_id("rusty_sword")
	return w


func _combo_attack(i: int) -> AttackData:
	var w := _weapon()
	return w.light_combo[i % w.light_combo.size()]


## Resizes/moves the hitbox shape and copies the weapon's statuses (ids -> data/statuses/<id>.tres).
func _apply_attack_data(hb: Hitbox, a: AttackData, w: WeaponData) -> void:
	var cs := hb.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if cs != null:
		cs.position = a.hitbox_offset
		if cs.shape is RectangleShape2D:
			(cs.shape as RectangleShape2D).size = a.hitbox_size
	var list: Array = []
	for id in w.statuses + (a.statuses if randf() < a.status_chance else []):
		var path := "res://data/statuses/%s.tres" % id
		if ResourceLoader.exists(path):
			list.append(load(path))
	hb.statuses = list


# ---------------------------------------------------------------- attacking

func _request_attack() -> void:
	if attacking:
		combo_queued = true
	elif attack_cooldown > 0.0:
		_attack_buffered = true
	else:
		combo_index = 0
		_swing()


func _swing() -> void:
	attacking = true
	combo_queued = false
	_swing_id += 1
	var my_id := _swing_id
	var w := _weapon()
	var atk := _combo_attack(combo_index)
	var spd := GameState.get_stat("attack_speed") * w.attack_speed_mult
	var dir := Input.get_axis("move_left", "move_right")
	if dir != 0.0 and not input_locked:
		facing = 1 if dir > 0.0 else -1
	attack_pivot.scale.x = facing

	await get_tree().create_timer(atk.windup / spd, false).timeout
	if dead or my_id != _swing_id:
		return
	_apply_aim_assist(dir)
	_apply_attack_data(hitbox, atk, w)
	if atk.lunge != 0.0 and is_on_floor() and knockback_time <= 0.0:
		velocity.x = facing * atk.lunge
	var dmg: float = GameState.get_stat("damage") * atk.damage_mult
	hitbox.is_crit = _roll_crit(atk.crit_bonus)
	if hitbox.is_crit:
		dmg *= 2.0
	hitbox.damage = roundi(dmg)
	hitbox.knockback = atk.knockback
	hitbox.set_active(true)
	Audio.sfx("swing", global_position)
	_set_slash_look(slash, w.get_motion(), combo_index == 1, 1.3 if combo_index == 2 else 1.0)
	slash.visible = true

	await get_tree().create_timer(atk.active / spd, false).timeout
	hitbox.set_active(false)
	slash.visible = false
	_reset_aim()
	if dead or my_id != _swing_id:
		return

	await get_tree().create_timer(atk.recovery / spd, false).timeout
	if dead or my_id != _swing_id:
		return
	if combo_queued and combo_index < w.light_combo.size() - 1:
		combo_index += 1
		_swing()
	else:
		# Combo finished (full cooldown) or dropped early (half): no endless chaining by mashing.
		var full := combo_index >= w.light_combo.size() - 1
		attack_cooldown = w.combo_cooldown * (1.0 if full else 0.5) / spd
		_attack_buffered = combo_queued
		combo_queued = false
		combo_index = 0
		attacking = false


## Slash effect per weapon motion: arc for swings/smashes, a straight streak for thrusts.
func _set_slash_look(spr: Sprite2D, motion: WeaponData.Motion, upward: bool, size: float) -> void:
	var thrust := motion == WeaponData.Motion.THRUST
	spr.texture = THRUST_TEX if thrust else SLASH_TEX
	spr.flip_v = upward and not thrust
	spr.scale = Vector2(size * (1.3 if thrust else 1.0), size)
	if motion == WeaponData.Motion.SMASH:
		spr.flip_v = false # overhead chop always comes down


# ---------------------------------------------------------------- dash strike

## Attack pressed during a dash. Only counts in the timing window (late in the dash or right after
## it); pressing too early wastes this dash's strike, so mashing doesn't work.
func _try_dash_strike() -> void:
	if _dash_strike_used or dash_striking or heavy_attacking:
		return
	_dash_strike_used = true
	var b := Balance.get_default()
	if is_dashing:
		var elapsed := DASH_TIME - dash_timer.time_left
		if elapsed < DASH_TIME * b.dash_strike_window_start:
			return # too early
	_dash_strike()


func dash_attack_for(w: WeaponData) -> AttackData:
	if w.get("dash_attack") != null:
		return w.dash_attack
	return DASH_ATTACKS.get(w.get_motion(), DASH_ATTACKS[WeaponData.Motion.SWING])


func _dash_strike() -> void:
	if is_dashing:
		dash_timer.stop()
		_end_dash()
	_post_dash = 0.0
	_swing_id += 1
	var my_id := _swing_id
	combo_queued = false
	combo_index = 0
	attacking = true
	dash_striking = true
	var w := _weapon()
	var motion := w.get_motion()
	var atk := dash_attack_for(w)
	var smash := motion == WeaponData.Motion.SMASH
	var hb: Hitbox = heavy_hitbox if smash else hitbox
	var fx: Sprite2D = heavy_slash if smash else slash
	var spd := GameState.get_stat("attack_speed") * w.attack_speed_mult
	attack_pivot.scale.x = facing
	velocity.x = facing * maxf(absf(velocity.x), atk.lunge)
	if smash and is_on_floor():
		velocity.y = -160.0 # small hop into the overhead smash
	sprite.modulate = Color(1.4, 1.2, 0.9)
	await get_tree().create_timer(atk.windup / spd, false).timeout
	if dead or my_id != _swing_id:
		dash_striking = false
		return
	_apply_attack_data(hb, atk, w)
	var dmg: float = GameState.get_stat("damage") * atk.damage_mult
	hb.is_crit = _roll_crit(atk.crit_bonus)
	if hb.is_crit:
		dmg *= 2.0
	hb.damage = roundi(dmg)
	hb.knockback = atk.knockback
	hb.set_active(true)
	Audio.sfx("heavy_swing", global_position)
	_set_slash_look(fx, motion, false, 1.6)
	fx.visible = true
	velocity.x = facing * atk.lunge
	await get_tree().create_timer(atk.active / spd, false).timeout
	hb.set_active(false)
	fx.visible = false
	sprite.modulate = Color.WHITE
	if smash:
		fx.texture = SLASH_TEX
		fx.scale = Vector2(1.8, 1.6)
	if dead or my_id != _swing_id:
		dash_striking = false
		return
	await get_tree().create_timer(atk.recovery / spd, false).timeout
	dash_striking = false
	if my_id == _swing_id:
		attacking = false
		attack_cooldown = w.combo_cooldown * 0.5 / spd


## Playtest 3: aim assist ignores enemies behind walls, floors, platforms or ledges.
func _sight_blocked(from: Vector2, to: Vector2) -> bool:
	var q := PhysicsRayQueryParameters2D.create(from, to, hitbox.sight_mask)
	return not get_world_2d().direct_space_state.intersect_ray(q).is_empty()


## Shifts (and tilts) the swing up or down toward the closest enemy in front of you, so enemies
## slightly above you (on a step, a platform, flying) still get hit. Only nudges: enemies far
## above/below are ignored.
func _apply_aim_assist(dir: float, swing_sprite: Sprite2D = null) -> void:
	if swing_sprite == null:
		swing_sprite = slash
	var chest := global_position + Vector2(0, -10)
	var best: Enemy = null
	var best_d := Vector2.ZERO
	var best_score := INF
	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as Enemy
		if e == null or e.dead:
			continue
		var d := e.global_position + Vector2(0, -10 if e.uses_gravity else 0) - chest
		if d.y < -AIM_ASSIST_UP or d.y > AIM_ASSIST_DOWN or absf(d.x) > AIM_ASSIST_RANGE_X:
			continue
		var in_front := signf(d.x) == facing or absf(d.x) < 4.0
		if not in_front:
			# Turn around only for very close enemies, and never against the direction you're holding.
			if dir != 0.0 or absf(d.x) > AIM_TURN_RANGE:
				continue
		var score := d.length() + (0.0 if in_front else 24.0)
		if score < best_score and not _sight_blocked(chest, chest + d):
			best_score = score
			best = e
			best_d = d
	if best == null:
		return
	if signf(best_d.x) != facing and absf(best_d.x) >= 4.0:
		facing = 1 if best_d.x > 0.0 else -1
		attack_pivot.scale.x = facing
	attack_pivot.position.y = roundf(clampf(best_d.y, -AIM_MAX_UP, AIM_MAX_DOWN)) # whole px: crisp weapon art
	swing_sprite.rotation = clampf(atan2(best_d.y, maxf(absf(best_d.x), 12.0)), -0.7, 0.4)


func _reset_aim() -> void:
	attack_pivot.position.y = 0.0
	slash.rotation = 0.0
	heavy_slash.rotation = 0.0


# ---------------------------------------------------------------- heavy attack

func _request_heavy() -> void:
	if heavy_attacking or _heavy_cooldown > 0.0:
		return
	_heavy_swing()


func _heavy_swing() -> void:
	# Cancels a running light combo.
	_swing_id += 1
	var my_id := _swing_id
	attacking = false
	combo_queued = false
	combo_index = 0
	hitbox.set_active(false)
	slash.visible = false
	_reset_aim()
	heavy_attacking = true
	var w := _weapon()
	var atk := w.heavy
	var spd := GameState.get_stat("attack_speed") * w.attack_speed_mult
	var dir := Input.get_axis("move_left", "move_right")
	if dir != 0.0 and not input_locked:
		facing = 1 if dir > 0.0 else -1
	attack_pivot.scale.x = facing
	heavy_charge.emitting = true
	Audio.sfx("heavy_charge", global_position)
	sprite.modulate = Color(1.5, 1.15, 0.8)

	await get_tree().create_timer(atk.windup / spd, false).timeout
	heavy_charge.emitting = false
	if dead or my_id != _swing_id:
		return
	sprite.modulate = Color.WHITE
	_apply_aim_assist(dir, heavy_slash)
	var dmg := GameState.get_stat("damage") * atk.damage_mult * GameState.get_stat("heavy_damage")
	heavy_hitbox.is_crit = _roll_crit(atk.crit_bonus)
	if heavy_hitbox.is_crit:
		dmg *= 2.0
	heavy_hitbox.damage = roundi(dmg)
	heavy_hitbox.knockback = atk.knockback
	_apply_attack_data(heavy_hitbox, atk, w)
	heavy_hitbox.set_active(true)
	Audio.sfx("heavy_swing", global_position)
	var thrust_heavy := w.get_motion() == WeaponData.Motion.THRUST
	heavy_slash.texture = THRUST_TEX if thrust_heavy else SLASH_TEX
	heavy_slash.scale = Vector2(2.2, 1.4) if thrust_heavy else Vector2(1.8, 1.6)
	heavy_slash.visible = true
	if atk.spawn_scene != null:
		var fx := atk.spawn_scene.instantiate() as Node2D
		fx.position = get_parent().to_local(heavy_hitbox.global_position + Vector2(atk.hitbox_offset.x * facing, 0))
		get_parent().add_child(fx)
		fx.call("setup", self, heavy_hitbox.damage, heavy_hitbox.statuses)
	if is_on_floor() and knockback_time <= 0.0:
		velocity.x = facing * atk.lunge
	_squash(Vector2(1.3, 0.8))
	shake(1.5)

	await get_tree().create_timer(atk.active / spd, false).timeout
	heavy_hitbox.set_active(false)
	heavy_slash.visible = false
	_reset_aim()
	if dead or my_id != _swing_id:
		return

	await get_tree().create_timer(atk.recovery / spd, false).timeout
	if my_id != _swing_id:
		return
	heavy_attacking = false
	_heavy_cooldown = HEAVY_COOLDOWN


## Stops a heavy attack in any phase (slam, death, teleport).
func _cancel_heavy() -> void:
	if heavy_attacking and heavy_charge.emitting:
		sprite.modulate = Color.WHITE
	heavy_attacking = false
	heavy_charge.emitting = false
	heavy_hitbox.set_active(false)
	heavy_slash.visible = false


func _on_heavy_hit_landed(_hurtbox: Hurtbox) -> void:
	GameState.on_player_dealt_damage(heavy_hitbox.damage)
	GameState.set_mp(GameState.mp + Balance.get_default().mp_on_hit)
	shake(4.0 * (1.0 if not heavy_hitbox.is_crit else Balance.get_default().crit_shake_mult))
	Effects.impact_frame()
	GameState.hitstop(0.07 if not heavy_hitbox.is_crit else 0.1)


func _on_hit_landed(_hurtbox: Hurtbox) -> void:
	GameState.on_player_dealt_damage(hitbox.damage)
	GameState.set_mp(GameState.mp + Balance.get_default().mp_on_hit)
	shake(1.5 * (1.0 if not hitbox.is_crit else 2.0 * Balance.get_default().crit_shake_mult))
	if hitbox.is_crit:
		Effects.impact_frame()
	GameState.hitstop(0.03 if not hitbox.is_crit else 0.06)


## Set by a shield parry: the next melee hit crits.
var next_hit_crit := false


func _roll_crit(bonus := 0.0) -> bool:
	if next_hit_crit:
		next_hit_crit = false
		return true
	return randf() < GameState.get_stat("crit_chance") + bonus


# ---------------------------------------------------------------- getting hurt

func _on_hurt(info: DamageInfo) -> void:
	if dead:
		return
	var incoming := info.amount
	if has_node("OffHandUser"):
		info = $OffHandUser.modify_incoming_damage(info)
	if info.amount <= 0:
		if incoming > 0:
			GameState.heal_player(roundi(GameState.get_stat("parry_heal")))  # K5
		return  # parried
	for b in get_tree().get_nodes_in_group("player_barrier"):  # K3 Relic Barrier
		info.amount = b.absorb(info.amount)
	if info.amount <= 0:
		return
	if status:
		status.apply_all(info.statuses)
	var armor := GameState.get_stat("armor")
	var dmg := maxi(1, roundi(info.amount * (1.0 - armor)))
	GameState.damage_player(dmg)
	Audio.sfx("hurt", global_position)
	GameState.spawn_damage_number(global_position + Vector2(0, -24), dmg, Color(1, 0.3, 0.3))
	Effects.spawn(Effects.PLAYER_HURT, global_position + Vector2(0, -10))
	var dir := signf(global_position.x - info.origin.x)
	if dir == 0.0:
		dir = 1.0
	velocity = Vector2(dir * maxf(info.knockback, 120.0), -140.0)
	knockback_time = KNOCKBACK_TIME
	invincible_timer.start(HURT_INVINCIBILITY)
	shake(5.0)
	Effects.screen_flash(Color(1, 0.15, 0.1), 0.7) # juice
	if dmg >= Balance.get_default().impact_frame_hurt_min or (is_instance_valid(info.source) and info.source is BossEnemy):
		Effects.impact_frame()
	if GameState.hp <= 0:
		_die()


## Damage over time (StatusComponent): no knockback or i-frames.
func apply_status_damage(amount: int, tint: Color) -> void:
	if dead:
		return
	GameState.damage_player(amount)
	GameState.spawn_damage_number(global_position + Vector2(0, -24), amount, tint)
	if GameState.hp <= 0:
		_die()


func _die() -> void:
	dead = true
	hitbox.set_active(false)
	slam_fall_hitbox.set_active(false)
	slash.visible = false
	_cancel_heavy()
	dash_trail.emitting = false
	run_dust.emitting = false
	hurtbox.invincible = true
	velocity = Vector2.ZERO
	var tw := create_tween()
	tw.tween_property(sprite, "modulate", Color(1, 0.2, 0.2, 0.0), 0.8)
	Audio.sfx("player_death", global_position)
	died.emit()


# ---------------------------------------------------------------- helpers

## Called by the Run when a new level (region) starts. The only time the player is teleported.
func teleport(pos: Vector2, bounds: Rect2) -> void:
	global_position = pos
	velocity = Vector2.ZERO
	is_dashing = false
	is_slamming = false
	slam_fall_hitbox.set_active(false)
	_cancel_heavy()
	dash_trail.emitting = false
	_drop_timer = 0.0
	set_collision_mask_value(7, true)
	set_collision_mask_value(8, true)
	sprite.modulate = Color.WHITE
	camera.limit_left = int(bounds.position.x)
	camera.limit_top = int(bounds.position.y)
	camera.limit_right = int(bounds.end.x)
	camera.limit_bottom = int(bounds.end.y)
	snap_camera()
	camera.reset_smoothing()


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount * SettingsMenu.shake_scale() * Balance.get_default().shake_scale)


## Crisp pixel art: the body moves in sub-pixels, but its sprite (and the held weapons) are drawn on
## whole game pixels. Otherwise texels shimmer/blur while moving (canvas_items stretch renders at
## full resolution). Hitboxes are not touched.
func _snap_visuals() -> void:
	var frac := global_position.round() - global_position
	sprite.position = _sprite_base + frac
	if _held:
		_held.position = Vector2(frac.x * attack_pivot.scale.x, frac.y)


func _follow_camera(delta: float) -> void:
	var target := global_position + CAMERA_OFFSET
	if _cam_pos == Vector2.INF or _cam_pos.distance_to(target) > 400.0:
		_cam_pos = target # first frame / teleport: no long glide
	else:
		_cam_pos = _cam_pos.lerp(target, 1.0 - exp(-CAMERA_SMOOTH * delta))
		if _cam_pos.distance_to(target) < 0.5:
			_cam_pos = target
	camera.global_position = _cam_pos.round()


## Jumps the camera onto the player (room change, respawn).
func snap_camera() -> void:
	_cam_pos = Vector2.INF
	_follow_camera(0.0)


func _squash(s: Vector2) -> void:
	if not Balance.get_default().player_squash:
		return
	sprite.scale = s
	create_tween().tween_property(sprite, "scale", Vector2.ONE, 0.15)


func _update_visuals(delta: float) -> void:
	sprite.flip_h = facing < 0
	attack_pivot.scale.x = facing
	_snap_visuals()
	_follow_camera(delta)
	hurtbox.invincible = is_dashing or is_slamming or not invincible_timer.is_stopped()
	if not invincible_timer.is_stopped():
		sprite.visible = fmod(invincible_timer.time_left, 0.12) > 0.05
	else:
		sprite.visible = true
	var on_floor := is_on_floor()
	if on_floor and not _was_on_floor:
		_squash(Vector2(1.25, 0.8))
		Effects.dust(global_position)
	_was_on_floor = on_floor
	run_dust.emitting = on_floor and not is_dashing and absf(velocity.x) > RUN_DUST_SPEED
	# Dust comes from behind the trailing foot (not the middle of the body) and flies backwards.
	run_dust.position = Vector2(-facing * 5.0, -1.0)
	run_dust.direction = Vector2(-facing, -0.6)
	if _shake > 0.0:
		camera.offset = Vector2(randf_range(-_shake, _shake), randf_range(-_shake, _shake))
		_shake = move_toward(_shake, 0.0, 30.0 * delta)
	else:
		camera.offset = Vector2.ZERO
