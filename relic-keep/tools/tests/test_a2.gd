extends TestCase
## A2: music bank files load as looping streams; region start switches music.


func run() -> void:
	Audio.reload_bank()
	for id in ["menu", "hub", "boss", "final_boss", "ending"]:
		check(Audio._music.has(id), "bank has music '%s'" % id)
	for r in RegionData.load_all():
		var mid: String = r.music_id if r.music_id != "" else r.id
		check(Audio._music.has(mid), "region %s music '%s' in bank" % [r.id, mid])
	for id in Audio._music:
		var path: String = Audio._music[id].get("file", "")
		check(ResourceLoader.exists(path), "music file exists: " + id)
		var s := Audio._load_stream("music:" + id, path)
		check(s is AudioStreamWAV and (s as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD
			and (s as AudioStreamWAV).loop_end > 0, "music loops: " + id)
	Audio.music("menu", 0.05)
	check(Audio.current_music == "menu", "menu plays")
	var regs := Level.regions()
	for i in [0, 1]:
		var lvl := Level.new()
		add_child(lvl)
		lvl.build(RandomNumberGenerator.new(), 1, i, false)
		var rd := regs[i]
		check(Audio.current_music == (rd.music_id if rd.music_id != "" else rd.id), "region %d sets music" % i)
		lvl.queue_free()
		await wait(0.05)
	Audio.stop_music(0.05)
