class_name Shield
extends OffHand
## Shield off-hand. Hold = front block. First `parry_window` s of a block = parry.
## RARE shields use the rare_* numbers (see GameState.off_hand.rarity).

const PARRY_FX := preload("res://scenes/effects/parry_flash.tscn")

@export_group("Block")
@export var front_mult := 0.3
@export var held_speed_mult := 0.6
@export_group("Parry")
@export var parry_window := 0.15
@export var stun_seconds := 1.5
@export var reflect_damage_mult := 1.5
@export_group("Rare overrides")
@export var rare_front_mult := 0.2
@export var rare_held_speed_mult := 0.75
@export var rare_parry_window := 0.2
@export var rare_stun_seconds := 2.0

var held := false
var parry_left := 0.0
var _rare := false

@onready var reflect_area: Area2D = $ReflectArea
## S1: the shield sprite only shows while blocking; otherwise the player's HeldWeapons draws it.
@onready var _block_sprite: CanvasItem = get_node_or_null("ReflectArea/Sprite2D")


func _ready() -> void:
	if _block_sprite:
		_block_sprite.visible = false


func on_press(player: Node2D) -> void:
	held = true
	if _block_sprite:
		_block_sprite.visible = true
	_rare = GameState.off_hand != null and GameState.off_hand.rarity >= ItemData.Rarity.RARE
	parry_left = rare_parry_window if _rare else parry_window
	_place(player)


func on_release(_player: Node2D) -> void:
	held = false
	parry_left = 0.0
	if _block_sprite:
		_block_sprite.visible = false


func on_hold(player: Node2D, delta: float) -> void:
	_place(player)
	if parry_left > 0.0:
		parry_left = maxf(parry_left - delta, 0.0)
		_reflect_projectiles(player)


func is_parrying() -> bool:
	return held and parry_left > 0.0


func speed_mult() -> float:
	if not held:
		return 1.0
	return rare_held_speed_mult if _rare else held_speed_mult


func modify_incoming_damage(info: DamageInfo) -> DamageInfo:
	if not held:
		return info
	var player := get_parent().get_parent() as Node2D
	if not _from_front(player, info):
		return info
	if is_parrying():
		info.amount = 0
		info.statuses = []
		_on_parry(player, info)
		return info
	var block := 1.0 - GameState.get_stat("block_power")  # K5
	info.amount = maxi(1, roundi(info.amount * (rare_front_mult if _rare else front_mult) * block))
	Audio.sfx("block", player.global_position)
	return info


func _from_front(player: Node2D, info: DamageInfo) -> bool:
	var facing: int = player.get("facing") if player.get("facing") != null else 1
	return signf(info.origin.x - player.global_position.x) == float(facing)


func _on_parry(player: Node2D, info: DamageInfo) -> void:
	var foe := info.source as Enemy
	if foe and is_instance_valid(foe):
		foe.stun_time = maxf(foe.stun_time, rare_stun_seconds if _rare else stun_seconds)
	if player.get("next_hit_crit") != null:
		player.set("next_hit_crit", true)
	var facing: int = player.get("facing") if player.get("facing") != null else 1
	Effects.spawn(PARRY_FX, player.global_position + Vector2(facing * 12, -10), facing < 0)
	Audio.sfx("parry", player.global_position)
	GameState.hitstop(Balance.get_default().hitstop_parry) # G4
	GameState.slowmo(Balance.get_default().parry_slowmo_scale, Balance.get_default().parry_slowmo_time) # juice
	Effects.screen_flash(Color.WHITE, 0.6)
	if player.has_method("shake"):
		player.shake(Balance.get_default().shake_parry)


func _place(player: Node2D) -> void:
	var facing: int = player.get("facing") if player.get("facing") != null else 1
	reflect_area.position = Vector2(facing * 14, -10)


## Turn enemy projectiles into player attacks flying back.
func _reflect_projectiles(player: Node2D) -> void:
	for a in reflect_area.get_overlapping_areas():
		var p := a as Projectile
		if p == null or p.collision_layer & 16 == 0:
			continue
		p.direction = -p.direction
		p.rotation = p.direction.angle()
		p.source = player
		p.damage = roundi(p.damage * reflect_damage_mult)
		p.set_collision_layer_value(5, false)
		p.set_collision_layer_value(4, true)
		p.set_active(true)
		Effects.spawn(PARRY_FX, p.global_position)


## FIX4: shop power from block/parry numbers (rare shields use the rare_* overrides).
func power_score(bal: Balance, weapon: WeaponData) -> float:
	var rare := weapon != null and weapon.rarity >= ItemData.Rarity.RARE
	return block_score(bal, rare_front_mult if rare else front_mult, rare_held_speed_mult if rare else held_speed_mult,
		rare_parry_window if rare else parry_window, rare_stun_seconds if rare else stun_seconds, reflect_damage_mult)
