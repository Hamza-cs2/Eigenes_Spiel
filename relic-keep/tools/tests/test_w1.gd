extends TestCase
## W1: player attacks read the equipped WeaponData.

const BURN := preload("res://data/statuses/burn.tres")


func _atk(mult: float, size: Vector2) -> AttackData:
	var a := AttackData.new()
	a.damage_mult = mult
	a.hitbox_size = size
	a.hitbox_offset = Vector2(20, -10)
	return a


func run() -> void:
	var old: WeaponData = GameState.main_hand
	var w := WeaponData.new()
	w.id = "w1_test"
	w.light_combo = [_atk(3.0, Vector2(50, 24))]
	w.heavy = _atk(5.0, Vector2(60, 30))
	w.statuses = ["burn"]
	GameState.main_hand = w
	var p: Player = load("res://scenes/player/player.tscn").instantiate()
	p.position = Vector2(7000, 7000)
	add_child(p)
	await wait(0.1)
	var shape := p.hitbox.get_node("CollisionShape2D").shape as RectangleShape2D
	var heavy_shape := p.heavy_hitbox.get_node("CollisionShape2D").shape as RectangleShape2D
	check(shape != heavy_shape, "shapes are distinct")
	p._swing()
	await wait(0.12)
	var expect := roundi(GameState.get_stat("damage") * 3.0)
	check(p.hitbox.damage == expect or p.hitbox.damage == expect * 2, "light hit deals 3x (%d vs %d)" % [p.hitbox.damage, expect])
	check(shape.size == Vector2(50, 24), "light hitbox resized")
	var info := p.hitbox.make_info()
	check(info.statuses.size() == 1 and info.statuses[0] == BURN, "weapon status reaches DamageInfo")
	await wait(0.4)
	p._heavy_swing()
	await wait(0.2)
	check(heavy_shape.size == Vector2(60, 30), "heavy hitbox resized")
	await wait(0.5)
	p.queue_free()
	GameState.main_hand = old
