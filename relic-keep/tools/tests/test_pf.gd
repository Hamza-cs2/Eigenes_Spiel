extends TestCase
## Playtest feedback fixes (after wave 13): archer cone, line of sight through platforms,
## enemy count multiplier, pickup size, pause frame.


func run() -> void:
	# Archers: only (nearly) horizontal shots.
	var archer := (load("res://scenes/enemies/archer.tscn") as PackedScene).instantiate() as ArcherEnemy
	add_child(archer)
	archer.global_position = Vector2(0, -50000)
	check(archer.max_shot_angle_deg <= 5.0, "archer max shot angle <= 5 deg")
	var steep := archer.clamp_shot(Vector2(1, -1).normalized())
	check(absf(rad_to_deg(atan2(steep.y, steep.x))) <= 5.01, "steep shot is clamped to the cone (%s)" % steep)
	var left := archer.clamp_shot(Vector2(-1, 0.5).normalized())
	check(left.x < 0.0 and absf(rad_to_deg(atan2(left.y, -left.x))) <= 5.01, "clamp keeps the side")
	archer.facing = 1
	await get_tree().physics_frame
	var m := archer.global_position
	check(not archer.in_shot_cone(m + Vector2(120, -60)), "target far above: no shot")
	check(archer.in_shot_cone(archer._muzzle_world() + Vector2(120, 2)), "target at the same height: shot")
	archer.queue_free()

	# Line of sight: one-way platforms (7) and ledges (8) block it, hazards don't.
	check(Enemy.SIGHT_MASK & 1 and Enemy.SIGHT_MASK & 64 and Enemy.SIGHT_MASK & 128, "sight blocked by world + platforms + ledges")
	check(not (Enemy.SIGHT_MASK & (16 | 32)), "sight not blocked by attacks/pickups")
	var walker := (load("res://scenes/enemies/walker.tscn") as PackedScene).instantiate() as Enemy
	add_child(walker)
	walker.global_position = Vector2(0, -60000)
	var plat := StaticBody2D.new()
	plat.collision_layer = 64
	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = Vector2(4, 64)
	cs.shape = rs
	cs.one_way_collision = true
	plat.add_child(cs)
	add_child(plat)
	plat.global_position = walker.global_position + Vector2(40, -10)
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(not walker.can_see(walker.global_position + Vector2(80, 0)), "one-way platform blocks line of sight")
	check(walker.can_see(walker.global_position + Vector2(-80, 0)), "open air: line of sight")
	walker.queue_free()
	plat.queue_free()

	# Enemy count x0.85 (random rounding keeps the average).
	check(is_equal_approx(Balance.get_default().enemy_count_mult, 0.85), "enemy_count_mult = 0.85")

	# Ground pickups drawn at half size, hearts/health untouched.
	for f in ["item_pickup", "equipment_pickup", "blueprint_pickup"]:
		var p := (load("res://scenes/items/%s.tscn" % f) as PackedScene).instantiate()
		check(is_equal_approx((p.get_node("Icon") as PickupVisual).world_size, 8.0), "%s icon is 8 px" % f)
		p.free()

	# Pause frame wraps its buttons.
	var pm := (load("res://scenes/ui/pause_menu.tscn") as PackedScene).instantiate()
	check(pm.get_node_or_null("Frame/Box/AbandonButton") != null, "pause buttons live inside the frame")
	pm.free()
