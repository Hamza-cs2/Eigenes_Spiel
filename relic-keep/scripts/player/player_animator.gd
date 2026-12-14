class_name PlayerAnimator
extends Node
## G1: plays the player's AnimatedSprite2D animations from the player's EXISTING state.
## Read-only: never changes movement, combat, modulate, visible, scale or flip_h (the player keeps doing
## hurt/dash/heavy tints, i-frame blink, squash and facing flip on the same sprite).
## Child "Animator" of Player; the sprite is `sprite_path` (default ../Sprite).
##
## Animations (docs/ASSETS.md "G1"): idle, run, jump, fall, land, dash, attack_1..3, heavy_windup, heavy,
## slam, block, parry, drink, hurt, death.
## State -> animation (priority top to bottom):
##   dead                                   -> death
##   knockback after a hit                  -> hurt
##   flask.drinking                         -> drink
##   is_slamming                            -> slam
##   is_dashing                             -> dash
##   heavy_attacking (charge particles on)  -> heavy_windup, else heavy
##   attacking                              -> attack_<combo_index + 1> (restarts every swing)
##   off-hand: shield parry window / parry dagger busy -> parry; shield held -> block
##   in the air                             -> jump (rising) / fall
##   just landed (land plays to its end unless you run) -> land
##   |velocity.x| > run_threshold           -> run
##   else                                   -> idle

@export var sprite_path := NodePath("../Sprite")
## Minimum horizontal speed (px/s) that counts as running.
@export var run_threshold := 20.0
## Rising faster than this (velocity.y < -jump_threshold) = jump, else fall.
@export var jump_threshold := 10.0

var current: StringName = &"idle"

var _player: Player
var _sprite: AnimatedSprite2D
var _was_on_floor := true
var _landing := false
var _last_swing := -1


func _ready() -> void:
	_player = get_parent() as Player
	_sprite = get_node_or_null(sprite_path) as AnimatedSprite2D
	if _sprite:
		_sprite.animation_finished.connect(_on_animation_finished)
		_play(&"idle", true)


func _process(_delta: float) -> void:
	if _player == null or _sprite == null:
		return
	var on_floor := _player.is_on_floor()
	if on_floor and not _was_on_floor:
		_landing = true
	elif not on_floor:
		_landing = false
	_was_on_floor = on_floor
	var anim := pick_animation()
	var restart := false
	if anim.begins_with("attack_") or anim == &"heavy_windup" or anim == &"thrust" or (anim == &"heavy" and _player.dash_striking):
		var swing: int = _player.get("_swing_id")
		restart = swing != _last_swing
		_last_swing = swing
	_play(anim, restart)


## The animation the current player state asks for (no side effects except ending a landing).
func pick_animation() -> StringName:
	var p := _player
	if p.dead:
		return &"death"
	if p.knockback_time > 0.0:
		return &"hurt"
	if p.flask != null and p.flask.drinking:
		return &"drink"
	if p.is_slamming:
		return &"slam"
	if p.is_dashing:
		return &"dash"
	if p.heavy_attacking:
		return &"heavy_windup" if p.heavy_charge.emitting else &"heavy"
	if p.attacking:
		var thrust: bool = p._weapon().get_motion() == WeaponData.Motion.THRUST
		if p.dash_striking:
			return &"thrust" if thrust else &"heavy"
		if thrust:
			return &"thrust"
		return StringName("attack_%d" % (clampi(p.combo_index, 0, 2) + 1))
	var off := _offhand_anim()
	if off != &"":
		return off
	if not p.is_on_floor():
		return &"jump" if p.velocity.y < -jump_threshold else &"fall"
	var moving := absf(p.velocity.x) > run_threshold
	if _landing and not moving:
		return &"land"
	_landing = false
	return &"run" if moving else &"idle"


func _offhand_anim() -> StringName:
	var user := _player.get_node_or_null("OffHandUser")
	var cur: Node = user.get("current") if user else null
	if cur == null:
		return &""
	if cur.has_method("is_parrying") and cur.call("is_parrying"):
		return &"parry"
	if cur.get("held") == true:
		return &"block"
	if cur is ParryDagger and cur.call("is_busy"):
		return &"parry"
	return &""


func _play(anim: StringName, restart := false) -> void:
	if not _sprite.sprite_frames or not _sprite.sprite_frames.has_animation(anim):
		return
	if anim != current or restart or not _sprite.is_playing() and _sprite.sprite_frames.get_animation_loop(anim):
		current = anim
		_sprite.play(anim)
		if restart:
			_sprite.frame = 0
			_sprite.frame_progress = 0.0


func _on_animation_finished() -> void:
	if current == &"land":
		_landing = false
