class_name EnemyAnimator
extends Node
## G2: plays the parent's AnimatedSprite2D animations from the parent's EXISTING state.
## Read-only: never changes AI, hitboxes, tweens or modulate (hurt flash / telegraph glow keep working).
## Put it as child "Animator" of an enemy, boss or NPC; the sprite is `sprite_path` (default ../Sprite).
##
## Animations (see docs/ASSETS.md "G2"): idle, walk (flyers: fly), telegraph, attack, hurt, death; NPCs: idle, talk.
## State -> animation (priority top to bottom):
##   dead / dying / collapsed                       -> death
##   busy (attacking / shooting / busy / state != 0 / _swoop_left > 0):
##       before the strike                          -> telegraph
##       strike (attack Hitbox active, Slash visible, `windup` elapsed, glow tint ended,
##              sentry state FIRING, flyer swoop)   -> attack
##   hit in the last `hurt_time` s                  -> hurt
##   ranged shot / bomb just released               -> attack (for `attack_hold` s)
##   NPC talking (dialog open, bark/speech shown)   -> talk
##   moving                                         -> walk / fly
##   else                                           -> idle

const BUSY_FLAGS: Array[StringName] = [&"attacking", &"shooting", &"busy"]
const DEATH_FLAGS: Array[StringName] = [&"dead", &"dying", &"collapsed"]

@export var sprite_path := NodePath("../Sprite")
## How long the hurt animation shows after a hit.
@export var hurt_time := 0.22
## How long "attack" shows after a ranged shot / thrown bomb (busy ended without a visible strike).
@export var attack_hold := 0.25
## Busy without any visible tell for this long counts as the strike.
@export var telegraph_max := 0.6
## Minimum speed (px/s) that counts as walking.
@export var walk_threshold := 8.0

var current: StringName = &"idle"

var _body: Node
var _sprite: AnimatedSprite2D
var _hitboxes: Array[Hitbox] = []
var _hurt_t := 0.0
var _attack_t := 0.0
var _busy_t := 0.0
var _was_busy := false
var _struck := false
var _saw_tint := false
var _base_self := Color.WHITE
var _last_timer := -1.0


func _ready() -> void:
	_body = get_parent()
	_sprite = get_node_or_null(sprite_path) as AnimatedSprite2D
	var hb := _body.get_node_or_null("Hurtbox")
	if hb and hb.has_signal("hurt"):
		hb.connect("hurt", _on_hurt)
	for n in _body.find_children("*", "Hitbox", true, false):
		var h := n as Hitbox
		if h and not h.start_active: # always-on contact damage is not an "attack"
			_hitboxes.append(h)
	if _sprite and _sprite.sprite_frames and _sprite.sprite_frames.has_animation(&"idle"):
		_sprite.play(&"idle")


func _physics_process(delta: float) -> void:
	if _sprite == null or _sprite.sprite_frames == null:
		return
	var next := pick(delta)
	if not _sprite.sprite_frames.has_animation(next):
		next = &"idle"
	if next != current or _sprite.animation != next:
		current = next
		_sprite.play(next)


## Works out the animation for this frame (also used by tests).
func pick(delta: float) -> StringName:
	_hurt_t = maxf(_hurt_t - delta, 0.0)
	_attack_t = maxf(_attack_t - delta, 0.0)
	for f in DEATH_FLAGS:
		if _body.get(f) == true:
			return &"death"
	var busy := is_busy()
	if busy and not _was_busy:
		_busy_t = 0.0
		_struck = false
		_saw_tint = false
		_base_self = _sprite.self_modulate
	_busy_t += delta
	var timer: Variant = _body.get("attack_timer")
	var shot_started := false
	if timer is float:
		shot_started = _last_timer >= 0.0 and timer > _last_timer + 0.05
		_last_timer = timer
	if _was_busy and not busy and not _struck and _hurt_t <= 0.0:
		_attack_t = attack_hold # ranged: windup ended -> the shot leaves now
	_was_busy = busy
	if busy:
		return &"attack" if _is_striking() else &"telegraph"
	if _hurt_t > 0.0:
		return &"hurt"
	if shot_started:
		_attack_t = attack_hold # sapper bomb etc.: no busy flag, just a cooldown restart
	if _attack_t > 0.0:
		return &"attack"
	if _is_talking():
		return &"talk"
	var vel: Variant = _body.get("velocity")
	if vel is Vector2:
		var flying: bool = _body.get("uses_gravity") == false
		var speed: float = (vel as Vector2).length() if flying else absf((vel as Vector2).x)
		if speed > walk_threshold:
			return &"fly" if _sprite.sprite_frames.has_animation(&"fly") else &"walk"
	return &"idle"


func is_busy() -> bool:
	for f in BUSY_FLAGS:
		if _body.get(f) == true:
			return true
	var st: Variant = _body.get("state")
	if st is int and st != 0:
		return true
	var swoop: Variant = _body.get("_swoop_left")
	return swoop is float and swoop > 0.0


func _is_striking() -> bool:
	if _struck:
		return true
	var st: Variant = _body.get("state")
	if st is int:
		_struck = st >= 2 # ClockworkSentry: 1 TELEGRAPH, 2 FIRING
		return _struck
	var swoop: Variant = _body.get("_swoop_left")
	if swoop is float and swoop > 0.0:
		_struck = true
		return true
	for h in _hitboxes:
		if is_instance_valid(h) and h.active:
			_struck = true
	var slash := _body.get_node_or_null("AttackPivot/Slash") as CanvasItem
	if slash and slash.visible:
		_struck = true
	var windup: Variant = _body.get("windup")
	if windup is float and _busy_t >= windup:
		_struck = true
	var tinted := _is_tinted()
	if tinted:
		_saw_tint = true
	elif _saw_tint:
		_struck = true # glow tween ended = the blow comes out
	if not _saw_tint and _busy_t >= telegraph_max:
		_struck = true
	return _struck


## Telegraph glow: self_modulate changed since the attack began, or a coloured (non-grey) modulate.
func _is_tinted() -> bool:
	var m := _sprite.modulate
	var coloured := absf(m.r - m.g) > 0.05 or absf(m.g - m.b) > 0.05
	return coloured or not _sprite.self_modulate.is_equal_approx(_base_self)


func _is_talking() -> bool:
	if _body.has_method("_is_talking") and _body.call("_is_talking"):
		return true
	for n in [&"speech", &"bark_label"]:
		var l: Variant = _body.get(n)
		if l is CanvasItem and (l as CanvasItem).visible:
			return true
	return false


func _on_hurt(_info: Variant) -> void:
	_hurt_t = hurt_time
	_attack_t = 0.0
