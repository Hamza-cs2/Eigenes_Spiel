class_name OffHandLauncher
extends OffHand
## W6 base for off-hand ranged weapons: spawns `projectile_scene` (a Projectile) toward held movement input (8 dirs) or the player's facing.
## Subclasses decide WHEN to fire (charges, reload). All tunables are @export on the scene root.

@export var projectile_scene: PackedScene
@export_flags_2d_physics var attack_layer := 8
@export var damage_mult := 0.5
@export var projectile_speed := 300.0
@export var projectile_knockback := 40.0
## Heavy projectiles stagger enemies that normally can't be interrupted.
@export var heavy := false
@export var muzzle_offset := Vector2(0, -10)
@export var fire_sfx := ""


## Owning player (OffHandUser's parent).
func get_player() -> Node2D:
	var user := get_parent()
	return user.get_parent() as Node2D if user else null


func can_act(player: Node2D) -> bool:
	if player == null or player.get("dead") == true or player.get("input_locked") == true:
		return false
	var st = player.get("status")
	return not (st != null and st.has_method("is_stunned") and st.is_stunned())


## FIX3: 8-direction aim from held movement input (up = jump, like the bow); falls back to facing.
func aim_dir(player: Node2D) -> Vector2:
	var d := Vector2(signf(Input.get_axis("move_left", "move_right")), signf(Input.get_action_strength("move_down") - Input.get_action_strength("jump")))
	if d != Vector2.ZERO:
		return d.normalized()
	var f = player.get("facing")
	return Vector2(f if f is int and f != 0 else 1, 0)


## Spawns one projectile into the player's parent. Returns it (already in the tree).
func launch(player: Node2D, dir: Vector2 = Vector2.ZERO) -> Projectile:
	if projectile_scene == null or player == null:
		return null
	if dir == Vector2.ZERO:
		dir = aim_dir(player)
	var p := projectile_scene.instantiate() as Projectile
	p.collision_layer = attack_layer
	var parent := player.get_parent()
	p.position = parent.to_local(player.global_position + muzzle_offset + dir * 8.0)
	p.launch(dir, projectile_speed, maxi(1, roundi(GameState.get_stat("damage") * damage_mult)), player)
	p.knockback = projectile_knockback
	p.heavy = heavy
	p.hit_landed.connect(func(_h: Hurtbox) -> void: GameState.on_player_dealt_damage(p.damage))
	parent.add_child(p)
	if fire_sfx != "":
		Audio.sfx(fire_sfx, player.global_position)
	return p


## FIX4: shop power = base + sustained damage/s + burst damage + knockback (weights in balance.gd).
## Subclasses report their fire rate via sustained_shots_per_second() / burst_shots().
func power_score(bal: Balance, _weapon: WeaponData) -> float:
	var kb_ratio := clampf(projectile_knockback / maxf(bal.weapon_ref_knockback, 1.0) - 1.0, -bal.weapon_knockback_cap, bal.weapon_knockback_cap)
	return bal.offhand_launcher_base + bal.offhand_sustained_weight * damage_mult * sustained_shots_per_second() \
		+ bal.offhand_burst_weight * damage_mult * burst_shots() + bal.weapon_knockback_weight * maxf(kb_ratio, 0.0)


func sustained_shots_per_second() -> float:
	return 1.0


func burst_shots() -> int:
	return 1
