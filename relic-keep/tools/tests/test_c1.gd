extends TestCase
## C1: status effects (burn, poison stacking, freeze, immunity, boss resistance).

const BURN := preload("res://data/statuses/burn.tres")
const POISON := preload("res://data/statuses/poison.tres")
const FREEZE := preload("res://data/statuses/freeze.tres")
const STUN := preload("res://data/statuses/stun.tres")


func _spawn(path: String, x: float) -> Enemy:
	var e: Enemy = load(path).instantiate()
	e.position = Vector2(5000 + x, 5000)
	e.uses_gravity = false
	add_child(e)
	return e


func run() -> void:
	var e := _spawn("res://scenes/enemies/walker.tscn", 0)
	e.max_hp = 1000
	e.hp = 1000
	var st: StatusComponent = e.get_node("StatusComponent")
	var info := DamageInfo.new()
	info.statuses = [BURN]
	e._on_hurt(info)
	check(st.has_status(&"burn"), "burn applied from DamageInfo")
	check(e.modulate.b < 0.9, "sprite tinted while burning")
	await wait(1.3)
	check(e.hp < 1000 and e.hp >= 1000 - 2 * 3, "burn ticked damage (hp %d)" % e.hp)
	await wait(2.4)
	check(not st.has_status(&"burn"), "burn expired")
	check(e.modulate.b > 0.99, "tint reset")
	var hp_after := e.hp
	await wait(1.0)
	check(e.hp == hp_after, "no damage after expiry")

	st.apply(POISON, 1)
	st.apply_all([{"status": POISON, "stacks": 2}])
	check(st.stacks_of(&"poison") == 3, "poison stacks")
	st.clear()

	st.apply(FREEZE)
	check(st.speed_multiplier() < 1.0 and not st.is_stunned(), "1 freeze stack slows")
	st.apply(FREEZE)
	check(not st.is_stunned(), "2 stacks still only slow")
	st.apply(FREEZE)
	check(st.is_stunned(), "3 stacks freeze")
	st.clear()
	check(st.speed_multiplier() == 1.0 and not st.is_stunned(), "clear resets")

	st.immunities = [&"burn"]
	st.apply(BURN)
	check(not st.has_status(&"burn"), "immunity blocks burn")
	st.apply(STUN)
	var normal_left: float = st._active[&"stun"]["left"]
	st.clear()

	var boss := _spawn("res://scenes/enemies/keeper.tscn", 200)
	var bst: StatusComponent = boss.get_node("StatusComponent")
	bst.apply(STUN)
	check(bst.is_stunned() and bst._active[&"stun"]["left"] < normal_left * 0.5, "boss stun duration reduced")
	e.queue_free()
	boss.queue_free()
