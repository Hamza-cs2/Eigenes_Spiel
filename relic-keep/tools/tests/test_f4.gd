extends TestCase
## F4: data-driven relics and upgrades via ItemDB.


func run() -> void:
	# Counts are lower bounds so new content (K5 etc.) doesn't break this test.
	var n_relics := ItemDB.relics.size()
	check(n_relics >= 15, "ItemDB finds >= 15 relics (%d)" % n_relics)
	check(ItemDB.relics_of_rarity(ItemData.Rarity.COMMON).size() >= 6, ">= 6 common relics")
	check(ItemDB.relics_of_rarity(ItemData.Rarity.RARE).size() >= 4, ">= 4 rare relics")
	check(ItemDB.relics_of_rarity(ItemData.Rarity.LEGENDARY).size() >= 5, ">= 5 legendary relics")
	check(ItemDB.upgrades.size() >= 18, ">= 18 upgrade types (%d)" % ItemDB.upgrades.size())
	var ids := {}
	for u in ItemDB.upgrades:
		ids[u.id] = true
		check(u.stat in GameState.BASE_STATS, "upgrade %s has a valid stat" % u.id)
	check(ids.size() == ItemDB.upgrades.size(), "upgrade ids are unique")
	var rng := RandomNumberGenerator.new()
	check(ItemDB.random_relic(ItemData.Rarity.LEGENDARY, rng).rarity == ItemData.Rarity.LEGENDARY, "random_relic respects rarity")
	check(ItemDB.roll_upgrades(3, 0, rng).size() == 3, "roll_upgrades returns 3")
	# adding a .tres needs no code change
	var tmp := "res://data/relics/zz_test_f4.tres"
	var r := ItemData.new()
	r.item_name = "Test Relic"
	check(ResourceSaver.save(r, tmp) == OK, "wrote test relic .tres")
	ItemDB.reload()
	check(ItemDB.relics.size() == n_relics + 1, "new .tres is found without code changes")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
	ItemDB.reload()
	check(ItemDB.relics.size() == n_relics, "removed again")
