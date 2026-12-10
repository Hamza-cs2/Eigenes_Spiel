extends Node
## R11 Cursed Cathedral twist: every enemy elite, no health orbs, no flask, shards x3 (GameState.add_shards).
## Flags are reset by GameState.enter_region() / start_new_run() on the next level.

const PARTICLES := preload("res://scenes/effects/curse_motes.tscn")

var _motes: CPUParticles2D


func setup(level: Node) -> void:
	GameState.force_elite = true
	GameState.no_health_orbs = true
	GameState.flask_disabled = true
	# Rooms may have spawned (and rolled) before this ran: make the remaining enemies elite too.
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Enemy and not e is BossEnemy and not e.dead and e.get_node_or_null("EliteModifier") == null:
			EliteModifier.make_elite(e, EliteModifier.AFFIXES[GameState.rng.randi_range(0, EliteModifier.AFFIXES.size() - 1)])
	_motes = PARTICLES.instantiate()
	level.add_child(_motes)


func _process(_delta: float) -> void:
	if _motes == null:
		return
	var cam := get_viewport().get_camera_2d()
	if cam:
		_motes.global_position = cam.get_screen_center_position()
