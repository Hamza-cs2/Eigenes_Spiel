extends TestCase
## C3: balance config.


func run() -> void:
	var b := Balance.get_default()
	check(b != null and b == Balance.get_default(), "balance loads and is cached")
	check(load("res://data/balance.tres") is Balance, "balance.tres is a Balance")
	check(is_equal_approx(b.loop_hp_mult, 1.5) and is_equal_approx(b.loop_dmg_mult, 1.3), "loop mults default")
	check(is_equal_approx(b.sell_share, 0.4) and b.price_base[0] == 60 and b.price_base[1] == 140 and b.price_base[2] == 300, "price defaults")
	check(is_equal_approx(b.elite_hp_mult, 2.5) and b.elite_coin_mult == 3, "elite defaults")
	check(b.flask_charges == 2 and is_equal_approx(b.flask_heal, 0.4), "flask placeholders")
	check(is_equal_approx(b.shard_keep_base, 0.5) and is_equal_approx(b.shard_keep_max, 0.9), "shard placeholders")
	GameState.start_new_run()
	GameState.advance_level()
	GameState.advance_level()
	var base := GameState.enemy_hp_mult()
	check(is_equal_approx(base, 1.3), "hp mult depth 2 = 1.3")
	var dup := b.duplicate() as Balance
	dup.enemy_hp_per_depth = 1.0
	Balance._default = dup
	var changed := GameState.enemy_hp_mult()
	Balance._default = b
	check(is_equal_approx(changed, 2.0), "changed balance changes enemy_hp_mult")
	check(is_equal_approx(GameState.enemy_hp_mult(), base), "restored")
