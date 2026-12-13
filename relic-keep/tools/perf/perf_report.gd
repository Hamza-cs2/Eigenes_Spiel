extends Node
## Q3 perf report. Starts a real run in each region (run.tscn), lets it settle, then measures frames
## with the player standing at the level start (typical case: most of the level is off-screen).
##   CPU only:  godot --headless --path . --fixed-fps 60 res://tools/perf/perf_report.tscn -- --frames=300
##   with GPU:  xvfb-run -a godot --path . --rendering-driver opengl3 --fixed-fps 60 res://tools/perf/perf_report.tscn
## Args: --regions=id,id (default: every region) --frames=N --warmup=N --no-cull (every Q3 optimisation
##       off: perf_cull_enabled false, perf_light_background true = before Q3) --no-lights (hide every PointLight2D) --seed=N
##       --shot=dir (save a screenshot per region; needs a display)
## Prints one line per region + an average line ("PERF ...") and quits.

var frames := 300
var warmup := 90
var regions: PackedStringArray = []
var no_cull := false
var no_lights := false
var seed_value := 1234
var shot_dir := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--frames="): frames = int(a.get_slice("=", 1))
		elif a.begins_with("--warmup="): warmup = int(a.get_slice("=", 1))
		elif a.begins_with("--regions="): regions = a.get_slice("=", 1).split(",", false)
		elif a.begins_with("--seed="): seed_value = int(a.get_slice("=", 1))
		elif a.begins_with("--shot="): shot_dir = a.get_slice("=", 1)
		elif a == "--no-cull": no_cull = true
		elif a == "--no-lights": no_lights = true
	if regions.is_empty():
		for f in DirAccess.get_files_at("res://data/regions/"):
			if f.ends_with(".tres"):
				regions.append(f.get_basename())
	var b := Balance.get_default()
	var was := [b.perf_cull_enabled, b.perf_light_background]
	b.perf_cull_enabled = not no_cull
	b.perf_light_background = no_cull
	print("PERF settings: frames=%d warmup=%d cull=%s lights=%s renderer=%s" % [frames, warmup,
			not no_cull, not no_lights, RenderingServer.get_current_rendering_driver_name()])
	var all: Array[Dictionary] = []
	for id in regions:
		all.append(await measure(id))
	b.perf_cull_enabled = was[0]
	b.perf_light_background = was[1]
	var avg := {}
	for k in all[0]:
		if all[0][k] is float or all[0][k] is int:
			var s := 0.0
			for r in all:
				s += float(r[k])
			avg[k] = s / all.size()
	avg.region = "AVERAGE"
	print(line(avg))
	get_tree().quit()


func measure(id: String) -> Dictionary:
	GameState.start_new_run(false)
	GameState.apply_start_kit()
	GameState.rng.seed = seed_value
	GameState.next_region_id = id
	var run: Node = load("res://scenes/run/run.tscn").instantiate()
	add_child(run)
	var player: Player = run.get("player")
	for i in warmup:
		player.invincible_timer.start(999.0)
		await get_tree().process_frame
	var level: Node = run.get("level")
	if no_lights:
		for l in level.find_children("*", "PointLight2D", true, false):
			l.visible = false
		for l in player.find_children("*", "PointLight2D", true, false):
			l.visible = false
	var frame_us := 0.0
	var worst_us := 0.0
	var draws := 0.0
	var objs := 0.0
	var last := Time.get_ticks_usec()
	for i in frames:
		player.invincible_timer.start(999.0)
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var dt := float(now - last)
		last = now
		frame_us += dt
		worst_us = maxf(worst_us, dt)
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		objs += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
	if shot_dir != "" and DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(shot_dir)
		get_viewport().get_texture().get_image().save_png("%s/perf_%s%s.png" % [shot_dir, id, "_nocull" if no_cull else ""])
	var culler := level.get_node_or_null("PerfCuller") as PerfCuller
	var st: Dictionary = culler.stats if culler else {}
	var lights := 0
	for l in get_tree().root.find_children("*", "PointLight2D", true, false):
		if l.is_visible_in_tree():
			lights += 1
	var r := {
		"region": id,
		"frame_ms": frame_us / frames / 1000.0,
		"worst_ms": worst_us / 1000.0,
		"draw_calls": draws / frames,
		"objects": objs / frames,
		"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"enemies": st.get("enemies", 0),
		"asleep": st.get("enemies_asleep", 0),
		"emitters": st.get("particles", 0),
		"emitters_off": st.get("particles_culled", 0),
		"lights_on": lights,
	}
	print(line(r))
	run.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	return r


func line(r: Dictionary) -> String:
	return "PERF %-17s frame %6.2f ms (worst %6.2f)  draws %5.0f  objs %5.0f  nodes %5d  enemies %3d asleep %3d  emitters %3d off %3d  lights %d" % [
		r.region, r.frame_ms, r.worst_ms, r.draw_calls, r.objects,
		int(r.nodes), int(r.enemies), int(r.asleep), int(r.emitters), int(r.emitters_off), int(r.lights_on)]
