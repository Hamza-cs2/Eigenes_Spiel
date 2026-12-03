class_name PermEffects
extends RefCounted
## Applies permanent upgrades that matter at run start. shard_keep/flask_* are read by their own systems.


static func apply_run_start() -> void:
	GameState.shop_free_reroll = MetaState.get_perm_level(&"shop_reroll") > 0 # TODO: shop has no reroll yet; consume this flag there
	GameState.upgrades["max_hp"] = float(GameState.upgrades.get("max_hp", 0.0)) + _amount(&"max_hp")
	GameState.coins += int(_amount(&"start_coins"))
	if MetaState.get_perm_level(&"starting_relic") > 0:
		var r := ItemDB.random_relic(ItemData.Rarity.COMMON, GameState.rng)
		if r:
			GameState.add_item(r)
	GameState.hp = GameState.get_max_hp()


static func _amount(id: StringName) -> float:
	var u := PermUpgradeData.by_id(id)
	return 0.0 if u == null else u.amount_per_level * u.level()
