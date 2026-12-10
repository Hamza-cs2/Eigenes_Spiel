extends TestCase
## B4: Frost Colossus phase 2 (invulnerable roar, frozen arena + blizzard, ice spikes, frost nova) and drops.


func run() -> void:
	GameState.start_new_run()
	GameState.depth = 6
	GameState.act = 2
	GameState.act_level = GameState.ACT_LENGTH
	var lv := Level.new()
	runner.add_child(lv)
	lv.region_id = "ossuary"
	lv.build(GameState.rng, GameState.depth, 0, false, true)
	lv.position = Vector2(50000, 50000)
	var arena: BossArena
	for r in lv.rooms:
		if r is BossArena:
			arena = r
	if arena == null or not arena.boss is FrostColossus:
		check(false, "act 2 arena spawns Frost Colossus")
		lv.queue_free()
		return
	var boss: FrostColossus = arena.boss
	var bal := Balance.get_default()
	check(boss.drop_shards == bal.frost_colossus_shards and boss.drop_blueprint_chance == bal.frost_colossus_blueprint_chance, "drops from balance")
	check(boss.max_hp >= bal.frost_colossus_hp, "hp from balance (scaled)")
	var root := boss.get_parent()
	var player: Player = load("res://scenes/player/player.tscn").instantiate()
	player.position = root.to_local(boss.global_position + Vector2(140, -20))
	root.add_child(player)
	await wait(0.3)
	boss.activate()
	boss.target = player
	check(not "ice_spikes" in boss._extra_options(200.0), "no phase-2 attacks in phase 1")

	# phase transition
	boss.hp = int(boss.max_hp * 0.5)
	boss._ai(0.016)
	check(boss.phase == 2 and boss.invulnerable and boss.busy, "phase 2 at 50%: invulnerable roar")
	var hp_before := boss.hp
	var info := DamageInfo.new()
	info.amount = 50
	info.origin = player.global_position
	boss._on_hurt(info)
	check(boss.hp == hp_before, "no damage during roar")
	check(get_tree().get_nodes_in_group("frozen_edges").size() >= 2, "arena edges freeze")
	check(is_instance_valid(boss.blizzard) and boss.blizzard.is_inside_tree(), "blizzard spawned")
	var span := boss.arena_span()
	check(span.y - span.x > 100.0 and span.x < boss.global_position.x and span.y > boss.global_position.x, "arena span measured around the boss")
	var icicles := boss.blizzard.drop_wave()
	check(icicles.size() == bal.blizzard_icicles, "blizzard drops icicles")
	await wait(bal.frost_colossus_roar_time + 0.2)
	check(not boss.invulnerable, "roar ends")
	boss._on_hurt(info)
	check(boss.hp < hp_before, "damage after roar")
	var opts := boss._extra_options(40.0)
	check("ice_spikes" in opts and "frost_nova" in opts, "phase 2 adds ice_spikes + frost_nova")

	# ice spikes: telegraph first, then erupt
	boss._atk_id += 1
	boss.busy = true
	boss.spawn_ice_spikes(1)
	await wait(0.05)
	var spikes := get_tree().get_nodes_in_group("ice_spikes")
	check(spikes.size() >= 1, "ice spikes spawn")
	check(spikes.size() >= 1 and not (spikes[0] as IceSpike).is_erupted() and not (spikes[0] as IceSpike).active, "ice spike telegraphs first")
	await wait(bal.ice_spike_telegraph + 0.05)
	var erupted := false
	for s in get_tree().get_nodes_in_group("ice_spikes"):
		erupted = erupted or (s as IceSpike).is_erupted()
	check(erupted, "ice spike erupts after telegraph")
	await wait(1.0)

	# frost nova: player inside gets hit + frozen
	player.global_position = boss.global_position + Vector2(30, -10)
	player.velocity = Vector2.ZERO
	GameState.hp = GameState.get_max_hp() if GameState.has_method("get_max_hp") else 100
	var php := GameState.hp
	var nova := boss.spawn_frost_nova()
	check(nova != null and not nova.is_burst() and not nova.active, "frost nova telegraphs first")
	await wait(bal.frost_nova_telegraph + 0.1)
	check(is_instance_valid(nova) and nova.is_burst(), "frost nova bursts")
	await wait(0.1)
	check(player.status.has_status(&"freeze"), "frost nova freezes")
	check(GameState.hp < php, "frost nova damages")
	boss.busy = false

	# drops: shards, blueprint, legendary
	boss.hp = 1
	boss._die()
	await wait(0.2)
	check(get_tree().get_nodes_in_group("blizzards").is_empty() and get_tree().get_nodes_in_group("frozen_edges").is_empty(), "arena hazards cleared on death")
	var shards := 0
	var legendary := false
	var blueprint := false
	for c in arena.get_children():
		if c is LootPickup and c.kind == LootPickup.Kind.SHARD:
			shards += c.value
		elif c is ItemPickup and c.item and c.item.rarity == ItemData.Rarity.LEGENDARY:
			legendary = true
		elif c is BlueprintPickup:
			blueprint = true
	check(shards == bal.frost_colossus_shards, "drops frost_colossus_shards (%d)" % shards)
	check(legendary, "drops a legendary")
	var lockable := false
	for it in ItemDB.locked_items():
		if not MetaState.get_flag(BlueprintPickup.flag_name(ItemDB.item_id(it))):
			lockable = true
	check(blueprint or not lockable, "drops a blueprint (when one is still locked)")
	player.queue_free()
	lv.queue_free()
