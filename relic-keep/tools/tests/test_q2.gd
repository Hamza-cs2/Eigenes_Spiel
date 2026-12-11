extends TestCase
## Q2: short generator stress run (5 seeds x every region x loop 0/1 + boss stages).
## Full 200-seed version: res://tools/qa/gen_stress.tscn (see README "Q2").

const STRESS := preload("res://tools/qa/gen_stress.gd")
const SEEDS := 5


func run() -> void:
	var s: Node = STRESS.new()
	add_child(s)
	await s.run_seeds(1000, SEEDS)
	for p in s.problems.slice(0, 10):
		print("    ", p)
	check(s.levels_built >= SEEDS * 2 * (RegionData.load_all().size() + 3), "built %d levels (%d seeds, all regions, loop 0+1, boss stages)" % [s.levels_built, SEEDS])
	check(s.problems.is_empty(), "generator stress: no errors, exits/keys reachable, collapse path valid (%d problems)" % s.problems.size())
	s.free()
