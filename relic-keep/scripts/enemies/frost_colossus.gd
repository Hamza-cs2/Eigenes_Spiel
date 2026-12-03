class_name FrostColossus
extends BossEnemy
## B3: Act 2 boss. Extra attacks on top of BossEnemy: "ice_slam" and "icicle_rain" (listed via _extra_options).
## Phase 2: faster (base), rain more often, "summon" calls flyers (attacks + summon_kinds).

@export var icicle_scene: PackedScene
@export var ice_patch_scene: PackedScene
@export var icicle_count := 5
@export var arena_half_width := 150.0
@export var icicle_fall_height := 200.0
@export var patch_offsets: PackedFloat32Array = [40.0, 72.0, 104.0]


func _ready() -> void:
	super()
	boss_title = tr("BOSS_FROST_COLOSSUS")


func _extra_options(_dist: float) -> Array[String]:
	var o: Array[String] = ["ice_slam", "icicle_rain"]
	if phase == 2:
		o.append_array(["icicle_rain", "icicle_rain"])
	return o


func _attack_ice_slam() -> void:
	busy = true
	_atk_id += 1
	var id := _atk_id
	velocity.x = 0.0
	await _windup(0.6 * _speed(), Color(1.6, 1.8, 2.4))
	if dead or id != _atk_id:
		return
	body_hitbox.damage = attack_damage
	body_hitbox.knockback = 200.0
	body_hitbox.set_active(true)
	for dir in [-1, 1]:
		if shockwave_scene:
			var wave: Projectile = shockwave_scene.instantiate()
			wave.position = get_parent().to_local(global_position + Vector2(dir * 20, -6))
			wave.launch(Vector2(dir, 0), 190.0, roundi(attack_damage * 0.7), self)
			wave.rotation = 0.0
			wave.scale.x = dir
			get_parent().add_child(wave)
		if ice_patch_scene:
			for off in patch_offsets:
				var patch: Node2D = ice_patch_scene.instantiate()
				patch.position = get_parent().to_local(global_position + Vector2(dir * off, 0))
				get_parent().add_child(patch)
	var player := target as Player
	if player:
		player.shake(5.0)
	await get_tree().create_timer(0.15, false).timeout
	body_hitbox.set_active(false)
	await get_tree().create_timer(0.5 * _speed(), false).timeout
	_finish_attack(id)


func _attack_icicle_rain() -> void:
	busy = true
	_atk_id += 1
	var id := _atk_id
	velocity.x = 0.0
	await _windup(0.4 * _speed(), Color(0.8, 1.6, 2.4))
	if dead or id != _atk_id:
		return
	var n := icicle_count + (2 if phase == 2 else 0)
	var px := target.global_position.x if target else global_position.x
	for i in n:
		var x := global_position.x + (i - (n - 1) / 2.0) * (arena_half_width * 2.0 / n)
		if i == 0:
			x = px # one always lands on the player
		var ic: Icicle = icicle_scene.instantiate()
		ic.setup_at(get_parent().to_local(Vector2(x, global_position.y)), icicle_fall_height, roundi(attack_damage * 0.6), self)
		ic.telegraph = 0.7 * _speed()
		get_parent().add_child(ic)
	await get_tree().create_timer((0.7 + 0.9) * _speed(), false).timeout
	_finish_attack(id)
