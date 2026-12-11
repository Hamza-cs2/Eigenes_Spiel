extends TestCase
## A1: SFX hooks. Every bank id loads, every Audio.sfx("id") literal in scripts/ is registered,
## and key gameplay/UI events play their sound (via Audio.sfx_played).

const REQUIRED: Array[String] = [
	"jump", "air_jump", "land", "dash", "slam_start", "slam_land", "swing", "heavy_charge", "heavy_swing",
	"hit", "crit", "hurt", "player_death", "block", "parry", "flask_drink", "flask_heal", "flask_cancel",
	"enemy_attack", "enemy_shoot", "enemy_death", "boss_windup", "boss_roar", "boss_intro", "boss_death",
	"coin", "key", "shard", "pickup", "health_orb", "sell", "shop_buy", "shop_deny",
	"ui_move", "ui_confirm", "ui_back", "ui_pause", "door", "door_seal", "door_open", "gate_unlock", "relic_break",
]

var played: Array[String] = []


func run() -> void:
	_test_bank()
	_test_literals()
	Audio.sfx_played.connect(_on_played)
	await _test_events()
	Audio.sfx_played.disconnect(_on_played)


func _on_played(id: String) -> void:
	played.append(id)


func _test_bank() -> void:
	var missing: Array[String] = []
	for id in REQUIRED:
		if not Audio._sfx.has(id):
			missing.append(id)
	check(missing.is_empty(), "all A1 ids registered %s" % [missing])
	var bad: Array[String] = []
	for id in Audio._sfx:
		var path := str((Audio._sfx[id] as Dictionary).get("file", ""))
		var s := load(path) as AudioStream if ResourceLoader.exists(path) else null
		if s == null or s.get_length() <= 0.0 or s.get_length() > 3.0:
			bad.append(id)
	check(bad.is_empty(), "every sfx id loads a short stream %s" % [bad])


## Scans scripts/ for Audio.sfx("literal") so a typo in a hook can't silently fail.
func _test_literals() -> void:
	var re := RegEx.create_from_string("Audio\\.sfx\\(\"([a-z0-9_]+)\"")
	var unknown: Array[String] = []
	var found := 0
	for path in _gd_files("res://scripts"):
		for m in re.search_all(FileAccess.get_file_as_string(path)):
			found += 1
			if not Audio._sfx.has(m.get_string(1)):
				unknown.append("%s:%s" % [path.get_file(), m.get_string(1)])
	check(found >= 40, "many sfx hooks in scripts (%d)" % found)
	check(unknown.is_empty(), "all hooked ids exist in sound_bank %s" % [unknown])


func _gd_files(dir: String) -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd") and f != "audio.gd": # audio.gd's doc comment uses "id" as example
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_gd_files(dir.path_join(d)))
	return out


func _expect(id: String, what: String) -> void:
	check(id in played, "%s plays '%s'" % [what, id])
	played.clear()


func _test_events() -> void:
	GameState.start_new_run()
	var root := Node2D.new()
	root.position = Vector2(41000, 37000)
	runner.add_child(root)
	# --- player
	var player: Player = load("res://scenes/player/player.tscn").instantiate()
	root.add_child(player)
	await wait(0.05)
	played.clear()
	player._start_dash(1.0)
	_expect("dash", "dash")
	player._end_dash()
	player._start_slam()
	_expect("slam_start", "slam")
	player.is_slamming = false
	player._heavy_swing()
	_expect("heavy_charge", "heavy attack windup")
	player._cancel_heavy()
	player._swing_id += 1
	var info := DamageInfo.new()
	info.amount = 1
	info.origin = player.global_position + Vector2(-10, 0)
	player._on_hurt(info)
	_expect("hurt", "player hurt")
	# --- flask
	GameState.hp = 1
	GameState.flask_charges = 1
	player.invincible_timer.stop()
	check(player.flask != null and player.flask.start_drink(), "flask drink starts")
	_expect("flask_drink", "flask")
	player.flask.cancel()
	_expect("flask_cancel", "flask cancel")
	# --- enemy hit / crit / death / attack
	var enemy: Enemy = load("res://scenes/enemies/walker.tscn").instantiate()
	enemy.position = Vector2(200, 0)
	root.add_child(enemy)
	await wait(0.05)
	played.clear()
	var hb := Hitbox.new()
	enemy.add_child(hb)
	hb.source = enemy
	hb.set_active(true)
	_expect("enemy_attack", "enemy melee hitbox")
	var hit := DamageInfo.new()
	hit.amount = 1
	hit.origin = enemy.global_position
	enemy._on_hurt(hit)
	_expect("hit", "enemy hit")
	hit.is_crit = true
	enemy._on_hurt(hit)
	_expect("crit", "enemy crit")
	enemy.hp = 1
	enemy._on_hurt(hit)
	_expect("enemy_death", "enemy death")
	# --- pickups
	var coin: Node = load("res://scenes/items/coin.tscn").instantiate()
	root.add_child(coin)
	coin._collect()
	_expect("coin", "coin pickup")
	var key: Node = load("res://scenes/items/key_pickup.tscn").instantiate()
	root.add_child(key)
	key._collect()
	_expect("key", "key pickup")
	# --- gate (shop_deny without key, unlock with key)
	var gate: Node = load("res://scenes/rooms/locked_gate.tscn").instantiate()
	root.add_child(gate)
	GameState.keys = 0
	gate.try_open()
	_expect("shop_deny", "locked gate without key")
	GameState.keys = 1
	gate.try_open()
	_expect("gate_unlock", "gate unlock")
	# --- UI: every button gets confirm/move sounds automatically
	var b := Button.new()
	root.add_child(b)
	b.pressed.emit()
	_expect("ui_confirm", "button press")
	b.focus_entered.emit()
	_expect("ui_move", "button focus")
	# --- boss phase 2
	var boss: Node = load("res://scenes/enemies/warden.tscn").instantiate()
	boss.position = Vector2(400, 0)
	root.add_child(boss)
	await wait(0.05)
	played.clear()
	boss._enter_phase2()
	_expect("boss_roar", "boss phase 2")
	root.queue_free()
	await wait(0.1)
