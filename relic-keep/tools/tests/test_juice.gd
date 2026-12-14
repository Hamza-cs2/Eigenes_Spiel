extends TestCase
## Juice pass: kill feedback, hit squash, coin streak pitch, parry slow-mo, screen flash, afterimages.


func run() -> void:
	var old_root: Node = GameState.effects_root
	var root := Node2D.new()
	root.position = Vector2(9000, -70000)
	add_child(root)
	GameState.effects_root = root
	var b := Balance.get_default()

	# Hit squash springs back to the sprite's own scale.
	var walker := (load("res://scenes/enemies/walker.tscn") as PackedScene).instantiate() as Enemy
	root.add_child(walker)
	walker.sprite.scale = Vector2(1.5, 1.5) # like an elite
	walker._hit_squash(1.0)
	check(walker.sprite.scale.x > 1.5, "hit squash widens the sprite")
	walker._hit_squash(1.5) # second hit mid-squash
	await wait(0.3)
	check(walker.sprite.scale.is_equal_approx(Vector2(1.5, 1.5)), "squash returns to the elite scale (%s)" % walker.sprite.scale)

	# Kill: soul wisp spawns.
	var before := _count(root, "SoulWisp")
	walker._die()
	await get_tree().process_frame
	check(_count(root, "SoulWisp") > before, "enemy death spawns a soul wisp")

	# Coin streak pitch rises and resets after the window.
	LootPickup._streak_ms = 0
	var p1 := LootPickup._streak_pitch()
	var p2 := LootPickup._streak_pitch()
	var p3 := LootPickup._streak_pitch()
	check(is_equal_approx(p1, 1.0) and p2 > p1 and p3 > p2, "coin streak pitch rises (%s %s %s)" % [p1, p2, p3])
	LootPickup._streak_ms -= int(b.coin_streak_window * 1000.0) + 50
	check(is_equal_approx(LootPickup._streak_pitch(), 1.0), "streak resets after the window")

	# Parry slow-mo restores time scale.
	GameState.slowmo(0.5, 0.1)
	check(is_equal_approx(Engine.time_scale, 0.5) or not SettingsMenu.hitstop_enabled(), "slow-mo slows time")
	await get_tree().create_timer(0.2, true, false, true).timeout
	check(is_equal_approx(Engine.time_scale, 1.0), "slow-mo ends at 1.0")

	# Screen flash appears once and frees itself.
	Effects.screen_flash(Color.WHITE)
	Effects.screen_flash(Color.RED)
	await get_tree().process_frame
	var flashes := get_tree().root.get_children().filter(func(n: Node) -> bool: return n is ScreenFlash and not n.is_queued_for_deletion())
	check(flashes.size() == 1, "only one screen flash at a time (%d)" % flashes.size())
	await wait(b.screen_flash_time + 0.2)
	check(not get_tree().root.get_children().any(func(n: Node) -> bool: return n is ScreenFlash), "screen flash frees itself")

	# Dash afterimage copies the frame and fades out.
	var spr := AnimatedSprite2D.new()
	spr.sprite_frames = load("res://assets/sprites/player/player.tres")
	spr.animation = &"run"
	root.add_child(spr)
	Effects.afterimage(spr, Color.CYAN)
	var ghost := root.get_children().filter(func(n: Node) -> bool: return n is Afterimage)
	check(ghost.size() == 1 and (ghost[0] as Afterimage).texture != null, "afterimage spawns with the frame texture")
	await wait(b.afterimage_fade + 0.2)
	check(not root.get_children().any(func(n: Node) -> bool: return n is Afterimage), "afterimage frees itself")

	check(Audio._sfx.has("kill_pop"), "kill_pop sound in the bank")

	# Impact frames: a few rendered frames, then gone; off with impact_frames = 0.
	var old_if := b.impact_frames
	b.impact_frames = 0
	Effects.impact_frame()
	check(not _has_impact(), "impact_frames = 0 -> no impact frame")
	b.impact_frames = 2
	Effects.impact_frame()
	check(_has_impact() or not SettingsMenu.hitstop_enabled(), "strong hit -> impact frame")
	for i in 4:
		await get_tree().process_frame
	check(not _has_impact(), "impact frame gone after a few frames")
	b.impact_frames = old_if

	# Vignette in run + hub, strength from Balance, off at 0.
	for path in ["res://scenes/run/run.tscn", "res://scenes/hub/hub.tscn"]:
		var st := (load(path) as PackedScene).get_state()
		var found := false
		for i in st.get_node_count():
			found = found or st.get_node_name(i) == &"Vignette"
		check(found, "%s has a Vignette" % path.get_file())
	var vg := (load("res://scenes/effects/sprites/vignette.tscn") as PackedScene).instantiate() as Vignette
	add_child(vg)
	check(vg.visible == (b.vignette_strength > 0.0), "vignette visible when strength > 0")
	check(is_equal_approx(float((vg.rect.material as ShaderMaterial).get_shader_parameter("strength")), b.vignette_strength), "vignette strength from Balance")
	vg.queue_free()
	GameState.effects_root = old_root
	root.queue_free()


func _count(root: Node, name_prefix: String) -> int:
	return root.get_children().filter(func(n: Node) -> bool: return String(n.name).begins_with(name_prefix)).size()


func _has_impact() -> bool:
	return get_tree().root.get_children().any(func(n: Node) -> bool: return n is ImpactFrame and not n.is_queued_for_deletion())
