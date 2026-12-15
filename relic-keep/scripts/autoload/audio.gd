extends Node
## Audio autoload. Audio.sfx("id", world_pos), Audio.music("id", fade), Audio.stop_music().
## Ids live in data/audio/sound_bank.json: {"sfx": {id: {file, bus, volume_db, pitch_rand}}, "music": {...}}.
## Missing id/file = one warning, silence.

## A1: emitted for every known sfx id that is played (tests, debug overlays).
signal sfx_played(id: String)

const BANK_PATH := "res://data/audio/sound_bank.json"
const POOL_SIZE := 12
const MUSIC_SILENT_DB := -60.0

var _sfx: Dictionary = {}
var _music: Dictionary = {}
var _streams: Dictionary = {}
var _warned: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _pool2d: Array[AudioStreamPlayer2D] = []
var _music_players: Array[AudioStreamPlayer] = []
var _active := 0
var current_music := ""
var _fade_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
		var p2 := AudioStreamPlayer2D.new()
		add_child(p2)
		_pool2d.append(p2)
	for i in 2:
		var m := AudioStreamPlayer.new()
		m.bus = &"Music"
		m.volume_db = MUSIC_SILENT_DB
		add_child(m)
		_music_players.append(m)
	reload_bank()
	get_tree().node_added.connect(_hook_ui) # A1: every button/slider gets UI sounds


## A1: UI sounds for all menus without touching each menu script.
func _hook_ui(n: Node) -> void:
	if n is BaseButton:
		(n as BaseButton).pressed.connect(sfx.bind("ui_confirm"))
		(n as Control).focus_entered.connect(sfx.bind("ui_move"))
		(n as Control).focus_entered.connect(_pop.bind(n))
	elif n is Slider:
		(n as Control).focus_entered.connect(sfx.bind("ui_move"))


## Juice: a focused button pops (scales up a little and settles). Visual only, layout unchanged.
func _pop(c: Control) -> void:
	if not is_instance_valid(c) or not c.is_inside_tree():
		return
	c.pivot_offset = c.size / 2.0
	c.scale = Vector2(1.08, 1.08)
	c.create_tween().set_ignore_time_scale(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT) \
			.tween_property(c, "scale", Vector2.ONE, 0.15)


func reload_bank() -> void:
	_sfx.clear()
	_music.clear()
	_streams.clear()
	if not FileAccess.file_exists(BANK_PATH):
		_warn("bank", "missing " + BANK_PATH)
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(BANK_PATH))
	if data is Dictionary:
		_sfx = (data as Dictionary).get("sfx", {})
		_music = (data as Dictionary).get("music", {})
	else:
		_warn("bank", "invalid JSON in " + BANK_PATH)


## Plays a sound effect. world_pos (Vector2) = positional, otherwise non-positional.
## pitch_mult scales the pitch on top of the bank's random variation (coin streaks).
func sfx(id: String, world_pos: Variant = null, pitch_mult := 1.0) -> void:
	var e: Variant = _sfx.get(id)
	if not e is Dictionary:
		_warn("sfx:" + id, "unknown sfx id '%s'" % id)
		return
	sfx_played.emit(id)
	var stream := _load_stream("sfx:" + id, str(e.get("file", "")))
	if stream == null:
		return
	var bus: StringName = StringName(str(e.get("bus", "SFX")))
	if AudioServer.get_bus_index(bus) < 0:
		bus = &"Master"
	var vol: float = float(e.get("volume_db", 0.0))
	var pr: float = float(e.get("pitch_rand", 0.0))
	var pitch := (1.0 + randf_range(-pr, pr)) * pitch_mult
	if world_pos is Vector2:
		var p2 := _free_player2d()
		p2.stream = stream
		p2.bus = bus
		p2.volume_db = vol
		p2.pitch_scale = pitch
		p2.global_position = world_pos
		p2.play()
	else:
		var p := _free_player()
		p.stream = stream
		p.bus = bus
		p.volume_db = vol
		p.pitch_scale = pitch
		p.play()


## Playtest 2: music styles (Settings > Music style, MetaState.settings["music_style"]).
## "classic" = the bank files; other styles load assets/audio/music/<style>/<id>.ogg (or .wav) and fall back
## to classic when missing. "custom" = the team's own tracks dropped into that folder.
const MUSIC_STYLES: Array[String] = ["classic", "orchestral", "ambient", "custom"]
const MUSIC_DIR := "res://assets/audio/music/"


func music_style() -> String:
	var st := str(MetaState.settings.get("music_style", "classic"))
	return st if st in MUSIC_STYLES else "classic"


## File for a music id in the current style (classic bank file if the style has none).
func music_file(id: String) -> String:
	var st := music_style()
	if st != "classic":
		for ext in [".ogg", ".wav"]:
			var p: String = MUSIC_DIR + st + "/" + id + ext
			if ResourceLoader.exists(p):
				return p
	var e: Variant = _music.get(id)
	return str(e.get("file", "")) if e is Dictionary else ""


## Restarts the current track in the newly chosen style.
func refresh_music_style() -> void:
	var id := current_music
	if id == "":
		return
	current_music = ""
	music(id, 0.6)


## Crossfades to music id. Same id already playing = no-op.
func music(id: String, fade: float = 1.0) -> void:
	if id == current_music and _music_players[_active].playing:
		return
	var e: Variant = _music.get(id)
	if not e is Dictionary:
		_warn("music:" + id, "unknown music id '%s'" % id)
		return
	var file := music_file(id)
	var stream := _load_stream("music:" + file, file)
	if stream == null:
		return
	var vol: float = float(e.get("volume_db", 0.0))
	var old := _music_players[_active]
	_active = 1 - _active
	var nw := _music_players[_active]
	nw.stream = stream
	nw.volume_db = MUSIC_SILENT_DB
	nw.play()
	current_music = id
	if _fade_tween:
		_fade_tween.kill()
	_fade_tween = create_tween().set_parallel(true)
	_fade_tween.tween_property(nw, "volume_db", vol, maxf(fade, 0.01))
	_fade_tween.tween_property(old, "volume_db", MUSIC_SILENT_DB, maxf(fade, 0.01))
	_fade_tween.chain().tween_callback(old.stop)


func stop_music(fade: float = 1.0) -> void:
	current_music = ""
	if _fade_tween:
		_fade_tween.kill()
	_fade_tween = create_tween().set_parallel(true)
	for m in _music_players:
		_fade_tween.tween_property(m, "volume_db", MUSIC_SILENT_DB, maxf(fade, 0.01))
	_fade_tween.chain().tween_callback(func() -> void:
		for m in _music_players:
			m.stop())


func set_bus_volume(bus: StringName, linear: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i >= 0:
		AudioServer.set_bus_volume_db(i, linear_to_db(clampf(linear, 0.0, 1.0)))


func get_bus_volume(bus: StringName) -> float:
	var i := AudioServer.get_bus_index(bus)
	return db_to_linear(AudioServer.get_bus_volume_db(i)) if i >= 0 else 0.0


func _load_stream(key: String, path: String) -> AudioStream:
	if _streams.has(key):
		return _streams[key]
	if path == "" or not ResourceLoader.exists(path):
		_warn(key, "missing audio file '%s'" % path)
		return null
	var s := load(path) as AudioStream
	if key.begins_with("music:") and s is AudioStreamWAV:
		var w := s as AudioStreamWAV # loop in code: independent of .import settings
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = w.data.size() / 2
	elif key.begins_with("music:") and s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	_streams[key] = s
	return s


func _free_player() -> AudioStreamPlayer:
	for p in _pool:
		if not p.playing:
			return p
	return _pool[0]


func _free_player2d() -> AudioStreamPlayer2D:
	for p in _pool2d:
		if not p.playing:
			return p
	return _pool2d[0]


func _warn(key: String, msg: String) -> void:
	if _warned.has(key):
		return
	_warned[key] = true
	push_warning("Audio: " + msg)
