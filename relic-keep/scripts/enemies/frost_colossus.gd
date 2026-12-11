class_name FrostColossus
extends BossEnemy
## B3: Act 2 boss. Extra attacks on top of BossEnemy: "ice_slam" and "icicle_rain" (listed via _extra_options).
## B4 phase 2 (<= phase2_ratio HP): invulnerable roar (flash + shake, cancels the current attack), the arena
## freezes (permanent ice at both edges + FrostBlizzard: telegraphed icicles from the ceiling), then
## faster attacks plus "ice_spikes" (line of telegraphed floor spikes towards you) and "frost_nova"
## (growing ring around the boss, then a freezing burst: get out). "summon" calls flyers (attacks + summon_kinds).
## HP, drops and the phase-2 tunables come from Balance ("Frost Colossus (B4)").

@export var icicle_scene: PackedScene
@export var ice_patch_scene: PackedScene
@export var icicle_count := 5
@export var arena_half_width := 150.0
@export var icicle_fall_height := 200.0
@export var patch_offsets: PackedFloat32Array = [40.0, 72.0, 104.0]
@export_group("Phase 2 (B4)")
@export var ice_spike_scene: PackedScene
@export var frost_nova_scene: PackedScene
@export var blizzard_scene: PackedScene
## Width of one ice patch (ice_patch.tscn) used to tile the frozen edges.
@export var patch_width := 32.0

var invulnerable := false
var blizzard: FrostBlizzard
var _bal: Balance
var _hp_from_balance := false
var _roar_id := 0
var _span := Vector2.ZERO
var _spawned: Array[Node] = []


func setup(hp_mult: float, damage_mult: float, p_relic: DefenseRelic = null) -> void:
	_apply_balance()
	super(hp_mult, damage_mult, p_relic)


func _ready() -> void:
	_apply_balance() # spawned without setup() (tests, editor)
	super()
	boss_title = tr("BOSS_FROST_COLOSSUS")


func _apply_balance() -> void:
	if _hp_from_balance:
		return
	_hp_from_balance = true
	_bal = Balance.get_default()
	max_hp = _bal.frost_colossus_hp
	drop_shards = _bal.frost_colossus_shards
	drop_blueprint_chance = _bal.frost_colossus_blueprint_chance


func activate() -> void:
	super()
	_span = Vector2.ZERO # the level is placed now: measure again


func _extra_options(dist: float) -> Array[String]:
	var o: Array[String] = ["ice_slam", "icicle_rain"]
	if phase == 2:
		o.append_array(["icicle_rain", "ice_spikes", "ice_spikes"])
		if dist < _bal.frost_nova_radius * 1.2:
			o.append_array(["frost_nova", "frost_nova"])
		else:
			o.append("frost_nova")
	return o


# ---------------------------------------------------------------- phase 2

func _enter_phase2() -> void:
	super()
	_roar()
	freeze_arena()


## Phase change: cancels the current attack, invulnerable for roar_time, flashing + screen shake.
func _roar() -> void:
	_atk_id += 1
	var id := _atk_id
	_roar_id = id
	busy = true
	invulnerable = true
	melee_hitbox.set_active(false)
	body_hitbox.set_active(false)
	slash.visible = false
	velocity.x = 0.0
	var player := get_tree().get_first_node_in_group("player") as Player
	if player:
		player.shake(5.0)
	var t := _bal.frost_colossus_roar_time
	var tw := create_tween().set_loops(4)
	tw.tween_property(sprite, "modulate", Color(1.4, 2.0, 2.8), t / 8.0)
	tw.tween_property(sprite, "modulate", Color.WHITE, t / 8.0)
	await get_tree().create_timer(t, false).timeout
	tw.kill()
	if _roar_id == id:
		invulnerable = false
		sprite.modulate = Color.WHITE
	if dead or id != _atk_id:
		return
	_finish_attack(id)


func _on_hurt(info: DamageInfo) -> void:
	if invulnerable:
		return
	super(info)


func apply_status_damage(amount: int, tint: Color) -> void:
	if invulnerable:
		return
	super(amount, tint)


## Arena change: permanent ice along both edges + blizzard (icicles from the ceiling).
func freeze_arena() -> void:
	if not is_inside_tree() or get_parent() == null:
		return
	var span := arena_span()
	var floor_y := global_position.y
	if ice_patch_scene:
		var n := maxi(int(_bal.frozen_edge_width / patch_width), 1)
		for side in [-1, 1]:
			for i in n:
				var x := (span.x + patch_width * (i + 0.5)) if side < 0 else (span.y - patch_width * (i + 0.5))
				var patch: IcePatch = ice_patch_scene.instantiate()
				patch.lifetime = 0.0
				patch.modulate = Color(0.8, 0.9, 1.2)
				patch.position = get_parent().to_local(Vector2(x, floor_y))
				get_parent().add_child(patch)
				patch.add_to_group("frozen_edges")
				_track(patch)
	if blizzard_scene and blizzard == null:
		blizzard = blizzard_scene.instantiate()
		blizzard.span = span
		blizzard.interval = _bal.blizzard_interval
		blizzard.count = _bal.blizzard_icicles
		blizzard.damage = _bal.blizzard_damage
		blizzard.telegraph = _bal.blizzard_telegraph
		blizzard.fall_height = icicle_fall_height
		blizzard.position = get_parent().to_local(Vector2((span.x + span.y) * 0.5, floor_y))
		get_parent().add_child(blizzard)
		_track(blizzard)


## World x range of the arena floor (raycast from the boss to the walls; fallback: ± arena_half_width).
func arena_span() -> Vector2:
	if _span != Vector2.ZERO:
		return _span
	var left := global_position.x - arena_half_width
	var right := global_position.x + arena_half_width
	if is_inside_tree():
		var space := get_world_2d().direct_space_state
		var from := global_position + Vector2(0, -10.0)
		for side in [-1, 1]:
			var q := PhysicsRayQueryParameters2D.create(from, from + Vector2(side * 1200.0, 0), 1)
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				if side < 0:
					left = hit.position.x + 4.0
				else:
					right = hit.position.x - 4.0
	_span = Vector2(left, right)
	return _span


func _track(n: Node) -> void:
	_spawned = _spawned.filter(func(x: Node) -> bool: return is_instance_valid(x))
	_spawned.append(n)


# ---------------------------------------------------------------- attacks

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


## Phase 2: stomps, then a line of ice spikes runs along the floor towards the player (each one telegraphed).
func _attack_ice_spikes() -> void:
	busy = true
	_atk_id += 1
	var id := _atk_id
	velocity.x = 0.0
	await _windup(0.5 * _speed(), Color(1.2, 2.0, 2.6))
	if dead or id != _atk_id:
		return
	spawn_ice_spikes(facing)
	var p := target as Player
	if p:
		p.shake(2.0)
	await get_tree().create_timer(_bal.ice_spike_telegraph + _bal.ice_spike_count * _bal.ice_spike_step + 0.3 * _speed(), false).timeout
	_finish_attack(id)


## Spawns the spike line in direction `dir` (one every ice_spike_step s); stops at the arena wall.
func spawn_ice_spikes(dir: int) -> void:
	if ice_spike_scene == null:
		return
	var span := arena_span()
	var id := _atk_id
	for i in _bal.ice_spike_count:
		if dead or id != _atk_id or get_parent() == null:
			return
		var x := global_position.x + dir * (30.0 + i * _bal.ice_spike_spacing)
		if x < span.x or x > span.y:
			return
		var s: IceSpike = ice_spike_scene.instantiate()
		s.telegraph = _bal.ice_spike_telegraph
		s.damage = roundi(attack_damage * _bal.ice_spike_damage_mult)
		s.source = self
		s.position = get_parent().to_local(Vector2(x, global_position.y))
		get_parent().add_child(s)
		if _bal.ice_spike_step > 0.0:
			await get_tree().create_timer(_bal.ice_spike_step, false).timeout


## Phase 2: ring telegraph around the boss, then a freezing burst. Boss stands still (punish window after).
func _attack_frost_nova() -> void:
	busy = true
	_atk_id += 1
	var id := _atk_id
	velocity.x = 0.0
	var nova := spawn_frost_nova()
	await _windup(_bal.frost_nova_telegraph, Color(1.0, 1.8, 2.8))
	if dead or id != _atk_id:
		if is_instance_valid(nova):
			nova.queue_free()
		return
	var p := target as Player
	if p:
		p.shake(4.0)
	await get_tree().create_timer(0.6 * _speed(), false).timeout
	_finish_attack(id)


func spawn_frost_nova() -> FrostNova:
	if frost_nova_scene == null or get_parent() == null:
		return null
	var n: FrostNova = frost_nova_scene.instantiate()
	n.radius = _bal.frost_nova_radius
	n.telegraph = _bal.frost_nova_telegraph
	n.damage = roundi(attack_damage * _bal.frost_nova_damage_mult)
	n.status_stacks = _bal.frost_nova_freeze_stacks
	n.source = self
	n.position = get_parent().to_local(global_position + Vector2(0, -24))
	get_parent().add_child(n)
	_track(n)
	return n


func _die() -> void:
	invulnerable = false
	for n in _spawned:
		if is_instance_valid(n):
			n.queue_free()
	_spawned.clear()
	blizzard = null
	super()
