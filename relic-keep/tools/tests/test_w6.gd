extends TestCase
## W6: off-hand ranged weapons (throwing knives with regenerating charges + HUD widget, hand crossbow).


func _press() -> void:
	for down in [true, false]:
		var ev := InputEventAction.new()
		ev.action = "offhand"
		ev.pressed = down
		Input.parse_input_event(ev)
		await wait(0.05)


func run() -> void:
	Input.flush_buffered_events()
	Input.action_release("offhand")
	var old_m: WeaponData = GameState.main_hand
	var old_o: WeaponData = GameState.off_hand
	var tk: WeaponData = load("res://data/weapons/throwing_knives.tres")
	var hc: WeaponData = load("res://data/weapons/hand_crossbow.tres")
	for w: WeaponData in [tk, hc]:
		check(w != null and w.type == WeaponData.Type.OFF_HAND and w.offhand_scene != null and w.lootable, "%s is lootable off-hand" % w.id)
		check(ItemDB.weapon_by_id(w.id) != null, "%s auto-loaded by ItemDB" % w.id)
		check(w.icon != null and PlaceholderMaker.is_pow2(w.icon.get_width()) and PlaceholderMaker.is_pow2(w.icon.get_height()), "%s icon pow2" % w.id)
	var root := Node2D.new()
	root.position = Vector2(9000, 9000)
	add_child(root)
	var floor_body := StaticBody2D.new()
	var fcs := CollisionShape2D.new()
	var fshape := RectangleShape2D.new()
	fshape.size = Vector2(600, 20)
	fcs.shape = fshape
	floor_body.add_child(fcs)
	floor_body.position = Vector2(100, 10)
	root.add_child(floor_body)
	GameState.main_hand = load("res://data/weapons/rusty_sword.tres")
	GameState.off_hand = null
	var p: Player = load("res://scenes/player/player.tscn").instantiate()
	root.add_child(p)
	var e: Enemy = load("res://scenes/enemies/walker.tscn").instantiate()
	e.position = Vector2(70, 0)
	root.add_child(e)
	var widget: Control = load("res://scenes/ui/hud_widgets/50_knives.tscn").instantiate()
	add_child(widget)
	await wait(0.2)
	e.set_physics_process(false)
	check(not widget.visible, "knife widget hidden without knives")
	# --- Throwing knives
	GameState.equip_weapon(tk)
	await wait(0.1)
	var u: OffHandUser = p.get_node("OffHandUser")
	var k := u.current as ThrowingKnives
	check(k != null and k.charges == 3 and k.is_in_group("offhand_charges"), "knives equipped with 3 charges")
	await wait(0.05)
	check(widget.visible and widget.call("shown_charges") == 3, "widget shows 3 charges")
	k.regen_time = 1.0
	e.hp = 900
	p.facing = 1
	var hp0 := e.hp
	await _press()
	check(k.charges == 2, "throw uses a charge (%d)" % k.charges)
	await wait(0.35)
	check(hp0 - e.hp == maxi(1, roundi(GameState.get_stat("damage") * k.damage_mult)), "knife hits enemy for x0.5 (%d)" % (hp0 - e.hp))
	var t1 := k.try_throw()
	check(t1 != null and t1.collision_layer == 8, "knives on PlayerAttack layer")
	await wait(0.2)
	var t2 := k.try_throw()
	check(t2 != null, "second throw after cooldown")
	check(k.charges == 0 and k.try_throw() == null, "no throw without charges")
	await wait(0.05)
	check(widget.call("shown_charges") == 0, "widget shows 0 charges")
	await wait(0.5)
	check(k.charges == 1, "one charge regenerated (%d)" % k.charges)
	await wait(2.0)
	check(k.charges == 3, "regen caps at max (%d)" % k.charges)
	await wait(0.05)
	check(widget.call("shown_charges") == 3, "widget refilled")
	# --- Hand crossbow
	GameState.equip_weapon(hc)
	await wait(0.1)
	var c := u.current as HandCrossbow
	check(c != null and c.is_loaded(), "crossbow equipped and loaded")
	await wait(0.05)
	check(not widget.visible, "knife widget hidden with crossbow")
	e.velocity = Vector2.ZERO
	e.hp = 900
	var hp1 := e.hp
	await _press()
	check(not c.is_loaded() and c.reload > 1.0, "fired -> reloading")
	await wait(0.25)
	check(hp1 - e.hp == roundi(GameState.get_stat("damage") * c.damage_mult), "bolt deals x1.5 (%d)" % (hp1 - e.hp))
	check(e.velocity.x >= 150.0, "bolt knocks enemy back (%.0f)" % e.velocity.x)
	check(c.fire() == null, "slow fire: no second shot while reloading")
	await wait(c.reload_time)
	check(c.is_loaded(), "reloaded")
	var bolt := c.fire()
	check(bolt != null and bolt.heavy and bolt.knockback >= 200.0 and bolt.collision_layer == 8, "heavy bolt, big knockback, PlayerAttack")
	var knife: Projectile = load("res://scenes/weapons/throwing_knife.tscn").instantiate()
	check(bolt.knockback > knife.knockback, "bolt knockback > knife knockback")
	knife.free()
	if is_instance_valid(bolt):
		bolt.queue_free()
	# cleanup
	widget.queue_free()
	root.queue_free()
	GameState.main_hand = old_m
	GameState.off_hand = old_o
	await wait(0.05)
