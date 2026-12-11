class_name HeldWeapons
extends Node2D
## S1: draws the equipped main-hand and off-hand weapon in the player's hands. Child of Player/AttackPivot,
## so it flips with facing (AttackPivot.scale.x). Melee main hands swing while the player attacks.
## Art: <held_dir><weapon id>.png (32x32, grip at pixel (16,24), weapon pointing up). Missing file =
## fallback texture of the weapon type. Regenerate placeholders: tools/make_held_weapons.tscn.
## Off-hands that draw their own sprite (hand crossbow, a blocking shield) hide the held one meanwhile.

@export var held_dir := "res://assets/sprites/weapons_held/"
@export var fallback_one_handed: Texture2D
@export var fallback_two_handed: Texture2D
@export var fallback_ranged: Texture2D
@export var fallback_off_hand: Texture2D
@export_group("Rotation (radians, 0 = pointing up, + = forward)")
@export var idle_rotation := 0.55
@export var raise_rotation := -1.3
@export var swing_end_rotation := 1.9
@export var heavy_raise_rotation := -2.3
@export var heavy_end_rotation := 2.2
@export var swing_time := 0.08
@export var follow_speed := 25.0

var _cache := {}
var _main_data: WeaponData
var _off_data: WeaponData
var _off_node: Node
var _off_sprites: Array[CanvasItem] = []
var _swinging := false
var _swing_t := 0.0
var _from := 0.0
var _to := 0.0
var _swung := false
var _was_active := false

@onready var main_sprite: Sprite2D = $MainHand
@onready var off_sprite: Sprite2D = $OffHand
@onready var _player: Player = get_parent().get_parent() as Player


func _ready() -> void:
	main_sprite.rotation = idle_rotation


func _process(delta: float) -> void:
	if GameState.main_hand != _main_data or GameState.off_hand != _off_data:
		refresh()
	var shown := _player == null or (_player.sprite.visible and not _player.dead)
	main_sprite.visible = shown and main_sprite.texture != null
	off_sprite.visible = shown and off_sprite.texture != null and not _offhand_draws_self()
	if _player == null or _main_data == null:
		return
	if is_melee(_main_data):
		_animate_swing(delta)
	else:
		main_sprite.rotation = 0.0


## Re-reads the equipped weapons (called automatically on change).
func refresh() -> void:
	_main_data = GameState.main_hand
	_off_data = GameState.off_hand
	main_sprite.texture = texture_for(_main_data)
	off_sprite.texture = texture_for(_off_data)
	main_sprite.rotation = idle_rotation if is_melee(_main_data) else 0.0
	_swinging = false
	_swung = false


static func is_melee(w: WeaponData) -> bool:
	return w != null and (w.type == WeaponData.Type.ONE_HANDED or w.type == WeaponData.Type.TWO_HANDED)


## In-hand texture of a weapon: its own file by id, else the type fallback. Independent of WeaponData.icon.
func texture_for(w: WeaponData) -> Texture2D:
	if w == null:
		return null
	if _cache.has(w.id):
		return _cache[w.id]
	var path := held_dir + w.id + ".png"
	var tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	if tex == null:
		match w.type:
			WeaponData.Type.TWO_HANDED: tex = fallback_two_handed
			WeaponData.Type.RANGED: tex = fallback_ranged
			WeaponData.Type.OFF_HAND: tex = fallback_off_hand
			_: tex = fallback_one_handed
	_cache[w.id] = tex
	return tex


func _animate_swing(delta: float) -> void:
	var heavy_active: bool = _player.heavy_slash.visible
	var active: bool = _player.slash.visible or heavy_active
	if active and not _was_active:
		var upward: bool = not heavy_active and _player.slash.flip_v
		if heavy_active:
			_from = heavy_raise_rotation
			_to = heavy_end_rotation
		elif upward:
			_from = swing_end_rotation
			_to = raise_rotation
		else:
			_from = raise_rotation
			_to = swing_end_rotation
		_swinging = true
		_swung = true
		_swing_t = 0.0
	_was_active = active
	if _swinging:
		_swing_t += delta
		var k := clampf(_swing_t / maxf(swing_time, 0.001), 0.0, 1.0)
		main_sprite.rotation = lerpf(_from, _to, ease(k, 0.5))
		if k >= 1.0:
			_swinging = false
		return
	var target := idle_rotation
	if _player.heavy_attacking:
		target = _to if _swung else heavy_raise_rotation
	elif _player.attacking:
		target = _to if _swung else raise_rotation
	else:
		_swung = false
	main_sprite.rotation = lerpf(main_sprite.rotation, target, 1.0 - exp(-follow_speed * delta))


## True while the equipped off-hand scene shows a sprite of its own (e.g. hand crossbow, shield while blocking).
func _offhand_draws_self() -> bool:
	var user := _player.get_node_or_null("OffHandUser") if _player else null
	var cur: Node = user.get("current") if user else null
	if cur != _off_node:
		_off_node = cur
		_off_sprites.clear()
		if cur:
			for c in cur.find_children("*", "Sprite2D", true, false):
				_off_sprites.append(c as CanvasItem)
	for s in _off_sprites:
		if is_instance_valid(s) and s.is_visible_in_tree():
			return true
	return false
