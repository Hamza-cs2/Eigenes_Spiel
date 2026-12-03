extends TestCase
## F2: Audio autoload.


func run() -> void:
	check(get_tree().root.has_node("Audio"), "Audio autoload exists")
	for b in ["Master", "Music", "SFX", "UI"]:
		check(AudioServer.get_bus_index(b) >= 0, "bus %s exists" % b)
	Audio.sfx("does_not_exist")
	Audio.sfx("does_not_exist", Vector2(5, 5))
	Audio.music("does_not_exist")
	check(true, "unknown ids do not crash")
	check(Audio._sfx.has("jump") and Audio._sfx.size() >= 15, "bank has >= 15 sfx")
	Audio.sfx("jump")
	var playing := false
	for p in Audio._pool:
		playing = playing or p.playing
	check(playing, "known sfx plays")
	Audio.sfx("hit", Vector2(100, 100))
	var playing2 := false
	for p in Audio._pool2d:
		playing2 = playing2 or p.playing
	check(playing2, "positional sfx plays")
	Audio.set_bus_volume(&"SFX", 0.5)
	check(absf(Audio.get_bus_volume(&"SFX") - 0.5) < 0.01, "bus volume settable")
	Audio.set_bus_volume(&"SFX", 1.0)
	# music switch with a temp bank entry (reuse a wav as stand-in)
	Audio._music["t1"] = {"file": "res://assets/audio/sfx/door.wav", "volume_db": 0.0}
	Audio._music["t2"] = {"file": "res://assets/audio/sfx/key.wav", "volume_db": 0.0}
	Audio.music("t1", 0.1)
	check(Audio.current_music == "t1", "music t1 current")
	var first := Audio._active
	Audio.music("t2", 0.1)
	check(Audio.current_music == "t2" and Audio._active != first, "music switch swaps player")
	await wait(0.3)
	Audio.stop_music(0.1)
	await wait(0.3)
	check(Audio.current_music == "" and not Audio._music_players[0].playing, "stop_music stops")
	Audio._music.erase("t1")
	Audio._music.erase("t2")
