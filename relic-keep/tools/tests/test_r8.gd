extends "res://tools/tests/test_r8b.gd"
## R8: region room pack - 3 compact NORMAL templates per normal region (RoomTemplate.regions).
## Reuses R8b's per-room checks (size, exits, 5-8 spawn markers, exit-to-exit reachability with
## jump 3 up / 5 across, open column over DOWN exits). Then: every normal region owns exactly 3,
## and the generator only places them in their own region.

const REGION_ROOMS := {
	"prison_depths": ["pd_cell_block", "pd_oubliette", "pd_chain_gallery"],
	"toxic_sewers": ["ts_sluice", "ts_pipe_maze", "ts_drain_shaft"],
	"ossuary": ["os_bone_niches", "os_charnel_steps", "os_skull_well"],
	"frozen_ramparts": ["fr_battlement", "fr_ice_chimney", "fr_watch_steps"],
	"clock_tower": ["ct_gear_loft", "ct_pendulum_hall", "ct_bell_climb"],
	"throne_of_ash": ["ta_cinder_stair", "ta_ash_vault", "ta_brazier_pit"],
}
const LEVEL_SEEDS := 20


func run() -> void:
	var owner_of := {}
	for rid in REGION_ROOMS:
		for n in REGION_ROOMS[rid]:
			owner_of[n] = rid
	# Every normal region has its 3 rooms; templates are tagged with exactly that region.
	var normal_ids: Array[String] = []
	for rd in RegionData.normal_regions():
		normal_ids.append(rd.id)
	check(normal_ids.size() == 6, "R8: 6 normal regions (%d)" % normal_ids.size())
	for rid in normal_ids:
		check(REGION_ROOMS.has(rid) and REGION_ROOMS[rid].size() == 3, "R8: region %s has 3 rooms" % rid)
	var tagged := 0
	for meta in RoomLibrary.get_templates():
		var n: String = meta.path.get_file().get_basename()
		if owner_of.has(n):
			tagged += 1
			check(meta.regions == PackedStringArray([owner_of[n]]), "R8: %s tagged for %s (%s)" % [n, owner_of[n], meta.regions])
	check(tagged == owner_of.size(), "R8: all %d region rooms load in the RoomLibrary (%d)" % [owner_of.size(), tagged])
	for n in owner_of:
		_check_room(n)
	await _check_region_levels(owner_of)


func _check_region_levels(owner_of: Dictionary) -> void:
	var regions: Array[RegionData] = RegionData.load_all()
	var failed := 0
	var wrong: Array[String] = []
	var used := {}
	var i := 0
	for rd in regions:
		for s in LEVEL_SEEDS:
			var rng := RandomNumberGenerator.new()
			rng.seed = 8800 + i * 31
			i += 1
			var lvl := Level.new()
			lvl.position = Vector2(0, 220000)
			lvl.region_id = rd.id
			add_child(lvl)
			lvl.build(rng, 1 + s % 6, 0, s % 2 == 0)
			var types := lvl.rooms.map(func(r: RoomTemplate) -> int: return r.room_type)
			if lvl.rooms.is_empty() or not RoomTemplate.RoomType.START in types or not RoomTemplate.RoomType.END in types:
				failed += 1
			for r in lvl.rooms:
				var key := r.scene_file_path.get_file().get_basename()
				if owner_of.has(key):
					used[key] = true
					if owner_of[key] != rd.id:
						wrong.append("%s in %s" % [key, rd.id])
			lvl.queue_free()
			await get_tree().process_frame
	check(failed == 0, "R8: %d levels over all regions build complete (%d failed)" % [i, failed])
	check(wrong.is_empty(), "R8: region rooms only appear in their own region %s" % [wrong])
	check(used.size() >= 15, "R8: region rooms show up in generated levels (%d/%d used)" % [used.size(), owner_of.size()])
