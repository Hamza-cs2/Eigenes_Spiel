extends TestCase
## F3: DamageInfo pipeline.


func run() -> void:
	var hb := Hitbox.new()
	hb.damage = 7
	hb.knockback = 222.0
	hb.is_crit = true
	hb.heavy = true
	hb.statuses = [&"burn"]
	hb.element = &"fire"
	add_child(hb)
	hb.global_position = Vector2(5000, 5000)
	var info := hb.make_info()
	check(info.amount == 7 and info.is_crit and info.is_heavy and info.knockback == 222.0, "DamageInfo carries amount/crit/heavy/knockback")
	check(info.origin == hb.global_position and info.statuses == [&"burn"] and info.element == &"fire", "DamageInfo carries origin/statuses/element")

	var brute: Enemy = load("res://scenes/enemies/brute.tscn").instantiate()
	add_child(brute)
	brute.global_position = Vector2(5100, 5000)
	await wait(0.1)
	var hp0 := brute.hp
	var light := DamageInfo.new()
	light.amount = 3
	light.origin = Vector2(5000, 5000)
	brute._on_hurt(light)
	check(brute.hp == hp0 - 3, "enemy loses hp from a DamageInfo hit")
	check(brute.stun_time == 0.0, "light hit doesn't stagger a brute")
	brute._on_hurt(info)
	check(brute.hp == hp0 - 3 - 7 and brute.stun_time > 0.0, "heavy DamageInfo staggers a brute")
	brute.queue_free()
	hb.queue_free()
