extends TestCase
## L2: lore notes (20 .tres, en+de text), per-level placement chance, pickup persists in MetaState.


func run() -> void:
	var saved_flags := MetaState.flags.duplicate(true)
	var saved_path := MetaState.save_path
	MetaState.save_path = "user://test_l2.json"
	MetaState.flags = {}

	var notes := LoreNoteData.load_all()
	check(notes.size() == 20, "20 lore notes loaded (got %d)" % notes.size())
	var ids := {}
	var texts_ok := true
	var regions_ok := true
	var old_locale := TranslationServer.get_locale()
	for loc in ["en", "de"]:
		TranslationServer.set_locale(loc)
		for n in notes:
			ids[n.id] = true
			if tr(n.title_key) == n.title_key or tr(n.body_key) == n.body_key:
				texts_ok = false
			if n.region_id != "" and RegionData.by_id(n.region_id) == null:
				regions_ok = false
	TranslationServer.set_locale(old_locale)
	check(ids.size() == 20, "note ids unique")
	check(texts_ok, "every note has en + de title/body")
	check(regions_ok, "note region ids exist")
	var b := Balance.get_default()
	check(b.lore_note_chance_hard > b.lore_note_chance and b.lore_note_chance > 0.0, "hard regions have a higher note chance")

	# Placement: chance 1 -> exactly one note in the level, chance 0 -> none.
	var c0 := b.lore_note_chance
	b.lore_note_chance = 1.0
	var lv := _build()
	var found := lv.find_children("*", "LoreNotePickup", true, false)
	check(found.size() == 1, "chance 1: one note placed (got %d)" % found.size())
	var pickup: LoreNotePickup = found[0] if not found.is_empty() else null
	check(pickup != null and LoreNoteData.by_id(pickup.note_id) != null, "placed note has valid id")
	check(pickup != null and pickup.get_parent() is RoomTemplate \
			and (pickup.get_parent() as RoomTemplate).room_type == RoomTemplate.RoomType.NORMAL, "note sits in a normal room")
	lv.queue_free()
	b.lore_note_chance = 0.0
	lv = _build()
	check(lv.find_children("*", "LoreNotePickup", true, false).is_empty(), "chance 0: no note")
	lv.queue_free()
	b.lore_note_chance = c0

	# Pickup -> MetaState, survives save/load.
	var p := LoreNotePickup.spawn(runner, Vector2(5000, 5000), "keeper_oath")
	await wait(0.05)
	p.collect()
	check(CodexBook.has_note(&"keeper_oath"), "collect stores note in MetaState")
	MetaState.load_data()
	check(CodexBook.has_note(&"keeper_oath"), "collected note persists after reload")
	check(not CodexBook.collect_note(&"keeper_oath"), "collecting twice is a no-op")

	# All collected -> nothing to place.
	for n in notes:
		CodexBook.collect_note(StringName(n.id))
	check(LoreNoteData.pick_uncollected("", RandomNumberGenerator.new()) == null, "no note when all collected")

	MetaState.flags = saved_flags
	MetaState.save_path = saved_path
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_l2.json"))


func _build() -> Level:
	var lv := Level.new()
	runner.add_child(lv)
	lv.position = Vector2(60000, 60000)
	lv.build(RandomNumberGenerator.new(), 1, 0, false)
	return lv
