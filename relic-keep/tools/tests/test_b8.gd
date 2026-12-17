extends TestCase
## B8: elite enemies.


func _walker() -> Enemy:
	var e: Enemy = load("res://scenes/enemies/walker.tscn").instantiate()
	e.position = Vector2(5000, 0)
	add_child(e)
	return e


func run() -> void:
	var e := _walker()
	var base := e.max_hp
	EliteModifier.make_elite(e, &"fast")
	check(e.max_hp == roundi(base * 2.5) and e.hp == e.max_hp, "elite hp x2.5")
	check(is_equal_approx(e.scale.x, 1.0) and is_equal_approx(e.get_node("Sprite").scale.x, Balance.get_default().elite_scale_mult), "elite: sprite x elite_scale_mult (1.0 since playtest 3), body not scaled")
	e.queue_free()

	var s := _walker()
	await wait(0.1)
	EliteModifier.make_elite(s, &"shielded")
	var hp0 := s.hp
	for i in 3:
		var info := DamageInfo.new()
		info.amount = 5
		s.hurtbox.hurt.emit(info)
	check(s.hp == hp0, "shield blocks 3 hits")
	var info2 := DamageInfo.new()
	info2.amount = 5
	s.hurtbox.hurt.emit(info2)
	check(s.hp == hp0 - 5, "4th hit deals damage")
	s.queue_free()

	var p := _walker()
	await wait(0.1)
	EliteModifier.make_elite(p, &"splitting")
	# Count only this test's children (a game running elsewhere spawns/kills its own enemies).
	var before := get_children().filter(func(n: Node) -> bool: return n is Enemy).size()
	p.apply_status_damage(p.hp, Color.WHITE)
	await wait(0.2)
	var after := get_children().filter(func(n: Node) -> bool: return n is Enemy).size()
	check(after == before + 2, "splitting spawns 2 (%d -> %d)" % [before, after])
	for n in get_tree().get_nodes_in_group("enemies"):
		n.queue_free()

	var b := BossEnemy.new()
	check(EliteModifier.roll(b, RandomNumberGenerator.new()) == null, "bosses never roll")
	GameState.force_elite = true
	check(EliteModifier.roll(b, RandomNumberGenerator.new()) == null, "bosses never roll even forced")
	GameState.force_elite = false
	b.free()

